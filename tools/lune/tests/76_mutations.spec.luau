--!nocheck
-- Filtre « Mutation » du Catalogue : couples relique + mutation, sauvegarde, choix du menu, textes.
local H = ...

local CodexRules = H.shared("CodexRules")
local Relics = H.shared("Config/Relics")
local Locale = H.shared("Config/Locale")
local Controls = H.shared("Config/Controls")

local function itemOf(wing)
	for _, item in Relics.Items do
		if item.wing == wing then
			return item.id
		end
	end
end
local classic, egypt = itemOf("Classic"), itemOf("Egypt")

H.test("Mutations : couples découverts, publiés et relus", function()
	local found = {}
	CodexRules.discoverMutations(found, {
		a = { item = classic, mutation = "Marble" },
		b = { item = classic },
		c = { item = classic, mutation = "inconnue" },
		d = { item = "inconnue", mutation = "Marble" },
	})
	CodexRules.discoverMutations(found, { { item = egypt, mutation = "Golden" } })
	H.eq(found.Marble[classic], true, "relique + mutation")
	H.eq(found.inconnue, nil, "mutation inconnue refusée")
	H.eq(found.Marble.inconnue, nil, "relique inconnue refusée")
	local text = CodexRules.encodeMutations(found)
	local back = CodexRules.decodeMutations(text)
	H.eq(CodexRules.encodeMutations(back), text, "aller-retour")
	H.eq(back.Golden[egypt], true, "relecture côté client")
	H.eq(next(CodexRules.decodeMutations("")), nil, "joueur sans mutation")
end)

H.test("Mutations : sauvegarde nettoyée", function()
	local clean = CodexRules.cleanMutations({
		Marble = { [classic] = true, inconnue = true },
		Sand = true,
		x = { [classic] = true },
	})
	H.eq(CodexRules.encodeMutations(clean), "Marble=" .. classic, "seuls les couples connus restent")
	H.eq(next(CodexRules.cleanMutations(nil)), nil, "ancienne sauvegarde sans le champ")
end)

H.test("Mutations : choix du menu par Aile", function()
	for _, wing in { "Classic", "Aztec", "Egypt" } do
		local list = CodexRules.mutationChoices(wing, {})
		H.eq(#list, 4, "4 mutations")
		H.ok(list[1].chance > list[4].chance, "de la plus fréquente à la plus rare")
		for _, mutation in list do
			H.ok(Locale.get("fr-fr", mutation.nameKey) ~= mutation.nameKey, "nom traduit")
		end
	end
	local event = { Frozen = { [classic] = true } }
	H.eq(#CodexRules.mutationChoices("Classic", event), 5, "événement trouvé dans cette Aile")
	H.eq(#CodexRules.mutationChoices("Egypt", event), 4, "pas dans l'autre")
end)

H.test("Manette : L1 et R1 restent à la barre d'inventaire", function()
	for _, key in Controls.Pad do
		H.ok(not string.find(tostring(key), "ButtonL1") and not string.find(tostring(key), "ButtonR1"), "touche libre")
	end
end)
