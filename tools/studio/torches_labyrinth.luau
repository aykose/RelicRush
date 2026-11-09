-- À coller dans la barre de commande de Studio (mode ÉDITION, après decorate_labyrinth.luau et roof_labyrinth.luau) : éclaire les labyrinthes des Fouilles avec des TORCHES MURALES (demande de
-- l'utilisateur : « on s'éclaire avec des torches sur les murs »). Huit torches par salle (deux par mur, de part et d'autre de la porte) : support 3D (Config/ExpeditionDecor.torch_holder), flamme
-- (Neon) et feu ; quatre d'entre elles portent une vraie lumière (PointLight) pour limiter le coût sur téléphone. La torche d'origine (mur nord, centre) est conservée.
-- Retire aussi les anciennes lampes centrales du toit. Idempotent (pièces marquées « TorchPiece »). Ctrl+S après exécution : le décor vit dans la place.

local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local Decor = require(RS.Shared.Config.ExpeditionDecor)
local Labyrinth = require(RS.Shared.Config.Labyrinth)

local INNER = Labyrinth.Layout.roomSize.X / 2 - 1
local root = workspace.Labyrinths

for _, d in root:GetDescendants() do
	if
		d:GetAttribute("TorchPiece") == true
		or (d:IsA("BasePart") and (d.Name == "Lamp" or d.Name == "LampChain") and d:GetAttribute("RoofPiece") == true)
	then
		d:Destroy()
	end
end

local holderTemplate = AssetService:CreateMeshPartAsync(Content.fromUri(Decor.Pieces.torch_holder.mesh))
local holderSize = Decor.Pieces.torch_holder.size

local WALLS = {
	N = { out = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0) },
	S = { out = Vector3.new(0, 0, 1), along = Vector3.new(1, 0, 0) },
	E = { out = Vector3.new(1, 0, 0), along = Vector3.new(0, 0, 1) },
	W = { out = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, 1) },
}
-- (mur, décalage le long du mur, torche éclairante ?) : une lumière par mur, en quinconce
local TORCHES = {
	{ "N", -8, true },
	{ "N", 8, false },
	{ "S", -8, false },
	{ "S", 8, true },
	{ "E", -8, false },
	{ "E", 8, true },
	{ "W", -8, true },
	{ "W", 8, false },
}
local HEIGHT = 6.2 -- bas du support au-dessus du sol

local count, lights = 0, 0
for _, lab in root:GetChildren() do
	if not (lab:IsA("Model") and string.sub(lab.Name, 1, 10) == "Labyrinth_") then
		continue
	end
	for _, room in lab:GetChildren() do
		if not (room:IsA("Model") and string.sub(room.Name, 1, 5) == "Room_") then
			continue
		end
		local floor = room.Floor :: BasePart
		local center = floor.Position
		local floorY = floor.Position.Y + floor.Size.Y / 2
		for _, torch in TORCHES do
			local wall = WALLS[torch[1]]
			local along = wall.along * torch[2]
			local holderPosition = center + wall.out * (INNER - holderSize.Z / 2) + along
			holderPosition = Vector3.new(holderPosition.X, floorY + HEIGHT + holderSize.Y / 2, holderPosition.Z)
			local holder = holderTemplate:Clone()
			holder.Name = "TorchHolder"
			holder.Size = holderSize
			holder.TextureID = Decor.texture
			holder.Anchored = true
			holder.CanCollide = false
			holder.CanQuery = false
			holder.CanTouch = false
			holder.CastShadow = false
			holder.CFrame = CFrame.lookAt(holderPosition, holderPosition - wall.out)
			holder:SetAttribute("TorchPiece", true)
			holder.Parent = room
			-- Flamme : petit cube Neon au-dessus de la vasque, avec feu et (une torche sur deux paires) une vraie lumière
			local flame = Instance.new("Part")
			flame.Name = "TorchFlame"
			flame.Size = Vector3.new(0.9, 0.9, 0.9)
			flame.Position = center
				+ wall.out * (INNER - 1.9)
				+ along
				+ Vector3.new(0, floorY + HEIGHT + 1.7 - center.Y, 0)
			flame.Color = Color3.fromRGB(255, 150, 60)
			flame.Material = Enum.Material.Neon
			flame.Anchored = true
			flame.CanCollide = false
			flame.CanQuery = false
			flame.CanTouch = false
			flame.CastShadow = false
			flame:SetAttribute("TorchPiece", true)
			flame.Parent = room
			local fire = Instance.new("Fire")
			fire.Size = 3
			fire.Heat = 5
			fire.Color = Color3.fromRGB(255, 150, 50)
			fire.SecondaryColor = Color3.fromRGB(220, 60, 30)
			fire.Parent = flame
			if torch[3] then
				local light = Instance.new("PointLight")
				light.Range = 30
				light.Brightness = 2.4
				light.Color = Color3.fromRGB(255, 160, 80)
				light.Shadows = false
				light.Parent = flame
				lights += 1
			end
			count += 1
		end
	end
	task.wait()
end
return count .. " torches murales posées (" .. lights .. " avec lumière)"
