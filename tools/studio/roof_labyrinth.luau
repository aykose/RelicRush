-- À coller dans la barre de commande de Studio (mode ÉDITION, après build_labyrinth.luau et decorate_labyrinth.luau) : couvre chaque salle et chaque couloir des labyrinthes des Fouilles d'un TOIT
-- (dalle de grès, poutres de bois, lampe suspendue avec une lumière chaude par salle : l'intérieur reste lisible sous le toit). Idempotent (pièces marquées « RoofPiece »).
-- Aucune pièce ne collisionne : le toit n'est qu'un décor (les murs font 16 de haut, le dessus est à 16,5). Ctrl+S après exécution : le décor vit dans la place.

local RS = game:GetService("ReplicatedStorage")
local Labyrinth = require(RS.Shared.Config.Labyrinth)
local SIZE = Labyrinth.Layout.roomSize
local GAP, DOOR = Labyrinth.Layout.gap, Labyrinth.Layout.doorWidth
local WALLT = 2
local root = workspace.Labyrinths
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("RoofPiece") == true then
		d:Destroy()
	end
end
local CEIL = Color3.fromRGB(112, 88, 60)
local BEAM = Color3.fromRGB(78, 54, 34)
local count = 0
local function piece(parent, name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = material or Enum.Material.Sandstone
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p:SetAttribute("RoofPiece", true)
	p.Parent = parent
	count += 1
	return p
end
local rooms, corridors = 0, 0
for _, lab in root:GetChildren() do
	if not (lab:IsA("Model") and string.sub(lab.Name, 1, 10) == "Labyrinth_") then
		continue
	end
	for _, child in lab:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		if string.sub(child.Name, 1, 5) == "Room_" then
			rooms += 1
			local topY = 16.5 -- dessus des murs (hauteur 16 centrée à 8,5)
			local c = child.Floor.Position
			piece(
				child,
				"Ceiling",
				Vector3.new(SIZE.X + WALLT * 2, 1.6, SIZE.Z + WALLT * 2),
				Vector3.new(c.X, topY + 0.8, c.Z),
				CEIL
			)
			for _, dz in { -16, 0, 16 } do
				piece(
					child,
					"Beam",
					Vector3.new(SIZE.X, 1.4, 2.6),
					Vector3.new(c.X, topY - 0.7, c.Z + dz),
					BEAM,
					Enum.Material.Wood
				)
			end
			for _, dx in { -16, 0, 16 } do
				piece(
					child,
					"BeamCross",
					Vector3.new(2.6, 1.2, SIZE.Z),
					Vector3.new(c.X + dx, topY - 1.25, c.Z),
					BEAM,
					Enum.Material.Wood
				)
			end
			local lamp = piece(
				child,
				"Lamp",
				Vector3.new(1.6, 1.6, 1.6),
				Vector3.new(c.X, 13.2, c.Z),
				Color3.fromRGB(255, 190, 110),
				Enum.Material.Neon
			)
			local light = Instance.new("PointLight")
			light.Range = 48
			light.Brightness = 1.4
			light.Color = Color3.fromRGB(255, 190, 120)
			light.Shadows = false
			light.Parent = lamp
			piece(
				child,
				"LampChain",
				Vector3.new(0.25, 3.6, 0.25),
				Vector3.new(c.X, 15.2, c.Z),
				Color3.fromRGB(150, 110, 40),
				Enum.Material.Metal
			)
		elseif string.sub(child.Name, 1, 9) == "Corridor_" then
			corridors += 1
			local floor = child.Floor
			local door = child:FindFirstChild("Door")
			local horizontal = door ~= nil and door.Size.X < door.Size.Z
			local length = GAP + 2 * WALLT
			local width = DOOR + 2 * WALLT
			local size = if horizontal then Vector3.new(length, 1.6, width) else Vector3.new(width, 1.6, length)
			piece(child, "Ceiling", size, Vector3.new(floor.Position.X, 16.5 + 0.8, floor.Position.Z), CEIL)
		end
	end
	task.wait()
end
return rooms .. " salles, " .. corridors .. " couloirs couverts, " .. count .. " pièces de toit"
