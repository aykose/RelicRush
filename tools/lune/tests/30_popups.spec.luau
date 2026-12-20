--!nocheck
-- Tests de l'ordre d'apparition des écrans : un moment à la fois, priorité, oubli des vieux moments, pile du haut.
local H = ...

local PopupRules = H.shared("PopupRules")

H.test("Moments : un seul à la fois, puis le suivant", function()
	local state = PopupRules.new()
	local a = PopupRules.push(state, "reveal", 3, 0)
	PopupRules.push(state, "tutorialDone", 1, 0)
	local first = PopupRules.pick(state, 0)
	H.eq(first.kind, "reveal", "le premier sort")
	H.eq(PopupRules.pick(state, 0), nil, "rien tant que le premier est à l'écran")
	H.ok(PopupRules.finish(state, a), "fin du premier")
	H.eq(PopupRules.pick(state, 1).kind, "tutorialDone", "puis le suivant")
end)

H.test("Moments : priorité, puis ordre d'arrivée", function()
	local state = PopupRules.new()
	PopupRules.push(state, "hint", 0, 0)
	PopupRules.push(state, "tutorialDone", 1, 0)
	PopupRules.push(state, "reveal", 3, 0)
	PopupRules.push(state, "crate", 3, 0)
	local order = {}
	for _ = 1, 4 do
		local entry = PopupRules.pick(state, 0)
		table.insert(order, entry.kind)
		PopupRules.finish(state, entry.id)
	end
	H.eq(table.concat(order, ","), "reveal,crate,tutorialDone,hint", "le plus important d'abord")
end)

H.test("Moments : trop vieux = oublié, remplacement du même genre", function()
	local state = PopupRules.new()
	PopupRules.push(state, "feedback", 2, 0, 4)
	PopupRules.push(state, "hint", 0, 0)
	H.eq(PopupRules.pick(state, 5).kind, "hint", "le retour d'achat de 5 s est oublié")
	local other = PopupRules.new()
	PopupRules.push(other, "feedback", 2, 0, nil, "vieux", true)
	PopupRules.push(other, "feedback", 2, 1, nil, "neuf", true)
	H.eq(#other.waiting, 1, "un seul retour d'achat en attente")
	H.eq(PopupRules.pick(other, 1).payload, "neuf", "le plus récent")
	H.ok(not PopupRules.finish(other, 999), "fin inconnue : faux")
end)

H.test("Pile du haut : les bandeaux visibles se rangent, les cachés ne prennent pas de place", function()
	local y = PopupRules.stack({ 100, 0, 40, 30 }, 8, 6)
	H.eq(y[1], 8, "premier en haut")
	H.eq(y[2], 114, "caché : position courante")
	H.eq(y[3], 114, "le suivant ne laisse pas de trou")
	H.eq(y[4], 160, "sous le précédent")
end)

H.test("Écran à lire : bouton bloqué au début", function()
	local PopupRules = H.shared("PopupRules")
	H.eq(PopupRules.lockLeft(10, 10, 6), 6, "à l'ouverture")
	H.eq(PopupRules.lockLeft(10, 14.2, 6), 2, "arrondi au-dessus")
	H.eq(PopupRules.lockLeft(10, 30, 6), 0, "débloqué")
end)
