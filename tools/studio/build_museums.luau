-- À coller dans la barre de commande de Studio (mode édition) pour reconstruire Workspace.Museums.
-- 12 musées en cercle autour de la plaza (11 pour les joueurs, le dernier pour les Services) : sol, murs, 6 socles Slot_N, Spawn, panneau Sign.
-- Chaque musée regarde le centre (sa « porte » est le côté -Z local). Le serveur (MuseumService) assigne
-- le premier musée libre (attribut OwnerUserId = 0) à chaque joueur et écrit les attributs des socles.

if workspace:FindFirstChild("Museums") then
	return "Workspace.Museums existe déjà, rien modifié"
end

local RADIUS = 150 -- musées écartés (aéré) ; le tapis agrandi (x1,3) s'étend à z = +-52
local COUNT = 12

local museums = Instance.new("Folder")
museums.Name = "Museums"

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

for i = 1, COUNT do
	local angle = (i - 1) * (2 * math.pi / COUNT)
	local center = Vector3.new(RADIUS * math.cos(angle), 0, RADIUS * math.sin(angle))
	local frame = CFrame.lookAt(center, Vector3.zero)
	local function at(x, y, z)
		return frame * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = string.format("Museum_%02d", i)
	model:SetAttribute("OwnerUserId", 0)

	local floor = part(model, "Floor", Vector3.new(46, 1, 38), at(0, 0.5, 0), Color3.fromRGB(70, 66, 82), Enum.Material.Slate)
	part(model, "BackWall", Vector3.new(46, 14, 1), at(0, 8, 19.5), Color3.fromRGB(96, 80, 110), Enum.Material.Brick)
	part(model, "WallLeft", Vector3.new(1, 14, 38), at(-23.5, 8, 0), Color3.fromRGB(96, 80, 110), Enum.Material.Brick)
	part(model, "WallRight", Vector3.new(1, 14, 38), at(23.5, 8, 0), Color3.fromRGB(96, 80, 110), Enum.Material.Brick)

	local pedestals = Instance.new("Folder")
	pedestals.Name = "Pedestals"
	pedestals.Parent = model
	local slot = 0
	for _, z in { 4, 13 } do
		for _, x in { -12, 0, 12 } do
			slot += 1
			local ped = part(pedestals, "Slot_" .. slot, Vector3.new(5, 3, 5), at(x, 2.5, z), Color3.fromRGB(35, 33, 45), Enum.Material.Marble)
			ped:SetAttribute("Slot", slot)
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = at(0, 1.2, -12)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.CanCollide = false
	spawn.Transparency = 0.6
	spawn.Color = Color3.fromRGB(120, 200, 255)
	spawn.Duration = 0
	spawn.Parent = model

	-- Panneau au-dessus de la porte : le serveur y écrit le nom du propriétaire.
	local sign = part(model, "Sign", Vector3.new(14, 4, 0.5), at(0, 10, -18.5), Color3.fromRGB(20, 20, 28))
	sign.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Name = "Owner"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 215, 90)
	label.Text = ""
	label.Parent = gui

	model.PrimaryPart = floor
	model.Parent = museums
end

-- Le SpawnLocation du gabarit ne sert plus : chaque joueur apparaît dans son musée.
local old = workspace:FindFirstChild("SpawnLocation")
if old and old:IsA("SpawnLocation") then
	old.Enabled = false
end

-- Le DERNIER musée devient le lieu des « Services du musée » (plaques Boutique, Catalogue, Pass de Saison, Rebirth ; voir PlatesView) : ni vitrine, ni coffre, ni point d'apparition,
-- jamais attribué à un joueur (11 joueurs max). Le sol, les murs et l'enseigne restent.
local services = museums:FindFirstChild(string.format("Museum_%02d", COUNT))
if services ~= nil then
	for _, name in { "Pedestals", "VaultRoom", "Spawn" } do
		local child = services:FindFirstChild(name)
		if child ~= nil then
			child:Destroy()
		end
	end
	services:SetAttribute("Services", true)
	services:SetAttribute("OwnerUserId", -1)
	local label = services:FindFirstChild("Sign") and services.Sign:FindFirstChild("Owner", true)
	if label ~= nil and label:IsA("TextLabel") then
		label.Text = "SERVICES"
	end
end

museums.Parent = workspace
return "12 musées créés (11 joueurs + 1 services), " .. #museums:GetDescendants() .. " instances"
