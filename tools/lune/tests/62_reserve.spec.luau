--!nocheck
-- Tests de la Réserve : ranger, exposer, échanger, jamais de relique perdue ni dupliquée.
local H = ...

local ReserveRules = H.shared("ReserveRules")

local function ids()
	local n = 0
	return function()
		n += 1
		return "id" .. n
	end
end

local function count(relics, list)
	local n = #list
	for _ in relics do
		n += 1
	end
	return n
end

H.test("Réserve : ranger une relique du musée", function()
	local relics =
		{ a = { item = "art_easel", slot = 1 }, b = { item = "egypt_scarab", mutation = "Golden", slot = 2 } }
	local list = {}
	local entry = ReserveRules.store(relics, list, "b", 10, ids())
	H.ok(entry ~= nil, "rangée")
	H.eq(relics.b, nil, "plus dans le musée")
	H.eq(list[1].item, "egypt_scarab", "dans la Réserve")
	H.eq(list[1].mutation, "Golden", "mutation gardée")
	H.eq(list[1].kept, true, "rangée par le joueur")
	H.eq(ReserveRules.isPending(list[1]), false, "pas reposée toute seule")
	H.eq(ReserveRules.store(relics, list, "zz", 10, ids()), nil, "relique inconnue refusée")
	H.eq(ReserveRules.store(relics, list, "a", 1, ids()), nil, "plafond atteint : refusé")
	H.ok(relics.a ~= nil, "refus : rien n'a bougé")
end)

