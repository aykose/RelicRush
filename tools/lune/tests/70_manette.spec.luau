--!nocheck
-- Manette : deux actions possibles au même moment n'ont jamais la même touche (Config/Controls).
local H = ...

local Controls = H.shared("Config/Controls")

local function distinct(list, label)
	local seen = {}
	for _, key in list do
		H.ok(not seen[key], label)
		seen[key] = true
	end
end

H.test("Manette : pas de conflit au musée et au Gouffre", function()
	local P = Controls.Pad
	distinct(
		{ P.dig, P.buy, P.net, P.home, P.upgrades, P.bag, P.deposit, P.tutorialOk, P.closeMenu },
		"actions du musée"
	)
	distinct({ P.power, P.dodge }, "actions de la Fouille")
	distinct({ Controls.Prompt.sell, Controls.Prompt.move }, "vendre et coffre : même socle")
	H.ok(Controls.Prompt.wingAltar ~= P.buy, "l'autel est à portée d'achat du tapis")
end)
