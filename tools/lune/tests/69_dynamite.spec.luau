--!nocheck
-- Dynamite achetée : blocs choisis, Noyau et pioche respectés, chances affichées, sauvegarde.
local H = ...

local Pit = H.shared("Config/Pit")
local PitRules = H.shared("PitRules")
local PitData = H.shared("PitData")
local Products = H.shared("Config/Products")
local Locale = H.shared("Config/Locale")

H.test("Dynamite : 27 blocs depuis la surface", function()
	local cells = PitRules.dynamiteSpot({}, 1, 0, 0, 0)
	H.ok(cells ~= nil, "la roche pleine suffit")
	H.ok(#cells >= Pit.Dynamite.minBlocks, "assez de blocs")
	local seen = {}
	for _, cell in cells do
		local key = PitRules.key(cell[1], cell[2], cell[3])
		H.ok(not seen[key], "jamais deux fois le même bloc")
		seen[key] = true
		H.ok(PitRules.inBounds(cell[1], cell[2], cell[3]), "dans le Gouffre")
	end
	H.eq(#PitRules.dynamiteSpot({}, 12, 0, 5, 0), 27, "cube plein")
end)

H.test("Dynamite : ni Noyau, ni couche trop dure, ni vide", function()
	for y = 1, PitRules.depth do
		for _, cell in PitRules.dynamiteSpot({}, 12, 0, y, 0) or {} do
			H.ok(not PitRules.isCoreRow(cell[2]), "jamais le Noyau")
		end
	end
	for _, cell in PitRules.dynamiteCells({}, 1, 0, 3, 0) do
		H.ok(
			Pit.Layers[PitRules.layerIndexAt(cell[2])].minPickaxe <= Pit.Dynamite.minPickaxe,
			"la pioche décide de la profondeur"
		)
	end
	H.eq(PitRules.dynamiteSpot({}, 12, 100, 1, 100), nil, "hors du Gouffre")
	local x, y, z = PitRules.cellAt(PitRules.worldOffset(3, 7, -2))
	H.ok(x == 3 and y == 7 and z == -2, "cellAt est l'inverse de worldOffset")
end)

H.test("Dynamite : chances affichées = 100 %", function()
	for index in Pit.Layers do
		local chance, odds = PitRules.gangueOdds(index)
		H.eq(chance, Pit.Layers[index].gangueChance, "chance par bloc")
		local sum = 0
		for _, entry in odds do
			sum += entry.percent
		end
		H.near(sum, 100, 1e-6, "somme couche " .. index)
	end
end)

H.test("Dynamite : produit et sauvegarde", function()
	local found = nil
	for _, item in Products.Items do
		if item.kind == "dynamite" then
			found = item
		end
	end
	H.ok(found ~= nil and found.random == true, "contenu aléatoire payant")
	for _, key in { found.nameKey, found.descKey, "err.dynamite.place", "dynamite.info" } do
		H.ok(Locale.get("fr-fr", key) ~= key and Locale.get("en-us", key) ~= key, "texte " .. key)
	end
	local clean = PitData.sanitize({
		dynamite = 3,
		gangues = {
			a = { item = "art_palette", rarity = "Common", state = "queued", paid = true },
			b = { item = "art_easel", rarity = "Common" },
		},
	})
	H.eq(clean.dynamite, 3, "stock gardé")
	H.eq(clean.gangues.a.paid, true, "marque payée gardée")
	H.eq(clean.gangues.b.paid, nil, "pas de marque inventée")
	H.eq(PitData.sanitize({ dynamite = -4 }).dynamite, 0, "jamais négatif")
	H.ok(PitData.hasRoom(clean, 27) and not PitData.hasRoom(clean, 499), "garde-fou")
end)
