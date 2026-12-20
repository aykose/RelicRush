--!nocheck
-- Fouilles mode B (docs/PLAN_TOMBEAUX.md) : chaque plan a 1 salle de combat et une énigme, et reste valide.
local H = ...

H.test("Fouilles mode B : 1 salle de combat, une énigme, plans valides", function()
	local LabyrinthRules = H.shared("LabyrinthRules")
	local Labyrinth = H.shared("Config/Labyrinth")
	for _, name in { "normal", "classic" } do
		local variant = Labyrinth.Variants[name]
		for seed = 1, 60 do
			local layout = LabyrinthRules.generate(seed, variant)
			local ok, why = LabyrinthRules.validate(layout, variant)
			H.ok(ok, name .. " graine " .. seed .. " : " .. tostring(why))
			local counts = {}
			for _, room in layout.rooms do
				counts[room.kind] = (counts[room.kind] or 0) + 1
			end
			H.eq(counts.combat, 1, name .. " : une seule salle de combat")
			H.eq(counts.puzzle, 1, name .. " : une énigme")
		end
	end
end)
