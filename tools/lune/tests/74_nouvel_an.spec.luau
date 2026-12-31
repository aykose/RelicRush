--!nocheck
-- Event du Nouvel An 2027 : dates, boosts, points, paliers, minuit, sauvegarde, reliques et textes.
local H = ...
local NewYear = H.shared("Config/NewYear")
local Rules = H.shared("NewYearRules")
local Events = H.shared("Config/Events")
local Relics = H.shared("Config/Relics")
local RelicInfo = H.shared("RelicInfo")
local RebirthRules = H.shared("RebirthRules")
local SocialRules = H.shared("SocialRules")
local Locale = H.shared("Config/Locale")

local ON = NewYear.startsAt + 3600

H.test("Nouvel An : dates et boosts", function()
	H.eq(Rules.phase(NewYear.startsAt - 1), "before")
	H.eq(Rules.phase(NewYear.startsAt), "on")
	H.eq(Rules.phase(NewYear.endsAt), "grace")
	H.eq(Rules.phase(NewYear.endsAt + NewYear.graceSeconds), "over")
	H.eq(NewYear.startsAt, NewYear.Shows[1] + NewYear.bonusDelay, "se débloque à la fin du film de minuit")
	H.eq(NewYear.endsAt - NewYear.Shows[1], 10 * 86400, "du 1er au 10 inclus")
	H.eq(Rules.incomeMultiplier(ON), 1.25)
	H.eq(Rules.incomeMultiplier(NewYear.endsAt), 1, "plus rien après la fin")
	H.eq(Rules.luckMultiplier(ON), 1.5)
	H.eq(SocialRules.friendBonus(2, Rules.friendBonus(ON)), 0.4)
	H.eq(SocialRules.friendBonus(9, Rules.friendBonus(ON)), 1)
	H.eq(SocialRules.friendBonus(2, Rules.friendBonus(NewYear.endsAt)), 0.2, "réglage habituel")
end)

H.test("Nouvel An : points et paliers dans l'ordre", function()
	local s = Rules.newState()
	H.ok(not Rules.addPoints(s, "minute", NewYear.startsAt - 1), "pas avant")
	H.ok(not Rules.addPoints(s, "inconnu", ON), "source inconnue")
	H.ok(Rules.addPoints(s, "victory", ON), "victoire")
	H.eq(Rules.claimable(s, ON), nil)
	s.points = 2600
	H.eq(Rules.claimable(s, ON), 1)
	s.claimed = 3
	H.eq(Rules.claimable(s, ON), nil, "palier 4 pas atteint")
	s.points = 1e9
	H.eq(Rules.sanitize(s).points, Rules.maxPoints(), "borné")
	s.points = Rules.maxPoints()
	H.ok(not Rules.addPoints(s, "minute", ON), "route finie")
	H.eq(Rules.claimable(s, NewYear.endsAt + 10), 4, "se prend encore juste après l'event")
	H.eq(Rules.claimable(s, NewYear.endsAt + NewYear.graceSeconds), nil)
	H.eq(Rules.clockMultiplier(s), 1)
	s.claimed = 5
	H.eq(Rules.clockMultiplier(s), 1.1)
	H.eq(Rules.sanitize(nil).claimed, 0)
	H.eq(Rules.sanitize({ claimed = 0 / 0, points = -5 }).points, 0)
end)

H.test("Nouvel An : paliers versables (un seul élément refusable) et croissants", function()
	local last = 0
	for _, tier in NewYear.Tiers do
		H.ok(tier.points > last, "croissant")
		last = tier.points
		local fallible = 0
		for _, part in tier.parts do
			if part.kind == "coins" or part.kind == "fragments" then
				fallible += 1
			end
		end
		H.ok(fallible <= 1, "un seul élément refusable")
	end
end)

