-- Construit le hub des menus dans le musée des Services : 7 GUICHETS EN LIGNE (le 7e « Caisses » depuis le 2026-12-22), séparés par des cloisons, sans murs ni piliers autour. Chaque guichet = un écran de fond (marbre, avec le panneau Sign_<menu> où
-- l'écran dessine l'icône et le nom), un tapis de la couleur du menu, un comptoir, une DALLE (Plate_<menu>, ce que PlatesView utilise pour ouvrir le menu), une AURA (halo néon, lumière, étincelles) et un
-- GUIDE en 3D (rig R15 de Roblox, uniforme et casquette de la couleur du menu) debout derrière le comptoir sur une petite estrade. Le tout est dans le modèle Workspace.MenuHub (PlatesView le détecte et
-- n'ajoute que les écrans). TOUTES les dimensions suivent le facteur SCALE (1 = taille d'origine) : PlatesView.PLATE_SIZE doit valoir 6,5 x SCALE et son panneau PixelsPerStud 60 / SCALE.
-- Toute la structure du musée des Services (murs WallLeft, WallRight, BackWall, BackWallRight, dossier Facade avec piliers et poutres, enseigne Sign) est DÉPLACÉE dans ServerStorage.RemovedHubWalls
-- (réversible : remettre chaque élément dans le musée, l'attribut OriginalParent dit d'où il vient). À exécuter en mode EDIT (outil execute_luau). Rejouable : le modèle existant est remplacé.
-- Penser à enregistrer la place (Ctrl+S) : le décor vit dans la place, pas dans git.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Taille des guichets (1 = première version). 1,35 le 2026-11-13 (« grossis les stands ») ; 1,15 le 2026-12-22 : 7 guichets doivent tenir
-- entre les murs des musées voisins (7 x 9,2 x 1,15 + 4 = 78 studs, la largeur du sol).
local SCALE = 1.15

local museum
for _, m in workspace.Museums:GetChildren() do
	if m:GetAttribute("Services") == true then
		museum = m
	end
end
assert(museum, "musée des Services introuvable")
local floor = museum.Floor
local floorTop = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)

-- Murs et structure : déplacés (jamais détruits) dans ServerStorage.RemovedHubWalls ; l'attribut OriginalParent garde l'endroit d'où ils viennent.
local removed = ServerStorage:FindFirstChild("RemovedHubWalls")
if removed == nil then
	removed = Instance.new("Folder")
	removed.Name = "RemovedHubWalls"
	removed.Parent = ServerStorage
end
local function stash(item: Instance)
	item:SetAttribute("OriginalParent", item.Parent and item.Parent:GetFullName() or "")
	item.Parent = removed
end
for _, name in { "WallLeft", "WallRight", "BackWall", "BackWallRight", "Facade", "Sign" } do
	local item = museum:FindFirstChild(name)
	if item then
		stash(item)
	end
end

local PITCH = 9.2 * SCALE -- largeur d'un guichet (centre à centre)
local DEPTH = 13 * SCALE -- profondeur d'un guichet, de l'écran de fond vers l'entrée
local LINE_Z = 14 -- position de l'écran de fond sur le sol (Z du sol : +Z = vers le fond du musée) ; les guichets regardent vers -Z (l'entrée)
local RISER_HEIGHT = 0.9 * SCALE
local NAVY = Color3.fromRGB(40, 52, 96)
local WOOD = Color3.fromRGB(88, 60, 44)
local MARBLE = Color3.fromRGB(236, 226, 204)
local GOLD = Color3.fromRGB(217, 162, 74)

-- Le sol vert s'élargit pour porter toute la ligne (il reste centré : seule sa largeur change).
floor.Size = Vector3.new(math.max(floor.Size.X, 7 * PITCH + 4), floor.Size.Y, floor.Size.Z)

local old = workspace:FindFirstChild("MenuHub")
if old then
	old:Destroy()
end
local hub = Instance.new("Model")
hub.Name = "MenuHub"

