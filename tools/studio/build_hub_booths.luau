-- Construit le hub des menus dans le musée des Services : 6 GUICHETS séparés par des cloisons (3 le long de chaque mur latéral). Chaque guichet = un tapis de la couleur du menu, un comptoir,
-- un panneau au mur (Sign_<menu>, l'écran y dessine l'icône et le nom), une lampe, une DALLE (Plate_<menu>, ce que PlatesView utilise pour ouvrir le menu) et un GUIDE en 3D (rig R15 de
-- Roblox, uniforme et casquette de la couleur du menu) debout derrière le comptoir. Le tout est dans le modèle Workspace.MenuHub (PlatesView le détecte et n'ajoute que les écrans).
-- À exécuter en mode EDIT (outil execute_luau). Rejouable : le modèle existant est remplacé. Penser à enregistrer la place (Ctrl+S) : le décor vit dans la place, pas dans git.

local Players = game:GetService("Players")

local museum
for _, m in workspace.Museums:GetChildren() do
	if m:GetAttribute("Services") == true then
		museum = m
	end
end
assert(museum, "musée des Services introuvable")
local floor = museum.Floor
local floorTop = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)

local old = workspace:FindFirstChild("MenuHub")
if old then
	old:Destroy()
end
for _, name in { "TestRig" } do
	local extra = workspace:FindFirstChild(name)
	if extra then
		extra:Destroy()
	end
end
local hub = Instance.new("Model")
hub.Name = "MenuHub"

-- Menus : ordre = de la porte vers le fond, d'abord le mur gauche (side -1) puis le droit (side +1). Couleurs = celles des plaques (PlatesView.PLATES).
local BOOTHS = {
	{ menu = "shop", side = -1, z = -11.5, color = Color3.fromRGB(232, 60, 148), skin = Color3.fromRGB(255, 214, 176) },
	{ menu = "catalogue", side = -1, z = 0, color = Color3.fromRGB(66, 196, 92), skin = Color3.fromRGB(224, 172, 128) },
	{ menu = "daily", side = -1, z = 11.5, color = Color3.fromRGB(64, 172, 255), skin = Color3.fromRGB(255, 224, 190) },
	{ menu = "quests", side = 1, z = -11.5, color = Color3.fromRGB(255, 154, 31), skin = Color3.fromRGB(196, 138, 98) },
	{ menu = "season", side = 1, z = 0, color = Color3.fromRGB(130, 84, 232), skin = Color3.fromRGB(255, 208, 170) },
	{ menu = "rebirth", side = 1, z = 11.5, color = Color3.fromRGB(240, 76, 86), skin = Color3.fromRGB(236, 184, 140) },
}
local WALL_X = 23 -- face intérieure des murs latéraux (le sol fait 46 de large)
local DEPTH = 13 -- profondeur d'un guichet, du mur vers l'allée
local NAVY = Color3.fromRGB(40, 52, 96)
local WOOD = Color3.fromRGB(88, 60, 44)
local MARBLE = Color3.fromRGB(236, 226, 204)
local GOLD = Color3.fromRGB(217, 162, 74)
local RISER_HEIGHT = 0.9