H.test("Réserve : exposer sur une vitrine libre puis échanger", function()
	local make = ids()
	local relics = { a = { item = "art_easel", slot = 1 } }
	local list = { { id = "r1", item = "egypt_scarab", mutation = "Void" }, { id = "r2", item = "art_vase" } }
	local before = count(relics, list)
	local ok = ReserveRules.expose(relics, list, "r1", 2, "new1", make)
	H.eq(ok, true, "exposée")
	H.eq(relics.new1.slot, 2, "sur la vitrine 2")
	H.eq(relics.new1.mutation, "Void", "mutation gardée")
	H.eq(#list, 1, "sortie de la Réserve")
	H.eq(count(relics, list), before, "rien perdu ni dupliqué")
	-- Échange : r2 prend la vitrine 1, l'ancienne relique va à sa place dans la Réserve.
	ok = ReserveRules.expose(relics, list, "r2", 1, "new2", make)
	H.eq(ok, true, "échangée")
	H.eq(relics.a, nil, "l'ancienne relique a quitté la vitrine")
	H.eq(relics.new2.item, "art_vase", "la nouvelle est posée")
	H.eq(list[1].item, "art_easel", "l'ancienne est dans la Réserve, même position")
	H.eq(list[1].kept, true, "rangée")
	H.eq(count(relics, list), before, "toujours rien perdu")
	local bad = ReserveRules.expose(relics, list, "nope", 3, "new3", make)
	H.eq(bad, false, "entrée inconnue refusée")
	bad = ReserveRules.expose(relics, list, list[1].id, 3, "new2", make)
	H.eq(bad, false, "identifiant de relique déjà pris : refusé")
end)

H.test("Réserve : identifiants, encodage et lecture", function()
	local list = { { item = "art_easel" }, { id = "x", item = "egypt_scarab", mutation = "Golden", kept = true } }
	H.eq(ReserveRules.ensureIds(list, ids()), 1, "une entrée sans identifiant")
	H.eq(list[1].id, "id1", "identifiant donné")
	local raw = ReserveRules.encode(list, 10)
	local back = ReserveRules.decode(raw)
	H.eq(#back, 2, "deux entrées relues")
	H.eq(back[1].mutation, nil, "sans mutation")
	H.eq(back[1].kept, false, "en attente")
	H.eq(back[2].mutation, "Golden", "mutation relue")
	H.eq(back[2].kept, true, "rangée relue")
	H.eq(#ReserveRules.decode(ReserveRules.encode(list, 1)), 1, "limite d'entrées")
	H.eq(#ReserveRules.decode("garbage;;|x||"), 0, "entrées illisibles ignorées")
	H.eq(#ReserveRules.decode(nil), 0, "rien à lire")
	local taken = ReserveRules.take(list, "x")
	H.eq(taken.item, "egypt_scarab", "retirée")
	H.eq(#list, 1, "une de moins")
	H.eq(ReserveRules.take(list, "x"), nil, "déjà retirée")
end)

H.test("Réserve : reliques en double", function()
	local list = { { item = "a" }, { item = "b" }, { item = "b", mutation = "Golden" }, { item = "c" } }
	local doubles = ReserveRules.duplicates(list, { "a", "a", "z" })
	H.eq(doubles.a, true, "aussi exposée au musée")
	H.eq(doubles.b, true, "deux fois dans la Réserve, mutation comprise")
	H.eq(doubles.c, nil, "une seule : pas un double")
	H.eq(doubles.z, nil, "seulement au musée : rien à signaler")
end)

H.test("Rebirth : ce qui survit dépend du niveau, Réserve comprise", function()
	local RebirthRules = H.shared("RebirthRules")
	H.eq(RebirthRules.keepOrderFor(1), 4, "Rebirth 1 : Épique et plus")
	H.eq(RebirthRules.keepOrderFor(4), 4, "Rebirth 4 : Épique et plus")
	H.eq(RebirthRules.keepOrderFor(5), 5, "Rebirth 5 : Légendaire et plus")
	H.eq(RebirthRules.keepOrderFor(30), 5, "Rebirth 30 : Légendaire et plus")
	H.eq(RebirthRules.keepOrderFor(nil), 5, "sans niveau : Légendaire et plus")
	H.eq(RebirthRules.keepRarityKey(1), "rarity.epic", "texte du Rebirth 1 : Épique")
	H.eq(RebirthRules.keepRarityKey(5), "rarity.legendary", "texte du Rebirth 5 : Légendaire")
	H.eq(RebirthRules.loseRarityKey(1), "rarity.rare", "perdu au Rebirth 1 : Rare et moins")
	H.eq(RebirthRules.loseRarityKey(5), "rarity.epic", "perdu au Rebirth 5 : Épique et moins")
	H.eq(RebirthRules.isKept("egypt_was", 1), true, "Épique gardée au Rebirth 1")
	H.eq(RebirthRules.isKept("egypt_was", 5), false, "Épique perdue au Rebirth 5")
	H.eq(RebirthRules.isKept("egypt_scarab", 1), false, "Commune perdue")
	local list = { { item = "egypt_scarab" }, { item = "egypt_was", kept = true }, { item = "egypt_mask_tut" } }
	local kept, lost = RebirthRules.planReserve(list, 1)
	H.eq(#kept, 2, "Rebirth 1 : Épique et Légendaire gardées")
	H.eq(lost, 1, "Commune perdue")
	kept, lost = RebirthRules.planReserve(list, 5)
	H.eq(#kept, 1, "Rebirth 5 : seule la Légendaire")
	H.eq(lost, 2, "deux perdues")
	H.eq(#list, 3, "la liste d'origine n'est pas touchée")
	local lostIds = RebirthRules.plan({ a = { item = "egypt_was" }, b = { item = "egypt_scarab" } }, nil, 2)
	H.eq(#lostIds, 1, "musée au Rebirth 2 : seule la Commune part")
end)

H.test("Rebirth : une relique exigée rangée dans la Réserve compte, et elle est gardée", function()
	local RebirthRules = H.shared("RebirthRules")
	local reserve = { { id = "r1", item = "art_great_wave" }, { id = "r2", item = "art_palette" } }
	H.eq(RebirthRules.evaluate({}, 0).ok, false, "sans la relique : refusé")
	local evaluation = RebirthRules.evaluate(RebirthRules.withReserve({}, reserve), 0)
	H.eq(evaluation.ok, true, "relique en Réserve : accepté")
	local kept, lost = RebirthRules.planReserve(reserve, 1, evaluation.protect)
	H.eq(#kept, 1)
	H.eq(kept[1].id, "r1", "la relique exigée est gardée")
	H.eq(lost, 1)
	-- Au musée ET en Réserve : c'est celle du musée qui sert.
	local both = RebirthRules.evaluate(RebirthRules.withReserve({ a = { item = "art_great_wave" } }, reserve), 0)
	H.eq(both.protect.a, true)
	H.eq(#RebirthRules.planReserve(reserve, 1, both.protect), 0)
end)

H.test("Rebirth : un cadeau valable à chaque niveau jouable", function()
	local RebirthRules = H.shared("RebirthRules")
	local Config = H.shared("Config/Rebirth")
	local Pit = H.shared("Config/Pit")
	H.eq(#Config.Gifts, #Config.Levels, "autant de cadeaux que de niveaux")
	for level, gift in Config.Gifts do
		H.ok(gift.gangues ~= nil and gift.gangues.count >= 1, "Gangues au niveau " .. level)
		H.ok(Config.GangueWeights[gift.gangues.size] ~= nil, "taille connue au niveau " .. level)
		local extras = 0
		for _, key in { "crate", "dynamite", "luckMinutes", "fragments" } do
			extras += if gift[key] ~= nil then 1 else 0
		end
		H.ok(extras >= 1 and extras <= 2, "un ou deux extras au niveau " .. level)
		H.ok(gift.crate == nil or gift.crate.id == "basic" or gift.crate.id == "choice", "caisse connue " .. level)
	end
	for size, weights in Config.GangueWeights do
		for rarity in weights do
			H.eq(Pit.GangueSizeByRarity[rarity], size, rarity .. " sort bien d'une Gangue " .. size)
		end
	end
	H.eq(RebirthRules.rollGangueRarity("small", 0), "Common", "petit tirage : Commune")
	H.eq(RebirthRules.rollGangueRarity("small", 0.99), "Uncommon", "grand tirage : Peu commune")
	H.eq(RebirthRules.rollGangueRarity("medium", 0.79), "Rare", "Gangue moyenne : Rare")
	H.eq(RebirthRules.rollGangueRarity("large", 0.95), "Mythic", "grosse Gangue : Mythique")
end)
