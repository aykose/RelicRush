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