H.test("Nouvel An : minuit et grande soirée", function()
	local paris = NewYear.Shows[1]
	H.eq(Rules.showAt(paris - 1), nil)
	H.eq(Rules.showAt(paris), paris)
	H.eq(Rules.showAt(paris + NewYear.showSeconds), nil)
	H.eq(Rules.nextShow(paris - 30, 60), paris)
	H.eq(Rules.nextShow(paris - 61, 60), nil)
	-- Petit panneau du Grand Hall : les 24 h d'avant, puis il laisse la place au grand compte à rebours.
	H.eq(Rules.teaserLeft(paris - 86401), nil)
	H.eq(Rules.teaserLeft(paris - 86400), 86400)
	H.eq(Rules.teaserLeft(paris - NewYear.countdownSeconds - 1), NewYear.countdownSeconds + 1)
	H.eq(Rules.teaserLeft(paris - NewYear.countdownSeconds), nil)
	H.eq(Rules.teaserLeft(paris + 10), nil)
	for _, at in NewYear.Shows do
		H.ok(Rules.skyOn(at), "le ciel du spectacle est là")
		H.eq(at % 3600, 0, "heure pile")
	end
	-- Avant la fin du film de minuit : le spectacle, mais ni boosts, ni points, ni paliers.
	H.eq(Rules.skyOn(paris - NewYear.countdownSeconds - 1), false, "rien avant le compte à rebours")
	H.eq(Rules.skyOn(paris - NewYear.countdownSeconds), true, "compte à rebours")
	for _, now in { paris - 6 * 3600, paris - 1, paris, paris + NewYear.filmDelay, paris + NewYear.bonusDelay - 1 } do
		H.eq(Rules.isOn(now), false)
		H.eq(Rules.incomeMultiplier(now), 1)
		H.eq(Rules.luckMultiplier(now), 1)
		H.eq(Rules.friendBonus(now), nil)
		H.eq(Rules.addPoints(Rules.newState(), "quest", now), false)
		H.eq(Rules.claimable({ points = 1e4, claimed = 0, step = 0 }, now), nil)
		H.eq(Rules.eventInterval(now, 3600), 3600)
	end
	for second = paris - NewYear.countdownSeconds, paris + NewYear.showSeconds + 60 do
		H.ok(Rules.skyOn(second), "aucun trou dans le ciel")
	end
	H.eq(Rules.eventInterval(NewYear.eveningStartsAt, 3600), 1200)
	H.eq(Rules.eventInterval(NewYear.eveningEndsAt, 3600), 3600)
	local midnight
	for _, event in Events.List do
		if event.id == "midnight" then
			midnight = event
		end
	end
	H.eq(midnight.weight, 0, "jamais au hasard")
	H.eq(midnight.durationSeconds, NewYear.showSeconds - NewYear.bonusDelay)
end)

H.test("Nouvel An : reliques gardées, jamais vendues, textes", function()
	local count = 0
	for _, item in Relics.Items do
		if item.event then
			count += 1
			H.ok(RelicInfo.isUnique(item.id) and item.obtainable == false, item.id)
			H.eq(RelicInfo.getSellPrice(item.id), nil)
			H.ok(RebirthRules.isKept(item.id, 5), "gardée au Rebirth")
			H.eq(RelicInfo.getIncome(item.id), 30)
			H.ok(Locale.get("fr-fr", item.nameKey) ~= item.nameKey, "texte")
		end
	end
	H.eq(count, 2)
end)

H.test("Nouvel An : codes de docs/CODES.md acceptés", function()
	local CodeRules = H.shared("CodeRules")
	local codes, problems = CodeRules.parse({
		HAPPY2027 = { max = 100000, ends = "2027-01-10", relic = "event_rocket" },
		MINUIT = { max = 100000, ends = "2027-01-01", crates = 2 },
	})
	H.eq(#problems, 0)
	H.eq(codes.HAPPY2027.relic, "event_rocket")
end)

H.test("Nouvel An : tous les signes du panneau 3D existent", function()
	local Glyphs = H.shared("NewYearGlyphs")
	for _, language in { "fr-fr", "en-us" } do
		for _, char in Glyphs.characters(Locale.get(language, "newYear.sign") .. "0123456789:") do
			H.eq(Glyphs.has(char), true)
		end
	end
	H.eq(#Glyphs.layout("8:88") < 200, true)
	H.eq(#Glyphs.layout(Locale.get("fr-fr", "newYear.sign")) < 330, true)
end)
