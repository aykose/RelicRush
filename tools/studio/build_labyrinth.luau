-- À coller dans la barre de commande de Studio (mode édition) : construit Workspace.Labyrinths avec un labyrinthe PRÉCONSTRUIT par arène simultanée
-- (Combat.Expedition.arenas). Le décor est FIXE : toutes les salles possibles (colonne centrale + une salle de chaque côté de chaque salle de combat) et
-- toutes les portes possibles existent déjà ; le serveur choisit le plan de l'expédition avec LabyrinthRules.generate(graine) puis OUVRE ou SCELLE les
-- portes et allume les salles utilisées (module 7c). Rien n'est créé ni détruit pendant une expédition.
-- Formes simples et sombres (la passe esthétique viendra plus tard). Reconstruit tout si Workspace.Labyrinths existe déjà.
--
-- Structure : Labyrinth_N (Model) > Origin (centre de la salle de départ), Room_c{col}r{row} (Model : Floor, murs, piliers, torches),
--   Corridor_<a>_<b> (Model : sol, murs, porte Door), avec a = case de la rangée la plus au sud (puis la plus à l'ouest).
-- Repère : +Z = sud (départ), -Z = nord (boss) ; les colonnes -1 / 0 / +1 vont de l'ouest à l'est.

local RS = game:GetService("ReplicatedStorage")
local Labyrinth = require(RS.Shared.Config.Labyrinth)
local Combat = require(RS.Shared.Config.Combat)
local LabyrinthRules = require(RS.Shared.LabyrinthRules)

local old = workspace:FindFirstChild("Labyrinths")
if old then
	old:Destroy()
end

local COUNT = Combat.Expedition.arenas
local SIZE = Labyrinth.Layout.roomSize
local GAP = Labyrinth.Layout.gap
local DOOR = Labyrinth.Layout.doorWidth
local WALL = 2 -- épaisseur des murs
local FLOOR_TOP = 1
local pitchX, pitchZ = LabyrinthRules.pitch()
local BASE = Vector3.new(900, 0, -180) -- loin du cercle des musées (rayon ~140), de la plaza et des anciennes arènes
local SPACING = 420 -- distance entre deux labyrinthes (aucun ne voit l'autre)

local sand = Color3.fromRGB(120, 100, 70)
local dark = Color3.fromRGB(70, 58, 42)
local floorColor = Color3.fromRGB(95, 78, 55)

-- Cases possibles : toute la colonne centrale, plus une case de chaque côté de chaque salle de combat.
local cells = {} -- { col, row, kind }
local cellAt = {}
local function addCell(col, row, kind)
	local cell = { col = col, row = row, kind = kind }
	table.insert(cells, cell)
	cellAt[col .. "," .. row] = cell
end
for i, kind in Labyrinth.MainPath do
	addCell(0, i - 1, kind)
	if kind == "combat" then
		addCell(-1, i - 1, "side")
		addCell(1, i - 1, "side")
	end
end

local function part(parent, name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.Sandstone
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cellId(col, row)
	return "c" .. col .. "r" .. row
end

local folder = Instance.new("Folder")
folder.Name = "Labyrinths"

for index = 1, COUNT do
	local origin = BASE + Vector3.new(0, 0, (index - 1) * SPACING) -- centre de la salle de départ (rangée 0)
	local model = Instance.new("Model")
	model.Name = "Labyrinth_" .. index

	local function center(col, row)
		return origin + Vector3.new(col * pitchX, 0, -row * pitchZ)
	end

	local originPart = part(model, "Origin", Vector3.new(2, 0.4, 2), origin + Vector3.new(0, FLOOR_TOP, 0), Color3.fromRGB(255, 215, 90), Enum.Material.Neon)
	originPart.CanCollide = false
	originPart.Transparency = 0.6

	for _, cell in cells do
		local c = center(cell.col, cell.row)
		local room = Instance.new("Model")
		room.Name = "Room_" .. cellId(cell.col, cell.row)
		room:SetAttribute("Col", cell.col)
		room:SetAttribute("Row", cell.row)
		room:SetAttribute("BaseKind", cell.kind) -- start / combat / boss (colonne centrale) ou side (salle latérale, type choisi par la graine)

		local tint = floorColor
		if cell.kind == "boss" then
			tint = Color3.fromRGB(60, 45, 70)
		elseif cell.kind == "start" then
			tint = Color3.fromRGB(110, 95, 60)
		end
		part(room, "Floor", Vector3.new(SIZE.X, 1, SIZE.Z), c + Vector3.new(0, 0.5, 0), tint)

		-- Murs : un segment plein, ou deux segments avec une ouverture au centre là où une case voisine existe.
		local h = SIZE.Y / 2 + FLOOR_TOP
		local sides = {
			{ name = "North", dc = 0, dr = 1, along = "X", offset = Vector3.new(0, 0, -SIZE.Z / 2) },
			{ name = "South", dc = 0, dr = -1, along = "X", offset = Vector3.new(0, 0, SIZE.Z / 2) },
			{ name = "East", dc = 1, dr = 0, along = "Z", offset = Vector3.new(SIZE.X / 2, 0, 0) },
			{ name = "West", dc = -1, dr = 0, along = "Z", offset = Vector3.new(-SIZE.X / 2, 0, 0) },
		}
		for _, side in sides do
			local length = if side.along == "X" then SIZE.X else SIZE.Z
			local neighbour = cellAt[(cell.col + side.dc) .. "," .. (cell.row + side.dr)]
			local function wall(name, segLength, shift)
				local size = if side.along == "X" then Vector3.new(segLength, SIZE.Y, WALL) else Vector3.new(WALL, SIZE.Y, segLength)
				local delta = if side.along == "X" then Vector3.new(shift, 0, 0) else Vector3.new(0, 0, shift)
				part(room, name, size, c + side.offset + delta + Vector3.new(0, h - 0.5, 0), dark)
			end
			if neighbour == nil then
				wall("Wall" .. side.name, length, 0)
			else
				local seg = (length - DOOR) / 2
				wall("Wall" .. side.name .. "A", seg, -(DOOR + seg) / 2)
				wall("Wall" .. side.name .. "B", seg, (DOOR + seg) / 2)
			end
		end

		-- Piliers (obstacles) dans les salles de combat et du boss ; torches dans toutes.
		if cell.kind == "combat" or cell.kind == "boss" then
			for _, offset in Labyrinth.Layout.pillars do
				local o = Vector3.new(offset[1], 0, offset[2])
				local side = Labyrinth.Layout.pillarSize
				part(room, "Pillar", Vector3.new(side, SIZE.Y - 2, side), c + o + Vector3.new(0, (SIZE.Y - 2) / 2 + 1, 0), sand)
			end
		end
		for _, x in { -SIZE.X / 2 + 3, SIZE.X / 2 - 3 } do
			local torch = part(room, "Torch", Vector3.new(1, 1, 1), c + Vector3.new(x, 8, -SIZE.Z / 2 + 3), Color3.fromRGB(255, 150, 60), Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Range = 36
			light.Brightness = 1.5
			light.Color = Color3.fromRGB(255, 170, 90)
			light.Parent = torch
		end
		room.PrimaryPart = room:FindFirstChild("Floor") :: BasePart
		room.Parent = model
	end

	-- Couloirs + portes entre cases voisines (est et nord de chaque case, pour ne créer chaque couloir qu'une fois).
	for _, cell in cells do
		for _, step in { { 1, 0 }, { 0, 1 } } do
			local other = cellAt[(cell.col + step[1]) .. "," .. (cell.row + step[2])]
			if other ~= nil then
				-- a = la case la plus au sud / à l'ouest (ici `cell`), b = sa voisine à l'est / au nord.
				local a, b = cell, other
				local mid = (center(a.col, a.row) + center(b.col, b.row)) / 2
				local horizontal = step[1] == 1
				local corridor = Instance.new("Model")
				corridor.Name = "Corridor_" .. cellId(a.col, a.row) .. "_" .. cellId(b.col, b.row)
				corridor:SetAttribute("A", cellId(a.col, a.row))
				corridor:SetAttribute("B", cellId(b.col, b.row))
				local length = GAP + 2 * WALL -- recouvre l'épaisseur des murs des deux salles
				local floorSize = if horizontal then Vector3.new(length, 1, DOOR) else Vector3.new(DOOR, 1, length)
				part(corridor, "Floor", floorSize, mid + Vector3.new(0, 0.5, 0), floorColor)
				for _, sign in { -1, 1 } do
					local wallSize = if horizontal then Vector3.new(length, SIZE.Y, WALL) else Vector3.new(WALL, SIZE.Y, length)
					local shift = if horizontal then Vector3.new(0, 0, sign * (DOOR + WALL) / 2) else Vector3.new(sign * (DOOR + WALL) / 2, 0, 0)
					part(corridor, "Wall", wallSize, mid + shift + Vector3.new(0, SIZE.Y / 2 + FLOOR_TOP - 0.5, 0), dark)
				end
				-- Porte : fermée (solide) par défaut ; le serveur l'ouvre ou la scelle selon le plan.
				local doorSize = if horizontal then Vector3.new(2, SIZE.Y - 2, DOOR) else Vector3.new(DOOR, SIZE.Y - 2, 2)
				local door = part(corridor, "Door", doorSize, mid + Vector3.new(0, (SIZE.Y - 2) / 2 + FLOOR_TOP, 0), Color3.fromRGB(150, 110, 40), Enum.Material.Metal)
				door:SetAttribute("Closed", true)
				corridor.PrimaryPart = corridor:FindFirstChild("Floor") :: BasePart
				corridor.Parent = model
			end
		end
	end

	model.PrimaryPart = originPart
	model.Parent = folder
end

folder.Parent = workspace
local parts = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
return COUNT .. " labyrinthes créés, " .. #cells .. " salles possibles chacun, " .. parts .. " Parts au total (" .. math.floor(parts / COUNT) .. " par labyrinthe)"