-- Menus, de la GAUCHE à la DROITE vue depuis l'entrée. x = position le long de la ligne dans le repère du sol (le joueur qui entre a son +X à sa gauche).
-- Couleurs = celles des plaques (PlatesView.PLATES).
local BOOTHS = {
	{ menu = "crates", x = 3 * PITCH, color = Color3.fromRGB(255, 196, 40), skin = Color3.fromRGB(232, 180, 136) },
	{ menu = "shop", x = 2 * PITCH, color = Color3.fromRGB(232, 60, 148), skin = Color3.fromRGB(255, 214, 176) },
	{ menu = "season", x = 1 * PITCH, color = Color3.fromRGB(130, 84, 232), skin = Color3.fromRGB(255, 208, 170) },
	{ menu = "catalogue", x = 0, color = Color3.fromRGB(66, 196, 92), skin = Color3.fromRGB(224, 172, 128) },
	{ menu = "daily", x = -1 * PITCH, color = Color3.fromRGB(64, 172, 255), skin = Color3.fromRGB(255, 224, 190) },
	{ menu = "quests", x = -2 * PITCH, color = Color3.fromRGB(255, 154, 31), skin = Color3.fromRGB(196, 138, 98) },
	{ menu = "rebirth", x = -3 * PITCH, color = Color3.fromRGB(240, 76, 86), skin = Color3.fromRGB(236, 184, 140) },
}

