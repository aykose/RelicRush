--!nocheck
-- Écran de fin des Fouilles : quelles cartes, et le joueur ne reste jamais bloqué sans carte à toucher.
local H = ...
local EndCards = H.shared("EndCards")
local Digs = H.shared("Config/Digs")
local DigLooks = H.shared("Config/DigLooks")
local Icons = H.shared("Config/Icons")

local function kinds(payload)
	local list = {}
	local cards = EndCards.build(EndCards.read(payload))
	for _, card in cards do
		table.insert(list, card.kind .. (if card.locked then "*" else ""))
	end
	return table.concat(list, " "), EndCards.toFlip(cards), cards
end

H.test("Cartes : victoire complète = relique, Gangue, caisse, Fragments", function()
	local list, flips, cards = kinds({
		outcome = "victory",
		base = 40,
		bonus = 15,
		converted = 0,
		crate = true,
		gangue = true,
		painting = "placed",
	})
	H.eq(list, "relic gangue crate fragments")
	H.eq(flips, 4)
	H.eq(cards[4].amount, 55)
end)

H.test("Cartes : défaite = Fragments, puis deux cartes fermées", function()
	local list, flips = kinds({ outcome = "defeat", base = 10, bonus = 5, converted = 0, crate = false })
	H.eq(list, "fragments gangue* crate*")
	H.eq(flips, 1)
end)

H.test("Cartes : sans combattre, rien à toucher (l'écran se ferme seul)", function()
	local _, flips = kinds({ outcome = "defeat", base = 0, bonus = 0, converted = 0, crate = false, played = false })
	H.eq(flips, 0)
end)

H.test("Cartes : résumé abîmé lu sans erreur", function()
	H.eq(EndCards.read("x"), nil)
	local summary = EndCards.read({ outcome = 3, base = 0 / 0, bonus = -4, converted = "a" })
	H.eq(summary.fragments, 0)
	H.eq(summary.victory, false)
end)

H.test("Chaque Fouille a son habillage, avec des images qui existent", function()
	for _, dig in Digs.List do
		local look = DigLooks.List[dig.id]
		H.ok(look ~= nil, "habillage de " .. dig.id)
		for _, name in { look.power, look.dodge, look.boss, look.relic } do
			H.ok(Icons.get(name) ~= "", "image " .. name)
		end
	end
	H.eq(DigLooks.get("inconnue"), DigLooks.List.Classic)
end)
