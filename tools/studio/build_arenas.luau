-- À coller dans la barre de commande de Studio (mode édition) : construit Workspace.Arenas avec 3 arènes provisoires pour les Fouilles (une par groupe
-- simultané). Décor volontairement simple et sombre (formes), à remplacer par les vrais modèles de la pyramide. Chaque arène : un sol (Floor), quatre
-- murs, quelques piliers, un point d'entrée (Entry) au sud et deux torches (PointLight). Les ennemis apparaissent dans la moitié nord. Idempotent.

if workspace:FindFirstChild("Arenas") then
	return "Workspace.Arenas existe déjà, rien modifié"
end

local COUNT = 3
local SIZE = Vector3.new(70, 1, 70)
local WALL_HEIGHT = 16
local ORIGIN = Vector3.new(450, 0, -180) -- loin du cercle des musées (rayon ~140) et de la plaza
local SPACING = 160 -- distance entre deux arènes (aucune ne voit l'autre)

local folder = Instance.new("Folder")
folder.Name = "Arenas"

local function part(parent, name, size, cframe, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.Sandstone
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

for index = 1, COUNT do
	local center = ORIGIN + Vector3.new(0, 0, (index - 1) * SPACING)
	local model = Instance.new("Model")
	model.Name = "Arena_" .. index

	-- Repère : +Z = sud (entrée), -Z = nord (fond de l'arène, là où apparaissent les ennemis).
	local function at(x, y, z)
		return CFrame.new(center + Vector3.new(x, y, z))
	end
	local sand = Color3.fromRGB(120, 100, 70)
	local dark = Color3.fromRGB(70, 58, 42)

	part(model, "Floor", SIZE, at(0, 0.5, 0), Color3.fromRGB(95, 78, 55))
	local h = WALL_HEIGHT / 2 + 1
	part(model, "WallNorth", Vector3.new(SIZE.X, WALL_HEIGHT, 2), at(0, h, -SIZE.Z / 2), dark)
	part(model, "WallSouth", Vector3.new(SIZE.X, WALL_HEIGHT, 2), at(0, h, SIZE.Z / 2), dark)
	part(model, "WallWest", Vector3.new(2, WALL_HEIGHT, SIZE.Z), at(-SIZE.X / 2, h, 0), dark)
	part(model, "WallEast", Vector3.new(2, WALL_HEIGHT, SIZE.Z), at(SIZE.X / 2, h, 0), dark)

	for _, offset in { Vector3.new(-18, 0, -10), Vector3.new(18, 0, -10), Vector3.new(-18, 0, 12), Vector3.new(18, 0, 12), Vector3.new(0, 0, 0) } do
		part(model, "Pillar", Vector3.new(5, WALL_HEIGHT - 2, 5), at(offset.X, (WALL_HEIGHT - 2) / 2 + 1, offset.Z), sand)
	end

	local entry = part(model, "Entry", Vector3.new(10, 0.4, 6), at(0, 1.2, SIZE.Z / 2 - 6), Color3.fromRGB(255, 215, 90), Enum.Material.Neon)
	entry.CanCollide = false
	entry.Transparency = 0.6

	for _, x in { -25, 25 } do
		local torch = part(model, "Torch", Vector3.new(1, 1, 1), at(x, 8, -SIZE.Z / 2 + 3), Color3.fromRGB(255, 150, 60), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range = 40
		light.Brightness = 1.5
		light.Color = Color3.fromRGB(255, 170, 90)
		light.Parent = torch
	end

	model.PrimaryPart = model:FindFirstChild("Floor")
	model.Parent = folder
end

folder.Parent = workspace
return COUNT .. " arènes créées, " .. #folder:GetDescendants() .. " instances"
