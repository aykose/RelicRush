--!nocheck
-- Tests des systèmes sociaux de la refonte : Nuit des Voleurs, Échange, marché, parrainage, Clubs.
local H = ...

local HeistRules = H.shared("HeistRules")
local TradeRules = H.shared("TradeRules")
local ReferralRules = H.shared("ReferralRules")
local ClubRules = H.shared("ClubRules")

H.test("Nuit des Voleurs : hh:30 à hh:34 UTC, alerte 1 min avant", function()
	local hour = 3600 * 500000 // 3600 * 3600
	H.ok(not HeistRules.isActive(hour), "hh:00")
	local warn = HeistRules.phase(hour + 1800 - 30)
	H.ok(warn.warning and not warn.active, "alerte à hh:29:30")
	H.eq(warn.startsIn, 30, "commence dans 30 s")
	local night = HeistRules.phase(hour + 1800 + 10)
	H.ok(night.active, "active à hh:30:10")
	H.eq(night.endsIn, 230, "fin dans 230 s")
	H.ok(not HeistRules.isActive(hour + 1800 + 240), "finie à hh:34")
	H.eq(HeistRules.bounty(0), 100, "prime minimale")
	H.eq(HeistRules.bounty(1000), 30000, "30 s de revenu")
end)

H.test("Alarme utile seulement pendant la Nuit et l'alerte", function()
	local hour = 3600 * 500000 // 3600 * 3600
	H.ok(not HeistRules.alarmUseful(hour, true, false), "hh:00 : inutile")
	H.ok(HeistRules.alarmUseful(hour + 1800 - 30, true, false), "alerte : utile")
	H.ok(HeistRules.alarmUseful(hour + 1800 + 10, true, false), "Nuit : utile")
	H.ok(HeistRules.alarmUseful(hour, true, true), "bouclier en cours : visible")
	H.ok(HeistRules.alarmUseful(hour, false, false), "sans Nuit : vol permanent")
end)

local function owner()
	return {
		playTime = 4000,
		relics = {
			a = {},
			b = { slot = 3, locked = true },
			d = { paid = true },
		},
	}
end

