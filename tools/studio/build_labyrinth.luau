-- À coller dans la barre de commande de Studio (mode édition) : construit Workspace.Labyrinths avec un labyrinthe PRÉCONSTRUIT par arène simultanée
-- (Combat.Expedition.arenas). Le décor est FIXE : toutes les cellules de la grille (Labyrinth.Maze.cols x rows) et TOUS les couloirs possibles entre cellules
-- voisines existent déjà, chacun avec une porte. Le serveur tire le plan de l'expédition avec LabyrinthRules.generate(graine), puis laisse FERMÉES les portes du
-- plan (il les ouvre selon la progression) et SCELLE toutes les autres : un passage non tiré est donc un mur. Les piliers existent dans toutes les cellules mais
-- le serveur masque ceux des cellules qui ne sont pas des salles de combat ou du boss. Rien n'est créé ni détruit pendant une expédition.
-- Formes simples et sombres (la passe esthétique viendra plus tard). Reconstruit tout si Workspace.Labyrinths existe déjà.
--
-- Structure : Labyrinth_N (Model) > Origin (centre de la cellule colonne 0, rangée 0, au sud-ouest ; argument `origin` de LabyrinthRules),
--   Room_c{col}r{row} (Model : Floor, murs, piliers, torche), Corridor_<a>_<b> (Model : sol, murs, porte Door), avec a = case de la rangée la plus au sud
--   (puis la plus à l'ouest). Repère : +Z = sud, -Z = nord ; les colonnes vont de l'ouest (0) à l'est.

local RS = game:GetService("ReplicatedStorage")
local Labyrinth = require(RS.Shared.Config.Labyrinth)
local Combat = require(RS.Shared.Config.Combat)

local old = workspace:FindFirstChild("Labyrinths")
if old then
	old:Destroy()
end

local COUNT = Combat.Expedition.arenas
local COLS, ROWS = Labyrinth.Maze.cols, Labyrinth.Maze.rows
local SIZE = Labyrinth.Layout.roomSize
local GAP = Labyrinth.Layout.gap
local DOOR = Labyrinth.Layout.doorWidth
local WALL = 2 -- épaisseur des murs
local FLOOR_TOP = 1
local pitchX, pitchZ = SIZE.X + GAP, SIZE.Z + GAP -- pas de la grille (identique à LabyrinthRules.pitch)
local BASE = Vector3.new(900, 0, -180) -- loin du cercle des musées (rayon ~140) et de la plaza
local SPACING = (ROWS * pitchZ) + 120 -- distance entre deux labyrinthes (aucun ne voit l'autre)

local sand = Color3.fromRGB(120, 100, 70)
local dark = Color3.fromRGB(70, 58, 42)
local floorColor = Color3.fromRGB(95, 78, 55)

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

local function inGrid(col, row)
	return col >= 0 and col < COLS and row >= 0 and row < ROWS
end

local folder = Instance.new("Folder")
folder.Name = "Labyrinths"

for index = 1, COUNT do
	local origin = BASE + Vector3.new(0, 0, (index - 1) * SPACING) -- centre de la cellule (0, 0)
	local model = Instance.new("Model")
	model.Name = "Labyrinth_" .. index

	local function center(col, row)
		return origin + Vector3.new(col * pitchX, 0, -row * pitchZ)
	end

	local originPart = part(model, "Origin", Vector3.new(2, 0.4, 2), origin + Vector3.new(0, FLOOR_TOP, 0), Color3.fromRGB(255, 215, 90), Enum.Material.Neon)
	originPart.CanCollide = false
	originPart.Transparency = 0.6

	for row = 0, ROWS - 1 do
		for col = 0, COLS - 1 do
			local c = center(col, row)
			local room = Instance.new("Model")
			room.Name = "Room_" .. cellId(col, row)
			room:SetAttribute("Col", col)
			room:SetAttribute("Row", row)

			part(room, "Floor", Vector3.new(SIZE.X, 1, SIZE.Z), c + Vector3.new(0, 0.5, 0), floorColor)

			-- Murs : un segment plein, ou deux segments avec une ouverture au centre là où une cellule voisine existe (le couloir y passe).
			local h = SIZE.Y / 2 + FLOOR_TOP
			local sides = {
				{ name = "North", dc = 0, dr = 1, along = "X", offset = Vector3.new(0, 0, -SIZE.Z / 2) },
				{ name = "South", dc = 0, dr = -1, along = "X", offset = Vector3.new(0, 0, SIZE.Z / 2) },
				{ name = "East", dc = 1, dr = 0, along = "Z", offset = Vector3.new(SIZE.X / 2, 0, 0) },
				{ name = "West", dc = -1, dr = 0, along = "Z", offset = Vector3.new(-SIZE.X / 2, 0, 0) },
			}
			for _, side in sides do
				local length = if side.along == "X" then SIZE.X else SIZE.Z
				local function wall(name, segLength, shift)
					local size = if side.along == "X" then Vector3.new(segLength, SIZE.Y, WALL) else Vector3.new(WALL, SIZE.Y, segLength)
					local delta = if side.along == "X" then Vector3.new(shift, 0, 0) else Vector3.new(0, 0, shift)
					part(room, name, size, c + side.offset + delta + Vector3.new(0, h - 0.5, 0), dark)
				end
				if not inGrid(col + side.dc, row + side.dr) then
					wall("Wall" .. side.name, length, 0)
				else
					local seg = (length - DOOR) / 2
					wall("Wall" .. side.name .. "A", seg, -(DOOR + seg) / 2)
					wall("Wall" .. side.name .. "B", seg, (DOOR + seg) / 2)
				end
			end

			-- Piliers (le serveur masque ceux des cellules qui ne sont pas des salles de combat ou du boss) et une torche.
			for _, offset in Labyrinth.Layout.pillars do
				local side = Labyrinth.Layout.pillarSize
				local pillar = part(
					room,
					"Pillar",
					Vector3.new(side, SIZE.Y - 2, side),
					c + Vector3.new(offset[1], (SIZE.Y - 2) / 2 + 1, offset[2]),
					sand
				)
				pillar:SetAttribute("Solid", true)
			end
			local torch = part(room, "Torch", Vector3.new(1, 1, 1), c + Vector3.new(0, 8, -SIZE.Z / 2 + 3), Color3.fromRGB(255, 150, 60), Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Range = 30
			light.Brightness = 1.5
			light.Color = Color3.fromRGB(255, 170, 90)
			light.Parent = torch
			room.PrimaryPart = room:FindFirstChild("Floor")
			room.Parent = model
		end
	end

	-- Couloirs + portes entre cellules voisines (est et nord de chaque cellule, pour ne créer chaque couloir qu'une fois).
	for row = 0, ROWS - 1 do
		for col = 0, COLS - 1 do
			for _, step in { { 1, 0 }, { 0, 1 } } do
				local ocol, orow = col + step[1], row + step[2]
				if inGrid(ocol, orow) then
					local mid = (center(col, row) + center(ocol, orow)) / 2
					local horizontal = step[1] == 1
					local corridor = Instance.new("Model")
					corridor.Name = "Corridor_" .. cellId(col, row) .. "_" .. cellId(ocol, orow)
					corridor:SetAttribute("A", cellId(col, row))
					corridor:SetAttribute("B", cellId(ocol, orow))
					local length = GAP + 2 * WALL -- recouvre l'épaisseur des murs des deux cellules
					local floorSize = if horizontal then Vector3.new(length, 1, DOOR) else Vector3.new(DOOR, 1, length)
					part(corridor, "Floor", floorSize, mid + Vector3.new(0, 0.5, 0), floorColor)
					for _, sign in { -1, 1 } do
						local wallSize = if horizontal then Vector3.new(length, SIZE.Y, WALL) else Vector3.new(WALL, SIZE.Y, length)
						local shift = if horizontal then Vector3.new(0, 0, sign * (DOOR + WALL) / 2) else Vector3.new(sign * (DOOR + WALL) / 2, 0, 0)
						part(corridor, "Wall", wallSize, mid + shift + Vector3.new(0, SIZE.Y / 2 + FLOOR_TOP - 0.5, 0), dark)
					end
					-- Porte : fermée (solide) par défaut ; le serveur l'ouvre ou la scelle selon le plan et la progression.
					local doorSize = if horizontal then Vector3.new(2, SIZE.Y - 2, DOOR) else Vector3.new(DOOR, SIZE.Y - 2, 2)
					local door = part(corridor, "Door", doorSize, mid + Vector3.new(0, (SIZE.Y - 2) / 2 + FLOOR_TOP, 0), Color3.fromRGB(150, 110, 40), Enum.Material.Metal)
					door:SetAttribute("Closed", true)
					corridor.PrimaryPart = corridor:FindFirstChild("Floor")
					corridor.Parent = model
				end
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
return COUNT .. " labyrinthes créés, " .. (COLS * ROWS) .. " cellules chacun, " .. parts .. " Parts au total (" .. math.floor(parts / COUNT) .. " par labyrinthe)"
