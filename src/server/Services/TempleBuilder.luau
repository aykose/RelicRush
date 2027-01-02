--!strict

-- Construit les murs du Temple du Serpent (Config/Temple) : un modèle « Temple_<n> » dans Workspace.Labyrinths, de la même forme que les arènes posées dans
-- la place (Origin, Room_<case>, Corridor_<a>_<b>/Door). Construit une seule fois par serveur, à la première Fouille aztèque, puis gardé.
-- Les pièces sont simples et en couleur de pierre : client/TempleView pose le décor sculpté par-dessus. Le joueur voit donc toujours un temple entier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local Temple = require(ReplicatedStorage.Shared.Config.Temple)

local PLACES = { Vector3.new(-1500, 1, -700), Vector3.new(-1500, 1, 0), Vector3.new(-1500, 1, 700) } -- loin du musée et des autres arènes
local STONE = Color3.fromRGB(140, 148, 130)
local GRASS = Color3.fromRGB(72, 104, 54)

local TempleBuilder = {}

local function solid(class: string, name: string, cframe: CFrame, size: Vector3, parent: Instance): BasePart
	local part = Instance.new(class) :: BasePart
	part.Name = name
	part.Anchored = true
	part.Color = STONE
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

function TempleBuilder.build(index: number): Model?
	local place = PLACES[index]
	local root = workspace:FindFirstChild("Labyrinths")
	if place == nil or root == nil then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Temple_" .. index
	local origin = solid("Part", "Origin", CFrame.new(place), Vector3.one, model)
	origin.Transparency = 1
	origin.CanCollide = false
	local walls = Instance.new("Folder")
	walls.Name = "Solid"
	walls.Parent = model
	for _, entry in Temple.Solids do
		local cframe = CFrame.new(place + entry.p)
		if entry.kind == "ramp" then
			solid("WedgePart", "Ramp", cframe * CFrame.Angles(0, math.pi, 0), entry.s, walls)
		else
			local part = solid("Part", "Wall", cframe, entry.s, walls)
			if entry.kind == "wall" then
				part.Name = "Invisible"
				part.Transparency = 1
				part.CanQuery = false
			elseif entry.kind == "ground" then
				part.Name = "Ground"
				part.Color = GRASS
				part.Material = Enum.Material.Grass
			end
		end
	end
	for _, room in Labyrinth.TemplePlan.rooms do
		local roomModel = Instance.new("Model")
		roomModel.Name = `Room_c{room.col}r{room.row}`
		roomModel.Parent = model
		for _, offset in room.pillars or {} do
			local size = Vector3.new(4, 15, 4)
			local center = place + (room.center :: Vector3) + Vector3.new(offset[1], size.Y / 2, offset[2])
			solid("Part", "Pillar", CFrame.new(center), size, roomModel)
		end
	end
	for name, entry in Temple.Doors do
		local corridor = Instance.new("Model")
		corridor.Name = name
		corridor.Parent = model
		local door = solid("Part", "Door", CFrame.new(place + entry.p), entry.s, corridor)
		if entry.arch then
			door:SetAttribute("Archway", true)
			door.Transparency = 1
		else
			-- Dalle de pierre qui descend dans le sol (même mécanique que le grand tableau de la Classique).
			door:SetAttribute("Painting", true)
			door:SetAttribute("ClosedCFrame", door.CFrame)
			door:SetAttribute("SlideDown", entry.s.Y + 0.6)
		end
	end
	model.Parent = root
	return model
end

return TempleBuilder