H.test("Échange : validation de l'offre", function()
	H.eq(TradeRules.validateOffer({ relics = { "a" } }, owner(), true), nil, "ok")
	H.eq(TradeRules.validateOffer({ relics = { "a", "a" } }, owner(), true), "err.trade.invalid", "doublon")
	H.eq(TradeRules.validateOffer({ relics = { "zz" } }, owner(), true), "err.trade.notOwned", "pas à lui")
	H.eq(TradeRules.validateOffer({ relics = { "b" } }, owner(), true), "err.trade.locked", "en cours de vol")
	H.eq(TradeRules.validateOffer({ relics = { "d" } }, owner(), false), "err.trade.paidBlocked", "politique")
	H.eq(TradeRules.validateOffer({ relics = { "d" } }, owner(), true), nil, "payée permise")
	local many, big = {}, owner()
	for i = 1, 31 do
		many[i] = "m" .. i
		big.relics["m" .. i] = {}
	end
	H.eq(TradeRules.validateOffer({ relics = many }, big, true), "err.trade.tooMany", "31 : trop")
	table.remove(many)
	H.eq(TradeRules.validateOffer({ relics = many }, big, true), nil, "30 : permis")
	local stacks = TradeRules.stacks({
		{ id = "1", itemId = "x" },
		{ id = "2", itemId = "x", mutationId = "gold" },
		{ id = "3", itemId = "x", reserve = true },
	})
	H.eq(#stacks, 2, "la mutation fait une autre case")
	H.ok(stacks[1].ids[1] == "3" and stacks[1].ids[2] == "1", "la Réserve part d'abord")
	H.ok(not TradeRules.inZone(0, 40), "pas au bord du Gouffre")
	H.ok(TradeRules.inZone(0, 55), "dans le hall")
	H.eq(TradeRules.validateOffer("x", owner(), true), "err.trade.invalid", "pas une table")
	local young = owner()
	young.playTime = 60
	H.eq(TradeRules.canTrade(young), "err.trade.tooNew", "trop récent")
end)

H.test("Échange : changer l'offre annule les confirmations", function()
	local s = TradeRules.newSession(100)
	H.ok(not TradeRules.confirm(s, 1, 106), "rien à échanger")
	TradeRules.setOffer(s, 1, { relics = { "a" } }, 100)
	H.ok(not TradeRules.confirm(s, 1, 103), "délai de 5 s")
	H.ok(TradeRules.confirm(s, 1, 105), "après le délai")
	H.ok(TradeRules.confirm(s, 2, 105), "l'autre")
	H.ok(TradeRules.isReady(s), "prêt")
	TradeRules.setOffer(s, 2, { relics = {} }, 106)
	H.ok(not TradeRules.isReady(s), "annulé par le changement")
end)

H.test("Échange : musée et Réserve, rien de perdu ni en double", function()
	local relicsA = { a1 = { item = "x", slot = 1, mutation = "gold" }, a2 = { item = "y", slot = 2 } }
	local reserveA = { { id = "r1", item = "z", paid = true, kept = true }, { id = "r2", item = "w" } }
	local relicsB = { b1 = { item = "q", slot = 1 } }
	local reserveB = {}
	local n = 0
	local function makeId()
		n += 1
		return "new" .. n
	end
	local moving = TradeRules.takeOut(relicsA, reserveA, { "a1", "r1", "absente" })
	H.eq(#moving, 2, "deux parties, l'inconnue ignorée")
	H.ok(relicsA.a1 == nil and relicsA.a2 ~= nil, "seule a1 quitte le musée")
	H.ok(#reserveA == 1 and reserveA[1].id == "r2", "seule r1 quitte la Réserve")
	-- une seule vitrine libre chez B : la deuxième relique va en Réserve
	local free = { 2 }
	local stored = TradeRules.putIn(relicsB, reserveB, moving, function()
		return table.remove(free)
	end, makeId)
	H.eq(stored, 1, "une en Réserve")
	H.ok(
		relicsB.new1.item == "x" and relicsB.new1.mutation == "gold" and relicsB.new1.slot == 2,
		"posée, mutation gardée"
	)
	H.ok(
		reserveB[1].item == "z" and reserveB[1].paid == true and reserveB[1].kept == nil,
		"en attente, marque payée gardée"
	)
	H.ok(relicsB.b1 ~= nil, "celle de B n'a pas bougé")
end)

H.test("Marché : prix encadré, taxe, expiration", function()
	local ref = TradeRules.referenceValue(5500, 2)
	H.eq(ref, 11000, "référence")
	H.eq(TradeRules.validateListingPrice(10000, ref), nil, "dans la fourchette")
	H.eq(TradeRules.validateListingPrice(1000, ref), "err.market.priceBand", "trop bas")
	H.eq(TradeRules.validateListingPrice(40000, ref), "err.market.priceBand", "trop haut")
	H.eq(TradeRules.validateListingPrice(0, ref), "err.market.price", "zéro")
	H.eq(TradeRules.sellerProceeds(10000), 9000, "taxe 10 %")
	H.ok(TradeRules.isExpired(0, 86400), "expirée")
	H.ok(not TradeRules.isExpired(0, 86399), "pas encore")
	H.eq(TradeRules.canList(owner(), 5), "err.market.full", "5 annonces max")
end)

H.test("Parrainage : décodage et contrôles", function()
	H.eq(ReferralRules.decode(ReferralRules.encode(123456)), 123456, "aller-retour")
	H.eq(ReferralRules.decode("ref:12a"), nil, "mal formé")
	H.eq(ReferralRules.decode("ref:"), nil, "vide")
	H.eq(ReferralRules.decode({}), nil, "pas du texte")
	H.eq(ReferralRules.decode("x:1"), nil, "mauvais préfixe")
	local c = {
		inviterId = 1,
		inviteeId = 2,
		areFriends = true,
		inviteePlayTimeBefore = 0,
		inviteeAlreadyReferred = false,
		sessionSeconds = 400,
		inviterRewardsToday = 0,
	}
	H.eq(ReferralRules.check(c), nil, "récompense")
	c.sessionSeconds = 100
	H.eq(ReferralRules.check(c), "err.referral.wait", "attendre 5 min")
	c.sessionSeconds = 400
	c.areFriends = false
	H.eq(ReferralRules.check(c), "err.referral.notFriends", "pas amis")
	c.areFriends = true
	c.inviteePlayTimeBefore = 5000
	H.eq(ReferralRules.check(c), "err.referral.notNew", "pas nouveau")
	c.inviteePlayTimeBefore = 0
	c.inviterRewardsToday = 5
	H.eq(ReferralRules.check(c), "err.referral.dailyCap", "plafond")
	c.inviteeId = 1
	H.eq(ReferralRules.check(c), "err.referral.self", "soi-même")
end)

H.test("Clubs : nom, tag, semaine, chance", function()
	H.eq(ClubRules.validateName("Les Fouineurs"), nil, "ok")
	H.eq(ClubRules.validateName("Pharaons d'Or"), nil, "apostrophe")
	H.eq(ClubRules.validateName("ab"), "err.club.nameLength", "court")
	H.eq(ClubRules.validateName(" Club"), "err.club.name", "espace au début")
	H.eq(ClubRules.validateName("Club  X"), "err.club.name", "double espace")
	H.eq(ClubRules.validateName("Club<3"), "err.club.name", "symbole")
	H.eq(ClubRules.normalizeTag("rlc"), "RLC", "tag")
	H.eq(ClubRules.normalizeTag("rl"), nil, "tag court")
	H.eq(ClubRules.weekNumber(0), ClubRules.weekNumber(3 * 86400 + 86399), "jeudi -> dimanche même semaine")
	H.ok(ClubRules.weekNumber(4 * 86400) == ClubRules.weekNumber(0) + 1, "lundi = semaine suivante")
	H.near(ClubRules.companyLuck(true, true), 1.15, 1e-9, "club + ami")
	H.eq(ClubRules.companyLuck(false, false), 1, "seul")
	H.ok(not ClubRules.canJoin(30), "plein")
	H.eq(ClubRules.validateName("Клуб Ёлка"), nil, "russe")
	H.eq(ClubRules.validateName("Coração 7"), nil, "portugais")
	H.eq(ClubRules.validateName("\xFF\xFE\xFD"), "err.club.name", "texte abîmé")
	H.eq(ClubRules.validateName("Club\nX"), "err.club.name", "retour à la ligne")
	H.eq(ClubRules.validateName(string.rep("я", 17)), "err.club.nameLength", "16 caractères, pas 16 octets")
	H.eq(ClubRules.normalizeTag("клб"), "КЛБ", "tag russe")
	H.eq(ClubRules.normalizeTag("a b"), nil, "pas d'espace dans un tag")
end)

H.test("Clubs : entrer, sortir, chef remplacé", function()
	local club = ClubRules.newClub("c", "Nom", "TAG", false, 1, 1000)
	H.eq(ClubRules.addMember(club, 2, false, 1001), "err.club.closed", "fermé")
	H.eq(ClubRules.addMember(club, 2, true, 1001), nil, "invité")
	H.eq(ClubRules.addMember(club, 2, false, 1002), nil, "déjà membre : rien ne change")
	club.open = true
	H.eq(ClubRules.addMember(club, 3, false, 1003), nil, "ouvert")
	H.eq(ClubRules.count(club), 3)
	ClubRules.removeMember(club, 1)
	H.eq(club.owner, 2, "le plus ancien devient chef")
	ClubRules.removeMember(club, 3)
	H.eq(club.owner, 2, "un membre part : le chef reste")
	ClubRules.removeMember(club, 2)
	H.eq(ClubRules.addMember(club, 4, true, 1004), "err.club.gone", "vide : bientôt effacé")
	local full = ClubRules.newClub("f", "Nom", "TAG", true, 1, 0)
	for id = 2, 30 do
		H.eq(ClubRules.addMember(full, id, false, id), nil)
	end
	H.eq(ClubRules.addMember(full, 31, true, 31), "err.club.full", "30 au plus, même invité")
end)

H.test("Clubs : coffres de la semaine, jamais deux fois, semaine d'avant gardée", function()
	local week = 100
	local club = ClubRules.newClub("c", "Nom", "TAG", true, 1, 0)
	club.week = week
	ClubRules.addMember(club, 2, false, 1)
	ClubRules.addBlocks(club, { ["1"] = 290, ["2"] = 10, ["99"] = 5000 })
	H.eq(club.blocks, 300, "un joueur qui n'est pas membre ne compte pas")
	H.eq(#ClubRules.claimable(club, 1, {}, week), 1, "premier coffre")
	H.eq(#ClubRules.claimable(club, 2, {}, week), 0, "10 blocs : trop peu creusé")
	H.eq(#ClubRules.claimable(club, 1, { ["100"] = 1 }, week), 0, "déjà pris")
	ClubRules.addBlocks(club, { ["1"] = 4700 })
	H.eq(#ClubRules.claimable(club, 1, { ["100"] = 1 }, week), 2, "les deux autres")
	H.eq(#ClubRules.claimable(club, 1, {}, week + 1), 3, "lundi, avant la première écriture")
	ClubRules.roll(club, week + 1)
	H.eq(club.blocks, 0)
	H.eq(club.members["1"].blocks, 0)
	H.eq(#ClubRules.claimable(club, 1, {}, week + 1), 3, "lundi, après")
	H.eq(#ClubRules.claimable(club, 1, { ["100"] = 3 }, week + 1), 0)
	H.eq(#ClubRules.claimable(club, 1, {}, week + 2), 0, "deux semaines : perdu")
	ClubRules.roll(club, week + 5)
	H.eq(club.last, nil)
	H.eq(ClubRules.weekNumber(ClubRules.weekEnd(week) - 1), week, "fin de semaine")
	H.eq(ClubRules.weekNumber(ClubRules.weekEnd(week)), week + 1)
	local state = ClubRules.sanitize({ id = 5, claims = { ["100"] = 99, ["98"] = 2, x = 1 } }, week)
	H.eq(state.id, nil)
	H.eq(state.claims["100"], 3)
	H.eq(state.claims["98"], nil)
	H.eq(next(ClubRules.sanitize("x", week).claims), nil)
end)

H.test("Textes de la refonte : présents en EN et en FR via Locale", function()
	local Locale = H.shared("Config/Locale")
	for _, key in { "err.steal.notNight", "pit.classic.6", "tool.pickaxe.12", "err.trade.paidBlocked", "heist.warning" } do
		H.ok(Locale.get("en-us", key) ~= key, "EN " .. key)
		H.ok(Locale.get("fr-fr", key) ~= key, "FR " .. key)
		H.ok(Locale.get("fr-fr", key) ~= Locale.get("en-us", key), "traduit " .. key)
	end
	H.eq(Locale.get("fr-fr", "pit.tooHard", 4), "Trop dur ! Il te faut une pioche de niveau 4.", "argument")
end)

H.test("Quêtes du Gouffre : jamais tirées si le Gouffre est coupé", function()
	local Settings = H.shared("Config/Settings")
	local QuestRules = H.shared("QuestRules")
	local fakeRng = {
		NextNumber = function(_, a, b)
			a = a or 0
			b = b or 1
			return a + math.random() * (b - a)
		end,
		NextInteger = function(_, a, b)
			return math.random(a, b)
		end,
	}
	local saved = Settings.Features.pit
	Settings.Features.pit = false
	for _ = 1, 200 do
		local state = QuestRules.newState()
		QuestRules.roll(state, 0, 86400 * 1000, fakeRng)
		for _, entry in state.entries do
			local id = entry.id or entry.quest
			H.ok(id ~= "breakBlocks" and id ~= "restoreGangues", "quête du Gouffre tirée alors qu'il est coupé")
		end
	end
	Settings.Features.pit = saved
end)

H.test("Tutoriel du Gouffre : étapes complètes et textes présents", function()
	local Tutorial = H.shared("Config/Tutorial")
	local Locale = H.shared("Config/Locale")
	local events = {}
	for _, step in Tutorial.PitSteps do
		H.ok(Locale.get("fr-fr", step.textKey) ~= step.textKey, "texte " .. step.textKey)
		if step.doneKey then
			H.ok(Locale.get("en-us", step.doneKey) ~= step.doneKey, "texte " .. step.doneKey)
		end
		H.ok(not events[step.completedBy], "événement unique " .. step.completedBy)
		events[step.completedBy] = true
	end
	H.ok(events.pit_gangue and events.pit_deposit and events.pit_reveal, "les 3 étapes du Gouffre")
end)

H.test("Échange : remotes et textes EN/FR présents", function()
	local Locale = H.shared("Config/Locale")
	-- Remotes n'est pas pur (RunService) : on lit le texte du module.
	local source = require("@lune/fs").readFile("src/shared/Remotes.luau")
	for _, name in
		{ "TradeRequest", "TradeRespond", "TradeOffer", "TradeConfirm", "TradeCancel", "TradeIncoming", "TradeState" }
	do
		H.ok(string.find(source, name .. ' = "' .. name .. '"', 1, true) ~= nil, "remote " .. name)
	end
	for _, key in
		{
			"news.trade.title",
			"news.trade.body",
			"trade.button",
			"trade.incoming",
			"trade.title",
			"trade.hint",
			"trade.full",
			"trade.none",
			"trade.nothing",
			"trade.gift",
			"trade.waiting",
			"err.trade.tooFar",
			"err.trade.noAnswer",
			"trade.accept",
			"trade.decline",
			"trade.mine",
			"trade.theirs",
			"trade.confirm",
			"trade.wait",
			"trade.confirmed",
			"trade.cancel",
			"err.trade.locked",
			"err.trade.busy",
			"err.trade.partnerNew",
			"err.trade.cooldown",
			"ok.trade.sent",
			"err.trade.declined",
			"err.trade.cancelled",
			"ok.trade.done",
			"err.trade.tooNew",
			"err.trade.invalid",
			"err.trade.noCoins",
			"err.trade.tooMany",
			"err.trade.notOwned",
			"err.trade.protected",
			"err.trade.paidBlocked",
		}
	do
		H.ok(Locale.get("en-us", key) ~= key, "EN " .. key)
		H.ok(Locale.get("fr-fr", key) ~= key, "FR " .. key)
	end
end)

H.test("Marché : textes EN/FR et fourchette de prix", function()
	local Locale = H.shared("Config/Locale")
	local TradeRules = H.shared("TradeRules")
	for _, key in
		{
			"market.button",
			"market.title",
			"market.tab.buy",
			"market.tab.sell",
			"market.buy",
			"market.remove",
			"market.by",
			"market.empty",
			"market.pick",
			"market.price",
			"market.list",
			"market.tax",
			"err.market.gone",
			"ok.market.listed",
			"ok.market.bought",
			"ok.market.sold",
			"err.market.price",
			"err.market.priceBand",
			"err.market.full",
			"hud.museum",
			"err.pit.goHome",
		}
	do
		H.ok(Locale.get("en-us", key) ~= key, "EN " .. key)
		H.ok(Locale.get("fr-fr", key) ~= key, "FR " .. key)
	end
	local low, high = TradeRules.priceBand(250)
	H.eq(low, 125, "bas")
	H.eq(high, 750, "haut")
	H.eq(TradeRules.sellerProceeds(300), 270, "taxe 10 %")
	H.eq(TradeRules.validateListingPrice(9999999, 250), "err.market.priceBand", "hors fourchette")
	H.eq(TradeRules.validateListingPrice(300, 250), nil, "dans la fourchette")
end)
