--!strict

-- PLAQUES AU SOL : au lieu de boutons dans le HUD (trop d'icônes sur un petit écran), les menus (Boutique, Catalogue, Pass de Saison, Rebirth) s'ouvrent en MARCHANT sur une plaque
-- posée dans MON musée, près de l'entrée. Tout est local (rien n'est répliqué) : une plaque ne fait qu'ouvrir une fenêtre d'affichage ; le serveur valide toujours chaque action.
-- Actif seulement si Settings.UI.menuMode == "plates" (sinon les anciens boutons du HUD reviennent). Les plaques suivent le musée du joueur et disparaissent en expédition.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local BaseUI = require(script.Parent.BaseUI)

local PlatesView = {}

local player = Players.LocalPlayer

-- Plaques (repère local du sol du musée : x vers la droite, z vers le fond ; l'entrée et l'enseigne sont vers z = -19). Rien ne chevauche les vitrines (z >= -13).
local PLATE_SIZE = Vector3.new(5, 0.3, 5)
local PLATE_Z = -16.2
local PLATES = {
	{ panel = "shop", textKey = "ui.shop", x = -9.6, color = Color3.fromRGB(196, 150, 60) },
	{ panel = "catalogue", textKey = "ui.catalogue", x = -3.2, color = Color3.fromRGB(150, 110, 70) },
	{ panel = "season", textKey = "ui.season", x = 3.2, color = Color3.fromRGB(150, 110, 70) },
	{ panel = "rebirth", textKey = "ui.rebirth", x = 9.6, color = Color3.fromRGB(70, 130, 90) },
}
local TRIGGER_MARGIN = 0.3 -- tolérance autour de la plaque (studs)
local COOLDOWN = 1.2 -- secondes avant qu'une même plaque se redéclenche

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

local function findMyMuseum(): Model?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId and museum:IsA("Model") then
			return museum
		end
	end
	return nil
end

function PlatesView.start()
	if Settings.UI.menuMode ~= "plates" then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "MenuPlates"
	folder.Parent = workspace

	type Plate = { part: Part, def: typeof(PLATES[1]), inside: boolean, lastAt: number, base: Color3 }
	local plates: { Plate } = {}
	local builtFor: Model? = nil

	local function clear()
		folder:ClearAllChildren()
		table.clear(plates)
		builtFor = nil
	end

	local function build(museum: Model)
		clear()
		local floor = museum:FindFirstChild("Floor")
		if floor == nil or not floor:IsA("BasePart") then
			return
		end
		builtFor = museum
		for _, def in PLATES do
			local part = Instance.new("Part")
			part.Name = "Plate_" .. def.panel
			part.Anchored = true
			part.CanCollide = false -- on marche dessus
			part.CanQuery = false
			part.CanTouch = false
			part.Material = Enum.Material.SmoothPlastic
			part.Color = def.color
			part.Size = PLATE_SIZE
			part.CFrame = floor.CFrame * CFrame.new(def.x, floor.Size.Y / 2 + PLATE_SIZE.Y / 2, PLATE_Z)
			part.Parent = folder

			-- Liseré clair autour de la plaque (se lit de loin).
			local border = Instance.new("SelectionBox")
			border.Adornee = part
			border.Color3 = Color3.fromRGB(243, 234, 214)
			border.LineThickness = 0.06
			border.SurfaceTransparency = 1
			border.Parent = part

			-- Nom au-dessus, toujours lisible et orienté vers la caméra.
			local billboard = Instance.new("BillboardGui")
			billboard.Size = UDim2.fromScale(5.4, 1.5) -- en studs : la taille suit la distance, les étiquettes ne se chevauchent jamais
			billboard.StudsOffset = Vector3.new(0, 2.2, 0)
			billboard.AlwaysOnTop = false
			billboard.MaxDistance = 80
			billboard.Adornee = part
			billboard.Parent = part
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundColor3 = Color3.fromRGB(40, 29, 23)
			label.BackgroundTransparency = 0.1
			label.Font = Enum.Font.GothamBlack
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(243, 234, 214)
			label.Text = text(def.textKey)
			label.Parent = billboard
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 26
			limit.MinTextSize = 8
			limit.Parent = label
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 10)
			corner.Parent = label
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(196, 150, 60)
			stroke.Thickness = 2
			stroke.Parent = label

			table.insert(plates, { part = part, def = def, inside = false, lastAt = -math.huge, base = def.color })
		end
	end

	RunService.Heartbeat:Connect(function()
		local museum = findMyMuseum()
		if museum ~= builtFor then
			if museum == nil then
				clear()
			else
				build(museum)
			end
		end
		if #plates == 0 then
			return
		end
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root == nil or not root:IsA("BasePart") then
			return
		end
		local now = os.clock()
		for _, plate in plates do
			local local_ = plate.part.CFrame:PointToObjectSpace(root.Position)
			local half = PLATE_SIZE.X / 2 + TRIGGER_MARGIN
			local inside = math.abs(local_.X) <= half and math.abs(local_.Z) <= half and math.abs(local_.Y) <= 6
			if inside ~= plate.inside then
				plate.inside = inside
				-- La plaque s'éclaire quand on est dessus.
				plate.part.Color = if inside then plate.base:Lerp(Color3.new(1, 1, 1), 0.45) else plate.base
				if inside and now - plate.lastAt >= COOLDOWN then
					plate.lastAt = now
					BaseUI.openPanel(plate.def.panel)
				end
			end
		end
	end)
end

return PlatesView
