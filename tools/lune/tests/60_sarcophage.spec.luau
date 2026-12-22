--!nocheck
-- Étape 6 de docs/PLAN_TOMBEAUX.md (2026-12-21) : la Fouille d'Égypte a sa relique, « Le Sarcophage d'or », en 3 morceaux.
local H = ...

local LabyrinthRules = H.shared("LabyrinthRules")
local Labyrinth = H.shared("Config/Labyrinth")
local DigRules = H.shared("DigRules")
local Locale = H.shared("Config/Locale")
local RelicInfo = H.shared("RelicInfo")

H.test("Égypte : relique de Fouille, textes EN/FR, distincte du Sarcophage du tapis", function()
	local egypt = DigRules.get("Egypt")
	local ok, why = DigRules.validate(egypt)
	H.ok(ok, why)
	H.eq(egypt.reward.item, "special_sarcophagus", "Le Sarcophage d'or")
	local item = RelicInfo.getItem("special_sarcophagus")
	H.eq(item.rarity, "Epic", "Épique comme Le Tableau")
	H.eq(item.obtainable, false, "jamais sur le tapis ni en caisse")
	H.ok(RelicInfo.getItem("egypt_sarcophagus").obtainable ~= false, "le Sarcophage Légendaire du tapis reste")
	for _, dig in { DigRules.get("Classic"), egypt } do
		local reward = dig.reward
		for _, key in { reward.pieceKey, reward.placedKey, reward.reservedKey, reward.endKey, reward.endReserveKey } do
			H.ok(Locale.get("en-us", key) ~= key, dig.id .. " EN " .. key)
			H.ok(Locale.get("fr-fr", key) ~= key, dig.id .. " FR " .. key)
		end
	end
	H.ok(Locale.get("fr-fr", "relic.special_sarcophagus") ~= "relic.special_sarcophagus", "nom FR")
	H.ok(string.find(Locale.get("fr-fr", "run.piece.Egypt", 2, 3), "2/3", 1, true) ~= nil, "compte des morceaux")
end)

H.test("Égypte : 3 morceaux dans 3 salles de passage, hors du chemin du boss d'abord", function()
	local variant = Labyrinth.Variants.normal
	H.eq(variant.pieces, 3, "3 morceaux")
	H.eq(variant.pieceStyle, "sarcophagus", "allure dorée")
	for seed = 1, 80 do
		local layout = LabyrinthRules.generate(seed, variant)
		local state = seed
		local function random(n)
			state = (state * 1103515245 + 12345) % 2147483648
			return state % n + 1
		end
		local ids = LabyrinthRules.pieceRoomIds(layout, 3, random)
		H.eq(#ids, 3, "graine " .. seed .. " : 3 salles")
		local seen, offPath = {}, 0
		local offAvailable = 0
		for _, id in layout.order do
			local room = layout.rooms[id]
			if room.kind == "hall" and not room.main then
				offAvailable += 1
			end
		end
		for _, id in ids do
			H.ok(not seen[id], "salles différentes")
			seen[id] = true
			local room = layout.rooms[id]
			H.eq(room.kind, "hall", "salle de passage (ni départ, ni combat, ni boss, ni salle cachée)")
			if not room.main then
				offPath += 1
			end
		end
		H.eq(offPath, math.min(3, offAvailable), "graine " .. seed .. " : hors du chemin du boss tant que possible")
	end
end)

H.test("Plafond du bonus : tous les coffres, l'énigme et les 3 morceaux", function()
	local chests = Labyrinth.Chests
	local expected = chests.treasure.fragments
		+ chests.trap.fragments
		+ Labyrinth.Puzzle.fragments
		+ 3 * chests.piece.fragments
	H.eq(LabyrinthRules.maxBonusFragments(), expected, "40 Fragments au plus")
	-- L'Égypte peut vraiment tout donner : coffre + piège + énigme + 3 morceaux, rien n'est plus rogné.
	H.ok(LabyrinthRules.maxBonusFragments() >= 10 + 5 + 10 + 15, "rien de perdu en Égypte")
end)
