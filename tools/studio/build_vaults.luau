-- À coller dans la barre de commande de Studio (mode édition) : ajoute une salle de coffres derrière chaque musée de
-- Workspace.Museums. Idempotent : un musée qui a déjà Slot_101 est ignoré.
-- Chaque salle : sol, trois murs, 5 socles Slot_101..Slot_105 (dans le dossier Pedestals, avec les vitrines), ouverture de 10
-- studs dans le mur du fond du musée. Le serveur (MuseumService) écrit les attributs ; les numéros viennent de
-- Settings.Vault.vaultBase (100) et maxVaults (5).

local museums = workspace:FindFirstChild("Museums")
if not museums then
	return "Workspace.Museums introuvable"
end

local VAULT_BASE = 100
local VAULT_COUNT = 5
local DOOR_WIDTH = 10

local function part(parent, name, size, cframe, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local built = 0
for _, model in museums:GetChildren() do
	local floor = model:FindFirstChild("Floor")
	local pedestals = model:FindFirstChild("Pedestals")
	local backWall = model:FindFirstChild("BackWall")
	if not (model:IsA("Model") and floor and pedestals and backWall) then
		continue
	end
	if pedestals:FindFirstChild("Slot_" .. (VAULT_BASE + 1)) then
		continue
	end

	-- Repère du musée : le sol est centré à l'origine locale, +Z = vers l'extérieur du cercle (derrière le musée).
	local frame = floor.CFrame * CFrame.new(0, -0.5, 0)
	local function at(x, y, z)
		return frame * CFrame.new(x, y, z)
	end
	local wallColor = Color3.fromRGB(96, 80, 110)
	local room = Instance.new("Folder")
	room.Name = "VaultRoom"
	room.Parent = model

	-- Ouverture dans le mur du fond : on remplace le mur plein par deux pans.
	local halfWidth = floor.Size.X / 2
	local pan = (halfWidth - DOOR_WIDTH / 2)
	backWall.Size = Vector3.new(pan, 14, 1)
	backWall.CFrame = at(-(DOOR_WIDTH / 2 + pan / 2), 8, 19.5)
	local right = backWall:Clone()
	right.Name = "BackWallRight"
	right.CFrame = at(DOOR_WIDTH / 2 + pan / 2, 8, 19.5)
	right.Parent = model

	-- Salle : z de 20 à 34, largeur 26.
	part(room, "VaultFloor", Vector3.new(26, 1, 14), at(0, 0.5, 27), Color3.fromRGB(50, 46, 62), Enum.Material.Slate)
	part(room, "VaultWall", Vector3.new(26, 14, 1), at(0, 8, 34.5), wallColor, Enum.Material.Brick)
	part(room, "VaultWallLeft", Vector3.new(1, 14, 14), at(-13.5, 8, 27), wallColor, Enum.Material.Brick)
	part(room, "VaultWallRight", Vector3.new(1, 14, 14), at(13.5, 8, 27), wallColor, Enum.Material.Brick)

	for index = 1, VAULT_COUNT do
		local x = (index - 3) * 5
		local ped = part(
			pedestals,
			"Slot_" .. (VAULT_BASE + index),
			Vector3.new(4, 3, 4),
			at(x, 2.5, 30),
			Color3.fromRGB(60, 52, 30),
			Enum.Material.Metal
		)
		ped:SetAttribute("Slot", VAULT_BASE + index)
	end
	built += 1
end

return built .. " salles de coffres créées"
