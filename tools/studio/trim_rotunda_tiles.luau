-- Damier autour du Gouffre (2026-12-23) : à lancer dans Studio en mode Edit après build_rotunda, puis sauvegarder la place. Réexécutable.
-- Avant, les 48 cases étaient des rectangles posés en cercle, tous à la même hauteur : elles se chevauchaient côté Gouffre (0,9 stud), et deux faces
-- au même endroit clignotent (z-fighting). Ici chaque case est taillée en éventail : les bords se touchent, sans chevauchement ni trou.
local COUNT, RADIUS, DEPTH, THICKNESS = 48, 74, 11, 0.1
local HALF = math.pi / COUNT -- demi-angle d'une case
local floor = workspace.Rotunda.Floor

local tiles = {}
for _, p in floor:GetChildren() do
	if p.ClassName == "Part" and p.Shape == Enum.PartType.Block and math.abs(p.Size.Z - DEPTH) < 0.01 then
		local flat = Vector2.new(p.Position.X, p.Position.Z).Magnitude
		if math.abs(flat - RADIUS) < 0.05 then
			table.insert(tiles, p)
		end
	end
end
if #tiles == 0 then
	return "damier déjà taillé, rien à faire"
end
assert(#tiles == COUNT, "nombre de cases inattendu : " .. #tiles)

-- Une seule case taillée, puis copiée 48 fois (même forme pour toutes : une seule géométrie en mémoire).
local base = tiles[1]:Clone()
base.Size = Vector3.new(2 * (RADIUS + DEPTH / 2) * math.tan(HALF) + 0.2, THICKNESS, DEPTH)
base.Parent = workspace
local cutters = {}
for _, side in { -1, 1 } do
	local cutter = Instance.new("Part")
	cutter.Anchored = true
	cutter.Size = Vector3.new(4, 2, DEPTH * 3)
	-- L'axe de la Rotonde est à RADIUS devant la case (-Z) : la face intérieure du couteau suit le rayon.
	cutter.CFrame = base.CFrame
		* CFrame.new(0, 0, -RADIUS)
		* CFrame.Angles(0, side * HALF, 0)
		* CFrame.new(side * 2, 0, RADIUS)
	cutter.Parent = workspace
	table.insert(cutters, cutter)
end
local ok, shape = pcall(function()
	return base:SubtractAsync(cutters, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
end)
local offset = ok and base.CFrame:ToObjectSpace(shape.CFrame)
base:Destroy()
for _, cutter in cutters do
	cutter:Destroy()
end
assert(ok, shape)

for _, old in tiles do
	local tile = shape:Clone()
	tile.Name = "Tile"
	tile.UsePartColor = true
	tile.CFrame = old.CFrame * offset
	for _, property in
		{ "Color", "Material", "Reflectance", "Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow" }
	do
		tile[property] = old[property]
	end
	tile.Parent = floor
	old:Destroy()
end
return "damier taillé : " .. #tiles .. " cases, taille " .. tostring(shape.Size)
