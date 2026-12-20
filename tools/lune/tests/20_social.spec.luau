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
		coins = 1000,
		playTime = 4000,
		relics = {
			a = {},
			b = { slot = 3, locked = true },
			c = { protected = true },
			d = { paid = true },
		},
	}
end

H.test("Échange : validation de l'offre", function()
	H.eq(TradeRules.validateOffer({ relics = { "a" }, coins = 10 }, owner(), true), nil, "ok")
	H.eq(TradeRules.validateOffer({ relics = { "a" }, coins = 5000 }, owner(), true), "err.trade.noCoins", "pas assez")
	H.eq(TradeRules.validateOffer({ relics = { "a" }, coins = -1 }, owner(), true), "err.trade.invalid", "négatif")
	H.eq(TradeRules.validateOffer({ relics = { "a" }, coins = 1.5 }, owner(), true), "err.trade.invalid", "décimal")
	H.eq(TradeRules.validateOffer({ relics = { "a", "a" }, coins = 0 }, owner(), true), "err.trade.invalid", "doublon")
	H.eq(TradeRules.validateOffer({ relics = { "zz" }, coins = 0 }, owner(), true), "err.trade.notOwned", "pas à lui")
	H.eq(
		TradeRules.validateOffer({ relics = { "b" }, coins = 0 }, owner(), true),
		"err.trade.locked",
		"en cours de vol"
	)
	H.eq(TradeRules.validateOffer({ relics = { "c" }, coins = 0 }, owner(), true), "err.trade.protected", "exigée")
	H.eq(
		TradeRules.validateOffer({ relics = { "d" }, coins = 0 }, owner(), false),
		"err.trade.paidBlocked",
		"politique"
	)
	H.eq(TradeRules.validateOffer({ relics = { "d" }, coins = 0 }, owner(), true), nil, "payée permise")
	H.eq(TradeRules.validateOffer("x", owner(), true), "err.trade.invalid", "pas une table")
	local young = owner()
	young.playTime = 60
	H.eq(TradeRules.canTrade(young), "err.trade.tooNew", "trop récent")
end)

H.test("Échange : changer l'offre annule les confirmations", function()
	local s = TradeRules.newSession(100)
	H.ok(not TradeRules.confirm(s, 1, 106), "rien à échanger")
	TradeRules.setOffer(s, 1, { relics = { "a" }, coins = 0 }, 100)
	H.ok(not TradeRules.confirm(s, 1, 103), "délai de 5 s")
	H.ok(TradeRules.confirm(s, 1, 105), "après le délai")
	H.ok(TradeRules.confirm(s, 2, 105), "l'autre")
	H.ok(TradeRules.isReady(s), "prêt")
	TradeRules.setOffer(s, 2, { relics = {}, coins = 1 }, 106)
	H.ok(not TradeRules.isReady(s), "annulé par le changement")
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
	H.ok(not ClubRules.canJoin(20), "plein")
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
			"trade.button",
			"trade.pick",
			"trade.incoming",
			"trade.accept",
			"trade.decline",
			"trade.mine",
			"trade.theirs",
			"trade.coins",
			"trade.confirm",
			"trade.wait",
			"trade.confirmed",
			"trade.cancel",
			"trade.empty",
			"err.trade.locked",
			"err.trade.busy",
			"err.trade.full",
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
			"home.button",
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