-- Repère d'un guichet : X vers l'entrée (0 = l'écran de fond), Z le long de la ligne, Y vers le haut depuis le sol.
local function baseFor(x: number): CFrame
	return floorTop * CFrame.new(x, 0, LINE_Z) * CFrame.Angles(0, math.pi / 2, 0)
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
	d.HeightScale = 1.45 * SCALE
	d.WidthScale = 1.12 * SCALE
	d.HeadScale = 1.15 * SCALE
	d.Face = 144075659 -- sourire
	local rig = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	rig.Name = "Guide_" .. spec.menu
	for _, child in rig:GetChildren() do
		if child:IsA("LocalScript") or child:IsA("BodyColors") then
			child:Destroy()
		end
	end
	local function paint(names, color)
		for _, n in names do
			local p = rig:FindFirstChild(n)
			if p then
				(p :: MeshPart).Color = color
			end
		end
	end
	paint({ "UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }, spec.color)
	paint({ "Head", "LeftHand", "RightHand" }, spec.skin)
	paint({ "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }, NAVY)
	paint({ "LeftFoot", "RightFoot" }, Color3.fromRGB(70, 44, 40))
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	-- Pose : sur l'estrade derrière le comptoir, regard vers l'entrée (+X du guichet), pieds sur l'estrade.
	rig:PivotTo(base * CFrame.new(1.4 * SCALE, 4, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	local bbCf, bbSize = rig:GetBoundingBox()
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, base.Position.Y + RISER_HEIGHT - (bbCf.Position.Y - bbSize.Y / 2), 0))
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

-- Cloisons : une entre chaque guichet et une à chaque bout (7), de l'écran de fond jusqu'au bord avant.
local function buildDividers()
	local model = Instance.new("Model")
	model.Name = "Dividers"
	local height = 7 * SCALE
	for i = 0, #BOOTHS do
		local x = BOOTHS[1].x + PITCH / 2 - i * PITCH
		local base = baseFor(x)
		part(model, "Divider", Vector3.new(DEPTH, height, 0.5), base * CFrame.new(DEPTH / 2, height / 2, 0), MARBLE, Enum.Material.Marble)
		part(model, "DividerCap", Vector3.new(DEPTH + 0.3, 0.35, 0.8), base * CFrame.new(DEPTH / 2, height + 0.1, 0), GOLD, Enum.Material.Metal)
		part(model, "DividerPost", Vector3.new(0.8, height + 0.35, 0.8), base * CFrame.new(DEPTH, (height + 0.35) / 2, 0), GOLD, Enum.Material.Metal)
	end
	model.Parent = hub
end

local function buildBooth(spec)
	local model = Instance.new("Model")
	model.Name = "Booth_" .. spec.menu
	local base = baseFor(spec.x)
	local width = PITCH - 0.5
	local S = SCALE
	local plateX = 8.8 * S
	-- Écran de fond (remplace le mur) : marbre, liseré doré en haut ; le panneau y est fixé.
	part(model, "Backdrop", Vector3.new(0.5, 12 * S, PITCH), base * CFrame.new(0.25, 6 * S, 0), MARBLE, Enum.Material.Marble)
	part(model, "BackdropCap", Vector3.new(0.9, 0.4, PITCH + 0.1), base * CFrame.new(0.3, 12 * S + 0.2, 0), GOLD, Enum.Material.Metal)
	-- Tapis de la couleur du menu (sépare visuellement les guichets).
	part(model, "Rug", Vector3.new(DEPTH - 0.6, 0.12, width - 0.8), base * CFrame.new(DEPTH / 2 + 0.2, 0.06, 0), spec.color:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
	-- Estrade du guide, derrière le comptoir, contre l'écran de fond.
	part(model, "Riser", Vector3.new(1.8 * S, RISER_HEIGHT, 3.6 * S), base * CFrame.new(1.4 * S, RISER_HEIGHT / 2, 0), WOOD, Enum.Material.Wood)
	-- Comptoir : corps de bois, façade colorée, plateau doré.
	part(model, "Counter", Vector3.new(2.4 * S, 3 * S, 6 * S), base * CFrame.new(3.6 * S, 1.5 * S, 0), WOOD, Enum.Material.Wood)
	part(model, "CounterFront", Vector3.new(0.2, 2.1 * S, 5.4 * S), base * CFrame.new(4.85 * S, 1.5 * S, 0), spec.color)
	part(model, "CounterTop", Vector3.new(3 * S, 0.3, 6.6 * S), base * CFrame.new(3.75 * S, 3.15 * S, 0), GOLD, Enum.Material.Metal)
	-- Panneau fixé sur l'écran de fond : cadre doré puis planche de la couleur du menu (l'écran y dessine icône + nom). Face avant vers l'entrée (+X du guichet).
	part(model, "SignFrame", Vector3.new(7.3 * S, 3.2 * S, 0.3), base * CFrame.new(0.6, 9.6 * S, 0) * CFrame.Angles(0, -math.pi / 2, 0), GOLD, Enum.Material.Metal)
	part(model, "Sign_" .. spec.menu, Vector3.new(6.9 * S, 2.8 * S, 0.3), base * CFrame.new(0.8, 9.6 * S, 0) * CFrame.Angles(0, -math.pi / 2, 0), spec.color)
	-- Dalle : c'est elle que PlatesView surveille (taille = PlatesView.PLATE_SIZE).
	local plate = part(model, "Plate_" .. spec.menu, Vector3.new(6.5 * S, 0.4, 6.5 * S), base * CFrame.new(plateX, 0.32, 0), spec.color)
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	-- AURA (attire l'oeil, à la couleur du menu) : halo néon autour de la dalle, lumière colorée et étincelles qui montent. Rien n'est animé par script. (Un faisceau translucide a été essayé : il
	-- ressemblait à un cube de verre et masquait les guides et les panneaux voisins.)
	local halo = part(model, "AuraHalo", Vector3.new(0.12, 8.6 * S, 8.6 * S), base * CFrame.new(plateX, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), spec.color, Enum.Material.Neon) -- cylindre couché en disque
	halo.Shape = Enum.PartType.Cylinder
	halo.Transparency = 0.12
	halo.CanCollide = false
	halo.CanQuery = false
	halo.CanTouch = false
	halo.CastShadow = false
	local holder = part(model, "AuraLight", Vector3.new(0.4, 0.4, 0.4), base * CFrame.new(plateX, 3.4 * S, 0), spec.color)
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = spec.color
	light.Range = 15 * S
	light.Brightness = 1.3
	light.Parent = holder
	local source = part(model, "AuraSparks", Vector3.new(4.2 * S, 0.2, 4.2 * S), base * CFrame.new(plateX, 0.6, 0), spec.color)
	source.Transparency = 1
	source.CanCollide = false
	source.CanQuery = false
	source.CanTouch = false
	source.CastShadow = false
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(spec.color:Lerp(Color3.new(1, 1, 1), 0.35))
	sparks.LightEmission = 1
	sparks.Rate = 7
	sparks.Lifetime = NumberRange.new(1.6, 2.6)
	sparks.Speed = NumberRange.new(3, 5)
	sparks.SpreadAngle = Vector2.new(8, 8)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = source
	model.Parent = hub
	makeGuide(spec, base, model)
end

for _, spec in BOOTHS do
	buildBooth(spec)
end
buildDividers()
-- Toujours chargé sur les clients (StreamingEnabled) : sinon un téléphone qui démarre loin du hub ne trouve pas les dalles (bug du 2026-12-22).
hub.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
hub.Parent = workspace
return "MenuHub construit : " .. #hub:GetChildren() .. " éléments ; sol " .. tostring(floor.Size)
