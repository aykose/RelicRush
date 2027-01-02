--!nocheck
-- Temple du Serpent : plan à étages, portes, pièges, rocher.
local H = ...
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local Labyrinth = H.shared("Config/Labyrinth")
local Rules = H.shared("LabyrinthRules")
local Temple = H.shared("Config/Temple")

local plan = Labyrinth.TemplePlan

H.test("Temple : chaque porte du plan existe, chaque salle a sa place, 3 morceaux", function()
	local pieces = 0
	for _, room in plan.rooms do
		H.ok(room.center ~= nil and room.size ~= nil, "place de la salle " .. room.row)
		pieces += if room.pieceSpots ~= nil then 1 else 0
	end
	H.eq(pieces, Labyrinth.Variants.aztec.pieces, "un morceau par salle avant le boss")
	for _, door in plan.doors do
		local a, b = door[1], door[2]
		H.ok(Temple.Doors[`Corridor_c{a[1]}r{a[2]}_c{b[1]}r{b[2]}`] ~= nil, "porte " .. b[2])
	end
end)

H.test("Temple : deux salles l'une au-dessus de l'autre ne se confondent pas", function()
	local layout = Rules.generate(1, Labyrinth.Variants.aztec)
	local origin = Vector3.new(-1500, 1, 700)
	for id, room in layout.rooms do
		local center = Rules.roomCenter(layout, id, origin)
		H.eq(Rules.roomAt(layout, center + Vector3.new(0, 3, 0), origin), id, room.kind)
		H.eq(Rules.roomBounds(layout, id, origin, 0).floorY, center.Y, "sol de " .. room.kind)
	end
end)

H.test("Temple : le rocher avance toujours, s'arrête au bout, et un joueur qui part aussitôt lui échappe", function()
	local g = Temple.Gauntlet
	local length = g.boulderTo - g.boulderFrom
	local before = 0
	H.eq(Temple.boulderTravel(-1), 0, "pas encore parti")
	for step = 1, 200 do
		local travelled = Temple.boulderTravel(step * 0.05)
		H.ok(travelled >= before and travelled <= length, "avance")
		before = travelled
		-- Joueur à 16 studs/s (sans bonus de Fouille), parti 0,4 s après avoir pris le morceau, devant l'autel
		local runner = -152 + 16 * math.max(0, step * 0.05 + g.boulderDelay - 0.4)
		if runner < g.boulderTo + g.boulderRadius then
			H.ok(runner - (g.boulderFrom + travelled) > g.boulderRadius, "rattrapé à " .. step)
		end
	end
	H.eq(before, length, "arrivé")
	H.ok(g.boulderDamage < H.shared("Config/Combat").Player.maxHealth, "ne tue pas d'un coup")
end)

H.test("Temple : aucun passage à côté de la grille du serpent", function()
	local grid = Temple.Doors.Corridor_c0r3_c0r4
	for x = -13, 13, 0.5 do
		local closed = math.abs(x) <= grid.s.X / 2
		for _, solid in Temple.Solids do
			closed = closed
				or (
					solid.kind == "wall"
					and math.abs(x - solid.p.X) <= solid.s.X / 2
					and math.abs(grid.p.Z - solid.p.Z) <= solid.s.Z / 2 + grid.s.Z / 2
					and solid.p.Y + solid.s.Y / 2 >= 70
				)
		end
		H.ok(closed or math.abs(math.abs(x) - 10.8) < 0.2, "ouvert à x = " .. x)
	end
end)
