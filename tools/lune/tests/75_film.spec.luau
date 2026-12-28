--!nocheck
-- Film de minuit : montage dans l'ordre, textes traduits, Tombeaux fermés à temps, bonus après le film.
local H = ...
local Film = H.shared("Config/Film")
local FilmRules = H.shared("FilmRules")
local NewYear = H.shared("Config/NewYear")
local Rules = H.shared("NewYearRules")
local Combat = H.shared("Config/Combat")
local Locale = H.shared("Config/Locale")

H.test("Film : plans, textes et sons dans l'ordre", function()
	for _, list in { Film.Shots, Film.Cues } do
		for index = 2, #list do
			H.ok(list[index].at >= list[index - 1].at, "dans l'ordre")
		end
	end
	local last = 0
	for _, caption in Film.Captions do
		H.ok(caption.from >= last and caption.to > caption.from and caption.to <= Film.duration, caption.title)
		last = caption.to
		for _, key in { caption.title, caption.sub } do
			H.ok(Locale.get("fr-fr", key) ~= key and Locale.get("en-us", key) ~= key, key)
			H.ok(not string.find(string.lower(Locale.get("fr-fr", key)), "azt"), "le leak ne dit pas l'Aile")
		end
	end
	H.eq(FilmRules.shotAt(0).id, "sky")
	H.eq(FilmRules.shotAt(70).id, "eye")
	H.eq(FilmRules.captionAt(0), nil)
	H.eq(FilmRules.black(60), 0)
	H.eq(FilmRules.black(55), 1)
	H.eq(FilmRules.black(Film.duration), 0)
	for t = 0, Film.duration, 0.1 do
		for _, value in { FilmRules.black(t), FilmRules.white(t) } do
			H.ok(value >= 0 and value <= 1, "opacité")
		end
	end
end)

H.test("Film : personne dans un Tombeau, bonus entier après", function()
	for _, at in NewYear.Shows do
		H.eq(Rules.tombsSealed(at - NewYear.tombSealSeconds - 1), false)
		H.eq(Rules.tombsSealed(at - NewYear.tombSealSeconds), true)
		H.eq(Rules.tombsSealed(at + 30), true)
		H.eq(Rules.tombsSealed(at + NewYear.bonusDelay), false)
		H.eq(Rules.bonusEndsAt(at + 30), nil)
		H.eq(Rules.bonusEndsAt(at + NewYear.bonusDelay) - at - NewYear.bonusDelay, 600)
	end
	H.ok(NewYear.tombSealSeconds > Combat.Expedition.durationSeconds + 60, "la dernière Fouille est finie")
	H.ok(NewYear.bonusDelay >= NewYear.filmDelay + Film.duration, "le film est fini")
	H.eq(Rules.filmSeen(NewYear.Shows[1] - 1), false)
	H.eq(Rules.filmSeen(NewYear.Shows[1] + 200), true)
end)
