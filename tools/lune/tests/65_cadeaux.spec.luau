--!nocheck
-- Cadeaux de jeu (2026-12-21, idée A du propriétaire) : une échelle de cadeaux selon le temps joué dans la journée UTC.
local H = ...

local PlayGiftRules = H.shared("PlayGiftRules")
local PlayGifts = H.shared("Config/PlayGifts")
local DailyRules = H.shared("DailyRules")
local Locale = H.shared("Config/Locale")

local DAY = 86400
local NOW = 20000 * DAY + 3600 -- un jour UTC quelconque, 1 h du matin

local function play(state, seconds, now)
	-- le serveur ajoute le temps par petits pas (boucle de quelques secondes)
	local left = seconds
	while left > 0 do
		local step = math.min(left, 5)
		PlayGiftRules.addTime(state, step, now)
		left -= step
	end
end

H.test("Cadeaux de jeu : échelle croissante, éléments connus", function()
	local previous = 0
	for index, step in PlayGifts.Steps do
		H.ok(step.minutes > previous, "palier " .. index .. " après le précédent")
		previous = step.minutes
		H.ok(#step.parts >= 1, "palier " .. index .. " non vide")
		for _, part in step.parts do
			H.ok(
				part.kind == "coins" or part.kind == "fragments" or part.kind == "luck" or part.kind == "crate",
				"élément connu"
			)
		end
	end
end)

H.test("Cadeaux de jeu : prêts dans l'ordre, un à la fois", function()
	local state = PlayGiftRules.newState()
	PlayGiftRules.refresh(state, NOW)
	H.eq(PlayGiftRules.readyIndex(state), nil, "rien au début")
	H.eq(PlayGiftRules.secondsToNext(state), 300, "5 min avant le premier")
	play(state, 299, NOW)
	H.eq(PlayGiftRules.readyIndex(state), nil, "4 min 59 : pas encore")
	play(state, 1, NOW)
	H.eq(PlayGiftRules.readyIndex(state), 1, "5 min : le premier")
	H.eq(PlayGiftRules.secondsToNext(state), 0, "prêt")
	play(state, 20 * 60, NOW) -- on ne l'a pas pris : on continue à jouer
	H.eq(PlayGiftRules.readyIndex(state), 1, "toujours le premier d'abord (dans l'ordre)")
	PlayGiftRules.markClaimed(state)
	H.eq(PlayGiftRules.readyIndex(state), 2, "puis le 2e, déjà atteint")
	PlayGiftRules.markClaimed(state)
	H.eq(PlayGiftRules.readyIndex(state), 3, "et le 3e (20 min)")
end)

H.test("Cadeaux de jeu : plafond, fin de journée, nouveau jour", function()
	local state = PlayGiftRules.newState()
	play(state, 5 * 3600, NOW)
	H.eq(state.seconds, 60 * 60, "le temps s'arrête au dernier palier")
	for _ = 1, #PlayGifts.Steps do
		H.ok(PlayGiftRules.readyIndex(state) ~= nil, "prêt")
		PlayGiftRules.markClaimed(state)
	end
	H.eq(PlayGiftRules.readyIndex(state), nil, "tout pris")
	H.eq(PlayGiftRules.secondsToNext(state), nil, "plus rien aujourd'hui")
	PlayGiftRules.markClaimed(state)
	H.eq(state.claimed, #PlayGifts.Steps, "jamais plus que le nombre de cadeaux")
	-- Lendemain : tout repart de zéro.
	PlayGiftRules.addTime(state, 5, NOW + DAY)
	H.eq(state.day, DailyRules.dayNumber(NOW + DAY), "nouveau jour")
	H.eq(state.claimed, 0, "échelle remise à zéro")
	H.eq(state.seconds, 5, "temps du nouveau jour seulement")
end)

H.test("Cadeaux de jeu : temps borné par passage, valeurs absurdes refusées", function()
	local state = PlayGiftRules.newState()
	PlayGiftRules.addTime(state, 3600, NOW)
	H.eq(state.seconds, PlayGifts.maxTickSeconds, "un passage n'ajoute jamais plus que maxTickSeconds")
	PlayGiftRules.addTime(state, -100, NOW)
	H.eq(state.seconds, PlayGifts.maxTickSeconds, "jamais négatif")
	PlayGiftRules.addTime(state, 0 / 0, NOW)
	H.eq(state.seconds, PlayGifts.maxTickSeconds, "NaN ignoré")
	local today = DailyRules.dayNumber(NOW)
	local clean = PlayGiftRules.sanitize({ day = today + 5, seconds = 1e12, claimed = 99 }, NOW)
	H.eq(clean.day, today, "jour du futur ramené à aujourd'hui")
	H.ok(clean.seconds <= 3600 and clean.claimed <= #PlayGifts.Steps, "bornés")
	local old = PlayGiftRules.sanitize({ day = today - 1, seconds = 1200, claimed = 3 }, NOW)
	H.eq(old.claimed, 0, "sauvegarde d'hier : on repart de zéro")
	H.eq(old.seconds, 0, "temps d'hier oublié")
	local broken = PlayGiftRules.sanitize("n'importe quoi", NOW)
	H.eq(broken.claimed, 0, "sauvegarde cassée : état neuf")
end)

H.test("Cadeaux de jeu : textes EN/FR", function()
	for _, key in
		{
			"playgift.button",
			"playgift.ready",
			"playgift.caption",
			"playgift.claim",
			"playgift.done",
			"playgift.minutes",
			"playgift.tomorrow",
			"playgift.readyToast",
			"ok.playgift.claimed",
			"err.playgift.notReady",
			"err.playgift.full",
		}
	do
		H.ok(Locale.get("en-us", key) ~= key, "EN " .. key)
		H.ok(Locale.get("fr-fr", key) ~= key, "FR " .. key)
	end
end)

-- Ferveur du Noyau (2026-12-21, idée B du propriétaire) : à 25, 50 et 75 % du seuil du Tombeau, bonus de pièces et de Gangues pour tous.
local PitRules = H.shared("PitRules")
local Pit = H.shared("Config/Pit")

H.test("Ferveur : paliers à 25, 50 et 75 % du seuil", function()
	H.eq(PitRules.fervorStep(0, 30), 0, "rien au début")
	H.eq(PitRules.fervorStep(7, 30), 0, "7/30 : pas encore (25 % = 8)")
	H.eq(PitRules.fervorStep(8, 30), 1, "8/30 : palier 1")
	H.eq(PitRules.fervorStep(15, 30), 2, "15/30 : palier 2")
	H.eq(PitRules.fervorStep(23, 30), 3, "23/30 : palier 3")
	H.eq(PitRules.fervorStep(500, 30), #Pit.Fervor.steps, "jamais plus que le nombre de paliers")
	H.eq(PitRules.fervorStep(60, 240), 1, "8 joueurs : palier 1 à 60 blocs")
	H.ok(PitRules.fervorActive(110, 100), "active avant la fin")
	H.ok(not PitRules.fervorActive(100, 100), "finie à l'heure")
	H.ok(not PitRules.fervorActive(nil, 100), "pas encore publiée")
	H.ok(not PitRules.fervorActive("200", 100), "valeur absurde refusée")
	for _, key in { "pit.fervor", "pit.fervorBanner" } do
		H.ok(Locale.get("en-us", key) ~= key, "EN " .. key)
		H.ok(Locale.get("fr-fr", key) ~= key, "FR " .. key)
	end
end)

H.test("Ferveur : plus de pièces et de Gangues, rien d'autre", function()
	local site = PitRules.getSite("Classic")
	local block = PitRules.blockAt(site, 1, 0, 1, 0, true) -- bloc ordinaire de surface
	local function sample(coinBonus, gangueFactor)
		local seed = 7
		local function random()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local coins, gangues = 0, 0
		for _ = 1, 20000 do
			local loot = PitRules.rollLoot(site, block, 1, coinBonus, random, gangueFactor)
			coins += loot.coins
			if loot.gangue then
				gangues += 1
			end
		end
		return coins, gangues / 20000
	end
	local coins, rate = sample(1, nil)
	local fervorCoins, fervorRate = sample(1 + Pit.Fervor.coinBonus, 1 + Pit.Fervor.gangueBonus)
	H.ok(fervorCoins > coins, "plus de pièces")
	H.near(rate, block.layer.gangueChance / 100, 0.01, "chance normale")
	H.near(fervorRate, block.layer.gangueChance * (1 + Pit.Fervor.gangueBonus) / 100, 0.01, "chance x1,15")
	local _, lower = sample(1, 0.5)
	H.near(lower, rate, 1e-9, "un facteur sous 1 ne réduit jamais la chance")
end)
