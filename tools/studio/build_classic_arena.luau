-- À exécuter dans Studio (mode édition, outil execute_luau ou barre de commande) : construit les arènes de la Fouille CLASSIQUE (Réserves du musée) dans Workspace.Labyrinths,
-- sous les noms « LabyrinthClassic_1 .. N » (Digs.arenaPrefix). N'efface QUE les arènes classiques (jamais les labyrinthes d'Égypte, contrairement à build_labyrinth.luau).
-- Le plan vient de Labyrinth.ClassicPlan (6 salles : 3 de combat, 2 à fouiller, le boss) ; les tailles de Labyrinth.ClassicGeometry. Les passages sont de larges arches OUVERTES
-- (pièce « Door » invisible, attribut Archway) ; le passage du boss est fermé par le GRAND TABLEAU (« Door » avec l'attribut Painting) qui coulisse vers le bas dans le sol.
-- Formes simples (la passe décor 3D viendra après) : l'ambiance voulue est chaude, boisée et ambrée, sérieuse sans être sombre.
--
-- Structure (même convention que les labyrinthes d'Égypte, lue par LabyrinthService) : LabyrinthClassic_N (Model) > Origin (centre de la cellule colonne 0, rangée 0),
--   Room_c{col}r{row} (Model : Floor, murs, plafond, lampes, dossier PieceSpots), Corridor_<a>_<b> (Model : sol, murs, plafond, « Door »).
--   Repère : +Z = sud, -Z = nord ; les colonnes vont de l'ouest (0) à l'est.
-- PieceSpots : dans chaque salle « search » et le départ, des Parts invisibles « PieceSpot » (emplacements possibles des morceaux du tableau) ; le serveur en tire quelques-uns.

local RS = game:GetService("ReplicatedStorage")
local Labyrinth = require(RS.Shared.Config.Labyrinth)
local Digs = require(RS.Shared.Config.Digs)

local dig = nil
for _, entry in Digs.List do
	if entry.id == "Classic" then
		dig = entry
	end
end
assert(dig ~= nil, "Fouille Classique absente de Config/Digs")

local plan = Labyrinth.ClassicPlan
local geometry = Labyrinth.ClassicGeometry
local COLS, ROWS = Labyrinth.ClassicMaze.cols, Labyrinth.ClassicMaze.rows
local SIZE = geometry.roomSize
local GAP = geometry.gap
local DOOR = 30 -- largeur des passages : très larges, pour une salle « ouverte » (et un pouce sur mobile)
local WALL = 2
local FLOOR_TOP = 1
local pitchX, pitchZ = SIZE.X + GAP, SIZE.Z + GAP
local BASE = Vector3.new(900, 0, -700) -- à l'est, au nord des labyrinthes d'Égypte (qui occupent z de -495 à +700) ; aucun ne voit l'autre
local SPACING = ROWS * pitchZ + 140 -- les arènes s'empilent vers le nord (-Z)
local PAINTING_HEIGHT = SIZE.Y - 2

local floorColor = Color3.fromRGB(128, 92, 60)
local wallColor = Color3.fromRGB(140, 118, 92)
local trimColor = Color3.fromRGB(96, 70, 48)
local lampColor = Color3.fromRGB(255, 214, 150)
local gold = Color3.fromRGB(214, 168, 74)

local folder = workspace:FindFirstChild("Labyrinths")
assert(folder ~= nil, "Workspace.Labyrinths absent : construire d'abord les labyrinthes d'Égypte")
for _, child in folder:GetChildren() do
	if string.sub(child.Name, 1, #dig.arenaPrefix) == dig.arenaPrefix then
		child:Destroy()
	end
end

local function part(parent, name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.Concrete
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cellId(col, row)
	return "c" .. col .. "r" .. row
end

-- Passages du plan, dans les deux sens : clé « col,row>col,row ».
local planned = {}
local function key(a, b)
	return a[1] .. "," .. a[2] .. ">" .. b[1] .. "," .. b[2]
end
for _, pair in plan.doors do
	planned[key(pair[1], pair[2])] = true
	planned[key(pair[2], pair[1])] = true
end
local function isPlanned(col, row, ocol, orow)
	return planned[key({ col, row }, { ocol, orow })] == true
end
local function isBossDoor(col, row, ocol, orow)
	local a, b = plan.bossDoor[1], plan.bossDoor[2]
	return (a[1] == col and a[2] == row and b[1] == ocol and b[2] == orow)
		or (b[1] == col and b[2] == row and a[1] == ocol and a[2] == orow)
end

local function lamp(parent, name, position)
	local bulb = part(parent, name, Vector3.new(4, 0.4, 4), position, lampColor, Enum.Material.Neon)
	bulb.CanCollide = false
	bulb.CanQuery = false
	bulb.CanTouch = false
	bulb.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 205, 140)
	light.Brightness = 1.4
	light.Range = 44
	light.Shadows = false -- peu coûteux sur téléphone
	light.Parent = bulb
end

local total = 0
local count = dig.arenas
for index = 1, count do
	local origin = BASE + Vector3.new(0, 0, -(index - 1) * SPACING)
	local model = Instance.new("Model")
	model.Name = dig.arenaPrefix .. index

	local function center(col, row)
		return origin + Vector3.new(col * pitchX, 0, -row * pitchZ)
	end

	local originPart = part(model, "Origin", Vector3.new(2, 0.4, 2), origin + Vector3.new(0, FLOOR_TOP, 0), Color3.fromRGB(255, 215, 90), Enum.Material.Neon)
	originPart.CanCollide = false
	originPart.Transparency = 1 -- repère seulement (le serveur lit sa position) : invisible en jeu

	local kindAt = {}
	for _, entry in plan.rooms do
		kindAt[cellId(entry.col, entry.row)] = entry.kind
	end

	for row = 0, ROWS - 1 do
		for col = 0, COLS - 1 do
			local c = center(col, row)
			local room = Instance.new("Model")
			room.Name = "Room_" .. cellId(col, row)
			room:SetAttribute("Col", col)
			room:SetAttribute("Row", row)
			part(room, "Floor", Vector3.new(SIZE.X, 1, SIZE.Z), c + Vector3.new(0, 0.5, 0), floorColor, Enum.Material.WoodPlanks)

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
					part(room, name, size, c + side.offset + delta + Vector3.new(0, h - 0.5, 0), wallColor)
				end
				if isPlanned(col, row, col + side.dc, row + side.dr) then
					local seg = (length - DOOR) / 2
					wall("Wall" .. side.name .. "A", seg, -(DOOR + seg) / 2)
					wall("Wall" .. side.name .. "B", seg, (DOOR + seg) / 2)
				else
					wall("Wall" .. side.name, length, 0) -- mur plein : bord de la grille ou passage non prévu (le boss n'a qu'une entrée)
				end
			end
			-- Plafond (le monde n'a aucune lumière ambiante : sans lampes l'intérieur est noir) et quatre lampes chaudes sans ombres.
			part(room, "Ceiling", Vector3.new(SIZE.X, 1, SIZE.Z), c + Vector3.new(0, FLOOR_TOP + SIZE.Y, 0), trimColor, Enum.Material.WoodPlanks)
			for i, spot in { { -22, -18 }, { 22, -18 }, { -22, 18 }, { 22, 18 } } do
				lamp(room, "Lamp" .. i, c + Vector3.new(spot[1], FLOOR_TOP + SIZE.Y - 0.7, spot[2]))
			end
			-- Emplacements possibles des morceaux du tableau : seulement dans les salles à fouiller (départ et « search »).
			local kind = kindAt[cellId(col, row)]
			if kind == "search" or kind == "start" then
				local spots = Instance.new("Folder")
				spots.Name = "PieceSpots"
				-- À 2,5 studs au moins des meubles posés par decorate_classic_arena (caisses, piédestal) : sinon le morceau est caché dedans.
				local places = if kind == "start"
					then { { -30, -24 }, { 30, -24 }, { -30, 24 }, { 28, 17 }, { 0, -26 } }
					else { { -30, -24 }, { 29, -19 }, { -29, 19 }, { 30, 24 }, { 5, -26 } }
				for i, spot in places do
					local marker = part(spots, "PieceSpot" .. i, Vector3.new(2, 2, 2), c + Vector3.new(spot[1], FLOOR_TOP + 1, spot[2]), gold, Enum.Material.Neon)
					marker.Transparency = 1
					marker.CanCollide = false
					marker.CanQuery = false
					marker.CanTouch = false
				end
				spots.Parent = room
			end
			room.PrimaryPart = room:FindFirstChild("Floor")
			room.Parent = model
		end
	end

	-- Passages entre salles voisines (est et nord de chaque cellule) : arches ouvertes, sauf le passage du boss (le grand tableau).
	for row = 0, ROWS - 1 do
		for col = 0, COLS - 1 do
			for _, step in { { 1, 0 }, { 0, 1 } } do
				local ocol, orow = col + step[1], row + step[2]
				if ocol < COLS and orow < ROWS and isPlanned(col, row, ocol, orow) then
					local mid = (center(col, row) + center(ocol, orow)) / 2
					local horizontal = step[1] == 1
					local corridor = Instance.new("Model")
					corridor.Name = "Corridor_" .. cellId(col, row) .. "_" .. cellId(ocol, orow)
					corridor:SetAttribute("A", cellId(col, row))
					corridor:SetAttribute("B", cellId(ocol, orow))
					local length = GAP + 2 * WALL
					local floorSize = if horizontal then Vector3.new(length, 1, DOOR) else Vector3.new(DOOR, 1, length)
					part(corridor, "Floor", floorSize, mid + Vector3.new(0, 0.5, 0), floorColor, Enum.Material.WoodPlanks)
					for _, sign in { -1, 1 } do
						local wallSize = if horizontal then Vector3.new(length, SIZE.Y, WALL) else Vector3.new(WALL, SIZE.Y, length)
						local shift = if horizontal then Vector3.new(0, 0, sign * (DOOR + WALL) / 2) else Vector3.new(sign * (DOOR + WALL) / 2, 0, 0)
						part(corridor, "Wall", wallSize, mid + shift + Vector3.new(0, SIZE.Y / 2 + FLOOR_TOP - 0.5, 0), wallColor)
					end
					local ceilingSize = if horizontal then Vector3.new(length, 1, DOOR + 2 * WALL) else Vector3.new(DOOR + 2 * WALL, 1, length)
					part(corridor, "Ceiling", ceilingSize, mid + Vector3.new(0, FLOOR_TOP + SIZE.Y, 0), trimColor, Enum.Material.WoodPlanks)

					local doorSize = if horizontal then Vector3.new(2, PAINTING_HEIGHT, DOOR) else Vector3.new(DOOR, PAINTING_HEIGHT, 2)
					local doorPosition = mid + Vector3.new(0, PAINTING_HEIGHT / 2 + FLOOR_TOP, 0)
					if isBossDoor(col, row, ocol, orow) then
						-- LE GRAND TABLEAU : toile sombre, cadre doré soudé ; il coulisse vers le bas dans le sol quand tous les ennemis sont vaincus.
						local door = part(corridor, "Door", doorSize, doorPosition, Color3.fromRGB(58, 44, 38), Enum.Material.Fabric)
						door:SetAttribute("Painting", true)
						door:SetAttribute("Closed", true)
						door:SetAttribute("SlideDown", PAINTING_HEIGHT + 2)
						door:SetAttribute("ClosedCFrame", door.CFrame)
						local frameThickness = 3
						local function bar(name, size, offset)
							local b = part(corridor, name, size, doorPosition + offset, gold, Enum.Material.Metal)
							b.Anchored = false
							b.CanCollide = false
							b.CanQuery = false
							b.CanTouch = false
							local weld = Instance.new("WeldConstraint")
							weld.Part0 = door
							weld.Part1 = b
							weld.Parent = b
						end
						-- Cadre : haut, bas, gauche, droite.
						if horizontal then
							bar("FrameTop", Vector3.new(4, frameThickness, DOOR), Vector3.new(0, PAINTING_HEIGHT / 2 - frameThickness / 2, 0))
							bar("FrameBottom", Vector3.new(4, frameThickness, DOOR), Vector3.new(0, -PAINTING_HEIGHT / 2 + frameThickness / 2, 0))
							bar("FrameLeft", Vector3.new(4, PAINTING_HEIGHT, frameThickness), Vector3.new(0, 0, DOOR / 2 - frameThickness / 2))
							bar("FrameRight", Vector3.new(4, PAINTING_HEIGHT, frameThickness), Vector3.new(0, 0, -DOOR / 2 + frameThickness / 2))
						else
							bar("FrameTop", Vector3.new(DOOR, frameThickness, 4), Vector3.new(0, PAINTING_HEIGHT / 2 - frameThickness / 2, 0))
							bar("FrameBottom", Vector3.new(DOOR, frameThickness, 4), Vector3.new(0, -PAINTING_HEIGHT / 2 + frameThickness / 2, 0))
							bar("FrameLeft", Vector3.new(frameThickness, PAINTING_HEIGHT, 4), Vector3.new(DOOR / 2 - frameThickness / 2, 0, 0))
							bar("FrameRight", Vector3.new(frameThickness, PAINTING_HEIGHT, 4), Vector3.new(-DOOR / 2 + frameThickness / 2, 0, 0))
						end
					else
						local door = part(corridor, "Door", doorSize, doorPosition, wallColor, Enum.Material.SmoothPlastic)
						door:SetAttribute("Archway", true)
						door:SetAttribute("Closed", false)
						door.CanCollide = false
						door.Transparency = 1
					end
					corridor.PrimaryPart = corridor:FindFirstChild("Floor")
					corridor.Parent = model
				end
			end
		end
	end

	model.PrimaryPart = originPart
	model.Parent = folder
end

local parts = 0
for _, child in folder:GetChildren() do
	if string.sub(child.Name, 1, #dig.arenaPrefix) == dig.arenaPrefix then
		for _, d in child:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				total += 1
			end
		end
	end
end
return count .. " arènes classiques créées, " .. total .. " Parts au total (" .. math.floor(total / count) .. " par arène)"
