--!strict

-- PLAQUES AU SOL : au lieu de boutons dans le HUD (trop d'icônes sur un petit écran), les menus (Boutique, Catalogue, Pass de Saison, Rebirth) s'ouvrent en MARCHANT sur une plaque.
-- Les plaques sont dans un lieu COMMUN de la plaza, le « Hub des menus », au sud-ouest du tapis, comme la Faille des Fouilles est au nord-ouest : tout le monde au même endroit.
-- Décor provisoire (estrade, mur du fond, enseigne) construit en local ; il sera REMPLACÉ par le vrai modèle 3D : si Workspace contient un modèle « MenuHub » avec des parts
-- nommées Plate_shop, Plate_catalogue, Plate_quests, Plate_season, Plate_rebirth, on les utilise telles quelles (rien n'est construit).
-- Tout est local (rien n'est répliqué) : une plaque ne fait qu'ouvrir une fenêtre d'affichage ; le serveur valide toujours chaque action.
-- Emplacement : le musée marqué `Services = true` (le 12e des musées ; 11 musées de joueurs) ; à défaut, une estrade provisoire sur la plaza.
-- Actif seulement si Settings.UI.menuMode == "plates" (sinon les anciens boutons du HUD reviennent).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local BaseUI = require(script.Parent.BaseUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)

local PlatesView = {}

local player = Players.LocalPlayer

-- Hub : centre sur le sol de la plaza (le dessus du sol est à y = 0), regarde vers l'est (le tapis). Les plaques sont alignées le long de Z.
-- Le hub est agrandi (x1,3, décision de l'utilisateur 2026-11-05) comme la Faille et le tapis ; il est reculé vers le sud pour ne pas toucher la Faille agrandie.
local HUB_CENTER = Vector3.new(-80, 0, 34) -- hors de l'anneau du tapis (rayon 48), à côté de la Faille (-80, 0, -34)
local PLATFORM_HEIGHT = 1
local PLATE_SIZE = Vector3.new(6.5, 0.4, 6.5)
-- `z` : position de repli sur le hub provisoire (une seule rangée). `slotX`/`slotZ` : position sur le sol du musée des Services (repère du sol : X = largeur, Z = profondeur, la porte est du côté -Z) ;
-- trois plaques le long de chaque mur latéral (allée centrale libre), chacune avec son guide contre le mur.
local PLATES = {
	{
		panel = "shop",
		textKey = "ui.shop",
		icon = "bag",
		z = -16.4,
		slotX = -13.5,
		slotZ = -10,
		color = Color3.fromRGB(232, 60, 148),
	},
	{
		panel = "catalogue",
		textKey = "ui.catalogue",
		icon = "book",
		z = -9.85,
		slotX = -13.5,
		slotZ = 1,
		color = Color3.fromRGB(66, 196, 92),
	},
	{
		panel = "daily",
		textKey = "ui.daily",
		icon = "gift",
		z = -3.3,
		slotX = -13.5,
		slotZ = 12,
		color = Color3.fromRGB(64, 172, 255),
	},
	{
		panel = "quests",
		textKey = "ui.quests",
		icon = "star",
		z = 3.3,
		slotX = 13.5,
		slotZ = -10,
		color = Color3.fromRGB(255, 154, 31),
	},
	{
		panel = "season",
		textKey = "ui.season",
		icon = "crown",
		z = 9.85,
		slotX = 13.5,
		slotZ = 1,
		color = Color3.fromRGB(130, 84, 232),
	},
	{
		panel = "rebirth",
		textKey = "ui.rebirth",
		icon = "rebirth",
		z = 16.4,
		slotX = 13.5,
		slotZ = 12,
		color = Color3.fromRGB(240, 76, 86),
	},
}
-- Guide du musée (image PNG, Config/Icons guide_<menu>) debout contre le mur latéral, à hauteur de sa plaque, tourné à 45° vers la porte et l'allée. Rapport 2:3 comme l'image (512 x 768).
local GUIDE_X = 19.9 -- distance du guide au centre du sol (contre le mur latéral, à 23,5)
local GUIDE_W = 5.6
local GUIDE_H = 8.4
local GUIDE_LABEL_HEIGHT = 9.4 -- hauteur du centre de l'icône et du nom au-dessus de la plaque : le bas de l'étiquette reste juste au-dessus de la casquette du guide
local TRIGGER_MARGIN = 0.3 -- tolérance autour de la plaque (studs)
local COOLDOWN = 1.2 -- secondes avant qu'une même plaque se redéclenche

-- Musée des Services : le musée marqué `Services = true` (le 12e) ; ses plaques sont posées sur son sol, alignées en son centre.
local function findServicesMuseum(): Model?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:IsA("Model") and museum:GetAttribute("Services") == true then
			return museum
		end
	end
	return nil
end

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

-- Décor provisoire du hub (formes simples) : estrade, mur du fond, linteau-enseigne. À remplacer par le modèle 3D.
local function buildPlaceholder(folder: Folder)
	local function block(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.Position = HUB_CENTER + offset
		part.Color = color
		part.Material = Enum.Material.Marble
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = folder
		return part
	end
	local wood = Color3.fromRGB(58, 43, 33)
	block(
		"Platform",
		Vector3.new(13, PLATFORM_HEIGHT, 43),
		Vector3.new(0, PLATFORM_HEIGHT / 2, 0),
		Color3.fromRGB(88, 72, 58)
	)
	block("BackWall", Vector3.new(1.3, 12, 43), Vector3.new(-7.2, 6 + PLATFORM_HEIGHT, 0), wood)
	local sign =
		block("Sign", Vector3.new(1.6, 4, 43), Vector3.new(-7.2, 14 + PLATFORM_HEIGHT, 0), Color3.fromRGB(196, 150, 60))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right -- côté est : vers le tapis
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(40, 29, 23)
	label.Text = text("ui.hub")
	label.Parent = gui
end

-- Guide : une fine plaque invisible portant l'image dans un SurfaceGui (face avant), posée au sol du musée des Services contre le mur du côté de sa plaque.
local function buildGuide(folder: Instance, def: typeof(PLATES[1]), floor: BasePart)
	local y = floor.Size.Y / 2 + GUIDE_H / 2
	local side = if def.slotX < 0 then -1 else 1
	local at = Vector3.new(side * GUIDE_X, y, def.slotZ)
	local guide = Instance.new("Part")
	guide.Name = "Guide_" .. def.panel
	guide.Anchored = true
	guide.CanCollide = false -- on peut traverser : ni obstacle ni blocage sur mobile
	guide.CanQuery = false
	guide.CanTouch = false
	guide.CastShadow = false
	guide.Transparency = 1
	guide.Size = Vector3.new(GUIDE_W, GUIDE_H, 0.2)
	-- Tourné à 45° entre l'allée et la porte (côté -Z) : visible de face-trois-quarts pour un joueur qui entre comme pour celui qui est devant la plaque (plein travers, il serait de profil depuis la porte).
	guide.CFrame = floor.CFrame * CFrame.lookAt(at, at + Vector3.new(-side, 0, -1))
	guide.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 90
	gui.LightInfluence = 0
	gui.Parent = guide
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = Icons.get("guide_" .. def.panel)
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = gui
end

function PlatesView.start()
	if Settings.UI.menuMode ~= "plates" then
		return
	end

	type Plate = { part: BasePart, def: typeof(PLATES[1]), inside: boolean, lastAt: number, base: Color3 }
	local plates: { Plate } = {}

	local custom = workspace:FindFirstChild("MenuHub")
	local servicesMuseum = findServicesMuseum()
	local servicesFloor = if servicesMuseum ~= nil then servicesMuseum:FindFirstChild("Floor") else nil
	local folder: Instance
	if custom == nil and servicesFloor ~= nil and servicesFloor:IsA("BasePart") then
		-- Les plaques sont posées sur le sol du musée des Services (le décor existe déjà : murs, enseigne « SERVICES »).
		local created = Instance.new("Folder")
		created.Name = "MenuHub"
		created.Parent = workspace
		folder = created
	elseif custom ~= nil then
		folder = custom -- modèle 3D fourni : on n'ajoute que les étiquettes
	else
		local created = Instance.new("Folder")
		created.Name = "MenuHub"
		created.Parent = workspace
		buildPlaceholder(created)
		folder = created
	end

	for _, def in PLATES do
		local part = folder:FindFirstChild("Plate_" .. def.panel, true)
		if part == nil and custom == nil then
			local created = Instance.new("Part")
			created.Name = "Plate_" .. def.panel
			created.Anchored = true
			created.CanCollide = false -- on marche dessus
			created.CanQuery = false
			created.CanTouch = false
			created.Material = Enum.Material.SmoothPlastic
			created.Color = def.color
			created.Size = PLATE_SIZE
			if servicesFloor ~= nil and servicesFloor:IsA("BasePart") then
				-- Alignées au centre du sol du musée des Services, orientées comme le musée.
				created.CFrame = servicesFloor.CFrame
					* CFrame.new(def.slotX, servicesFloor.Size.Y / 2 + PLATE_SIZE.Y / 2, def.slotZ)
			else
				created.Position = HUB_CENTER + Vector3.new(0, PLATFORM_HEIGHT + PLATE_SIZE.Y / 2, def.z)
			end
			created.Parent = folder
			part = created
		end
		if part ~= nil and part:IsA("BasePart") then
			local plate: BasePart = part
			-- Liseré clair autour de la plaque (se lit de loin).
			local border = Instance.new("SelectionBox")
			border.Adornee = plate
			border.Color3 = BaseUI.Colors.OUTLINE
			border.LineThickness = 0.06
			border.SurfaceTransparency = 1
			border.Parent = plate

			-- Icône au-dessus de la plaque, nom dessous, en studs : la taille suit la distance, les étiquettes ne se chevauchent jamais.
			local billboard = Instance.new("BillboardGui")
			billboard.Size = UDim2.fromScale(6, 4.4)
			local hasGuide = custom == nil and servicesFloor ~= nil and servicesFloor:IsA("BasePart")
			if hasGuide and servicesFloor ~= nil then
				-- L'icône et le nom flottent au-dessus du GUIDE (contre le mur), pas au-dessus de la plaque : décalage en repère du monde, tourné avec le sol du musée.
				local side = if def.slotX < 0 then -1 else 1
				billboard.StudsOffsetWorldSpace = servicesFloor.CFrame:VectorToWorldSpace(
					Vector3.new(side * GUIDE_X - def.slotX, GUIDE_LABEL_HEIGHT, 0)
				)
			else
				billboard.StudsOffset = Vector3.new(0, 3.6, 0)
			end
			billboard.AlwaysOnTop = false
			billboard.MaxDistance = 110
			billboard.Adornee = plate
			billboard.Parent = plate
			local image = Instance.new("ImageLabel")
			image.AnchorPoint = Vector2.new(0.5, 0)
			image.Position = UDim2.fromScale(0.5, 0)
			image.Size = UDim2.fromScale(0.7, 0.74) -- largeur FIXE : avec 0 (et le ratio seul) l'icône restait invisible
			image.BackgroundTransparency = 1
			image.Image = Icons.get(def.icon)
			image.Parent = billboard
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = 1
			aspect.DominantAxis = Enum.DominantAxis.Height
			aspect.Parent = image
			local label = Instance.new("TextLabel")
			label.AnchorPoint = Vector2.new(0.5, 1)
			label.Position = UDim2.fromScale(0.5, 1)
			label.Size = UDim2.fromScale(1, 0.26)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.GothamBold
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeColor3 = BaseUI.Colors.OUTLINE
			label.TextStrokeTransparency = 0
			label.Text = text(def.textKey)
			label.Parent = billboard

			if hasGuide and servicesFloor ~= nil then
				buildGuide(folder, def, servicesFloor :: BasePart)
			end

			table.insert(plates, { part = plate, def = def, inside = false, lastAt = -math.huge, base = plate.Color })
		end
	end

	RunService.Heartbeat:Connect(function()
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