-- Repère d'un guichet : X vers l'allée (0 = le mur), Z le long du mur, Y vers le haut depuis le sol. Côté droit : tourné de 180°.
local function baseFor(side: number, z: number): CFrame
	local cf = floorTop * CFrame.new(side * WALL_X, 0, z)
	if side > 0 then
		cf = cf * CFrame.Angles(0, math.pi, 0)
	end
	return cf
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeGuide(spec, base: CFrame, parent: Instance)
	local d = Instance.new("HumanoidDescription")
	d.HeightScale = 1.45
	d.WidthScale = 1.12
	d.HeadScale = 1.15
	d.Face = 144075659 -- sourire
	local rig = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	rig.Name = "Guide_" .. spec.menu
	for _, child in rig:GetChildren() do
		if child:IsA("LocalScript") or child:IsA("BodyColors") then
			child:Destroy()
		end
	end
	local jacket = { "UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
	local skinned = { "Head", "LeftHand", "RightHand" }
	local trousers = { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
	local shoes = { "LeftFoot", "RightFoot" }
	local function paint(names, color)
		for _, n in names do
			local p = rig:FindFirstChild(n)
			if p then
				(p :: MeshPart).Color = color
			end
		end
	end
	paint(jacket, spec.color)
	paint(skinned, spec.skin)
	paint(trousers, NAVY)
	paint(shoes, Color3.fromRGB(70, 44, 40))
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	-- Pose : derrière le comptoir (x = 0,95 du mur), regard vers l'allée (+X du guichet), pieds au sol.
	rig:PivotTo(base * CFrame.new(0.95, 4, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	local bbCf, bbSize = rig:GetBoundingBox()
	local floorY = base.Position.Y
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, floorY - (bbCf.Position.Y - bbSize.Y / 2), 0))
	-- Le guide se tient sur une petite estrade (RISER_HEIGHT) : on voit plus que sa tête au-dessus du comptoir.
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, RISER_HEIGHT, 0))
	-- Casquette de guide : dôme cylindrique, visière, écusson doré.
	local head = rig.Head
	local hs = head.Size
	local crown = Instance.new("Part")
	crown.Name = "CapCrown"
	crown.Shape = Enum.PartType.Cylinder
	crown.Size = Vector3.new(hs.Y * 0.5, hs.X * 1.18, hs.X * 1.18)
	crown.CFrame = head.CFrame * CFrame.new(0, hs.Y * 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
	crown.Color = spec.color
	crown.Material = Enum.Material.SmoothPlastic
	local brim = Instance.new("Part")
	brim.Name = "CapBrim"
	brim.Size = Vector3.new(hs.X * 1.0, hs.Y * 0.1, hs.Z * 0.65)
	brim.CFrame = head.CFrame * CFrame.new(0, hs.Y * 0.2, -(hs.Z / 2 + hs.Z * 0.22))
	brim.Color = spec.color:Lerp(Color3.new(0, 0, 0), 0.35)
	brim.Material = Enum.Material.SmoothPlastic
	local badge = Instance.new("Part")
	badge.Name = "CapBadge"
	badge.Shape = Enum.PartType.Cylinder
	badge.Size = Vector3.new(hs.Y * 0.06, hs.Y * 0.26, hs.Y * 0.26)
	badge.CFrame = head.CFrame * CFrame.new(0, hs.Y * 0.42, -(hs.X * 0.59)) * CFrame.Angles(0, math.pi / 2, 0)
	badge.Color = GOLD
	badge.Material = Enum.Material.Metal
	for _, p in { crown, brim, badge } do
		p.Anchored = true
		p.CanCollide = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = rig
	end
	for _, p in rig:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false -- décor : jamais d'obstacle ni de blocage
			p.CanTouch = false
			p.CanQuery = false
		end
	end
	rig.Parent = parent
end

local function buildDividers(side: number)
	local model = Instance.new("Model")
	model.Name = "Dividers_" .. (side < 0 and "left" or "right")
	local base = baseFor(side, 0)
	for _, z in { -17.25, -5.75, 5.75, 17.25 } do
		part(model, "Divider", Vector3.new(DEPTH, 7, 0.6), base * CFrame.new(DEPTH / 2, 3.5, z), MARBLE, Enum.Material.Marble)
		part(model, "DividerCap", Vector3.new(DEPTH + 0.3, 0.35, 0.9), base * CFrame.new(DEPTH / 2, 7.1, z), GOLD, Enum.Material.Metal)
		part(model, "DividerPost", Vector3.new(0.9, 7.35, 0.9), base * CFrame.new(DEPTH, 3.675, z), GOLD, Enum.Material.Metal)
	end
	model.Parent = hub
end

local function buildBooth(spec)
	local model = Instance.new("Model")
	model.Name = "Booth_" .. spec.menu
	local base = baseFor(spec.side, spec.z)
	-- Tapis de la couleur du menu (sépare visuellement les guichets).
	part(model, "Rug", Vector3.new(DEPTH - 0.4, 0.12, 10.4), base * CFrame.new(DEPTH / 2, 0.06, 0), spec.color:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
	-- Comptoir : corps de bois, façade colorée, plateau doré.
	part(model, "Counter", Vector3.new(2.4, 3, 8), base * CFrame.new(3.2, 1.5, 0), WOOD, Enum.Material.Wood)
	part(model, "CounterFront", Vector3.new(0.2, 2.1, 7.2), base * CFrame.new(4.45, 1.5, 0), spec.color)
	part(model, "CounterTop", Vector3.new(3, 0.3, 8.6), base * CFrame.new(3.35, 3.15, 0), GOLD, Enum.Material.Metal)
	-- Estrade du guide, derrière le comptoir, contre le mur.
	part(model, "Riser", Vector3.new(2.2, RISER_HEIGHT, 3.6), base * CFrame.new(1.1, RISER_HEIGHT / 2, 0), WOOD, Enum.Material.Wood)
	-- Panneau au mur : cadre doré puis planche de la couleur du menu (l'écran y dessine icône + nom).
	part(model, "SignFrame", Vector3.new(9.4, 3.2, 0.3), base * CFrame.new(0.2, 10.2, 0) * CFrame.Angles(0, -math.pi / 2, 0), GOLD, Enum.Material.Metal)
	local sign = part(model, "Sign_" .. spec.menu, Vector3.new(9, 2.8, 0.3), base * CFrame.new(0.4, 10.2, 0) * CFrame.Angles(0, -math.pi / 2, 0), spec.color)
	sign.Name = "Sign_" .. spec.menu
	-- Lampe : projecteur discret au-dessus de la dalle, légèrement teinté.
	local lamp = part(model, "Lamp", Vector3.new(1, 0.4, 1), base * CFrame.new(8.2, 11.6, 0), GOLD, Enum.Material.Metal)
	lamp.CanCollide = false
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 70
	light.Range = 16
	light.Brightness = 1.6
	light.Color = Color3.new(1, 1, 1):Lerp(spec.color, 0.35)
	light.Parent = lamp
	-- Dalle : c'est elle que PlatesView surveille (même taille que PlatesView.PLATE_SIZE).
	local plate = part(model, "Plate_" .. spec.menu, Vector3.new(6.5, 0.4, 6.5), base * CFrame.new(8.2, 0.32, 0), spec.color)
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	model.Parent = hub
	makeGuide(spec, base, model)
end

for _, spec in BOOTHS do
	buildBooth(spec)
end
buildDividers(-1)
buildDividers(1)
hub.Parent = workspace
return "MenuHub construit : " .. #hub:GetChildren() .. " éléments"
