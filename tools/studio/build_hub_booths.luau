-- Construit le hub des menus dans le musée des Services : 8 GUICHETS SUR 2 NIVEAUX (2026-12-22, demande du propriétaire : « fais 1 étage, sépare les
-- guichets en 4, les plus utiles en bas, et agrandis-les »). En bas : Boutique, Marché, Quêtes, Rebirth. En haut : Catalogue, Caisses, Pass de Saison,
-- Cadeau du jour. Deux escaliers larges montent de chaque côté vers une galerie devant les guichets du haut.
-- Chaque guichet = un écran de fond (marbre, avec le panneau Sign_<menu> où l'écran dessine l'icône et le nom), un tapis de la couleur du menu, un
-- comptoir, une DALLE (Plate_<menu>, que PlatesView surveille), une AURA (halo néon, lumière, étincelles) et un GUIDE en 3D derrière le comptoir.
-- Le tout est dans le modèle Workspace.MenuHub. TOUTES les dimensions des guichets suivent SCALE ; PlatesView lit la taille réelle des dalles et des panneaux.
-- La structure d'origine du musée des Services est rangée dans ServerStorage.RemovedHubWalls (réversible, attribut OriginalParent).
-- À exécuter en mode EDIT (outil execute_luau). Rejouable : le modèle existant est remplacé. Penser à enregistrer la place : le décor vit dans la place.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Taille des guichets (1 = première version ; 1,35 le 2026-11-13 ; 1,15 à 7 en ligne ; 1,6 à 4 par niveau).
local SCALE = 1.6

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
local LINE_Z = 37 -- position de l'écran de fond (Z du sol : +Z = vers le fond) ; les guichets regardent vers -Z (l'entrée). Le mur de la Rotonde est vers 53
local BACKDROP = 16 -- hauteur de l'écran de fond = hauteur libre d'un niveau
local STOREY = 17 -- d'un sol à l'autre (dalle de 1 stud comprise)
local TOP_BACKDROP = 18.5 -- à l'étage, à ciel ouvert, l'écran monte plus haut...
local SIGN_Y = 15.5 -- ... et le panneau passe au-dessus de la casquette du guide, même vu d'en bas
local FRONT_Z = LINE_Z - DEPTH -- bord avant des guichets
local GALLERY = 6.4 -- largeur de la galerie du haut, devant les guichets
local STAIR_WIDTH = 8.5
local STEPS = STOREY -- marches de 1 stud
local TREAD = 1.45
local RISER_HEIGHT = 0.9 * SCALE
local NAVY = Color3.fromRGB(40, 52, 96)
local WOOD = Color3.fromRGB(88, 60, 44)
local MARBLE = Color3.fromRGB(236, 226, 204)
local GOLD = Color3.fromRGB(217, 162, 74)

local old = workspace:FindFirstChild("MenuHub")
if old then
	old:Destroy()
end
local hub = Instance.new("Model")
hub.Name = "MenuHub"

-- Menus de chaque niveau, de la GAUCHE à la DROITE vue depuis l'entrée (le joueur qui entre a son +X à sa gauche). Couleurs = PlatesView.PLATES.
local LEVELS = {
	{
		{ menu = "shop", color = Color3.fromRGB(232, 60, 148), skin = Color3.fromRGB(255, 214, 176) },
		{ menu = "market", color = Color3.fromRGB(40, 190, 180), skin = Color3.fromRGB(214, 160, 118) },
		{ menu = "quests", color = Color3.fromRGB(255, 154, 31), skin = Color3.fromRGB(196, 138, 98) },
		{ menu = "rebirth", color = Color3.fromRGB(240, 76, 86), skin = Color3.fromRGB(236, 184, 140) },
	},
	{
		{ menu = "catalogue", color = Color3.fromRGB(66, 196, 92), skin = Color3.fromRGB(224, 172, 128) },
		{ menu = "crates", color = Color3.fromRGB(255, 196, 40), skin = Color3.fromRGB(232, 180, 136) },
		{ menu = "season", color = Color3.fromRGB(130, 84, 232), skin = Color3.fromRGB(255, 208, 170) },
		{ menu = "daily", color = Color3.fromRGB(64, 172, 255), skin = Color3.fromRGB(255, 224, 190) },
	},
}
local COUNT = #LEVELS[1]
local HALF = COUNT * PITCH / 2 -- demi-largeur d'une rangée
local OUTER = HALF + 0.5 + STAIR_WIDTH -- bord extérieur des escaliers

-- Repère d'un guichet : X vers l'entrée (0 = l'écran de fond), Z le long de la ligne, Y vers le haut depuis le sol de son niveau.
local function baseFor(x: number, level: number): CFrame
	return floorTop * CFrame.new(x, (level - 1) * STOREY, LINE_Z) * CFrame.Angles(0, math.pi / 2, 0)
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

-- 2026-12-27 : ces guides à casquette sont ensuite remplacés par les Bacon Hair de build_hub_guides.luau (à lancer après ce script).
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
	rig:ScaleTo(SCALE / 1.15) -- le guide grandit avec son guichet (les échelles de HumanoidDescription sont plafonnées par Roblox)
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

-- Cloisons d'un niveau : une entre chaque guichet et une à chaque bout, de l'écran de fond jusqu'au bord avant.
local function buildDividers(level: number)
	local model = Instance.new("Model")
	model.Name = "Dividers_" .. level
	local height = 7 * SCALE
	for i = 0, COUNT do
		local base = baseFor(HALF - i * PITCH, level)
		part(model, "Divider", Vector3.new(DEPTH, height, 0.5), base * CFrame.new(DEPTH / 2, height / 2, 0), MARBLE, Enum.Material.Marble)
		part(model, "DividerCap", Vector3.new(DEPTH + 0.3, 0.35, 0.8), base * CFrame.new(DEPTH / 2, height + 0.1, 0), GOLD, Enum.Material.Metal)
		part(model, "DividerPost", Vector3.new(0.8, height + 0.35, 0.8), base * CFrame.new(DEPTH, (height + 0.35) / 2, 0), GOLD, Enum.Material.Metal)
	end
	model.Parent = hub
end

local function buildBooth(spec, x: number, level: number)
	local model = Instance.new("Model")
	model.Name = "Booth_" .. spec.menu
	local base = baseFor(x, level)
	local width = PITCH - 0.5
	local S = SCALE
	local plateX = 8.8 * S
	-- Écran de fond (remplace le mur) : marbre, liseré doré en haut ; le panneau y est fixé.
	local covered = level < #LEVELS -- un étage au-dessus
	local wallHeight = if covered then BACKDROP else TOP_BACKDROP
	part(model, "Backdrop", Vector3.new(0.5, wallHeight, PITCH), base * CFrame.new(0.25, wallHeight / 2, 0), MARBLE, Enum.Material.Marble)
	if not covered then
		part(model, "BackdropCap", Vector3.new(0.9, 0.4, PITCH + 0.1), base * CFrame.new(0.3, wallHeight + 0.2, 0), GOLD, Enum.Material.Metal)
	end
	-- Tapis de la couleur du menu (sépare visuellement les guichets).
	part(model, "Rug", Vector3.new(DEPTH - 0.6, 0.12, width - 0.8), base * CFrame.new(DEPTH / 2 + 0.2, 0.06, 0), spec.color:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
	-- Estrade du guide, derrière le comptoir, contre l'écran de fond.
	part(model, "Riser", Vector3.new(1.8 * S, RISER_HEIGHT, 3.6 * S), base * CFrame.new(1.4 * S, RISER_HEIGHT / 2, 0), WOOD, Enum.Material.Wood)
	-- Comptoir : corps de bois, façade colorée, plateau doré.
	part(model, "Counter", Vector3.new(2.4 * S, 3 * S, 6 * S), base * CFrame.new(3.6 * S, 1.5 * S, 0), WOOD, Enum.Material.Wood)
	part(model, "CounterFront", Vector3.new(0.2, 2.1 * S, 5.4 * S), base * CFrame.new(4.85 * S, 1.5 * S, 0), spec.color)
	part(model, "CounterTop", Vector3.new(3 * S, 0.3, 6.6 * S), base * CFrame.new(3.75 * S, 3.15 * S, 0), GOLD, Enum.Material.Metal)
	-- Panneau : cadre doré puis planche de la couleur du menu (l'écran y dessine icône + nom), face avant vers l'entrée (+X du guichet). En haut : sur
	-- l'écran de fond. Sous un étage : suspendu devant, entre les colonnes de la galerie (au fond, la galerie le cachait de loin).
	local signX = if covered then DEPTH + GALLERY - 0.6 else 0.6
	local signY = if covered then STOREY - 1 - 1.6 * S - 0.1 else SIGN_Y
	part(model, "SignFrame", Vector3.new(7.3 * S, 3.2 * S, 0.3), base * CFrame.new(signX, signY, 0) * CFrame.Angles(0, -math.pi / 2, 0), GOLD, Enum.Material.Metal)
	part(model, "Sign_" .. spec.menu, Vector3.new(6.9 * S, 2.8 * S, 0.3), base * CFrame.new(signX + 0.2, signY, 0) * CFrame.Angles(0, -math.pi / 2, 0), spec.color)
	-- Dalle : c'est elle que PlatesView surveille (sa taille règle le déclenchement).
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
	light.Range = 16 -- reste dans son niveau (une PointLight traverse les dalles)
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

-- Sol prolongé vers le fond : le sol du musée garde sa taille et sa place (d'autres scripts s'y repèrent).
local floorBack = floor.Size.Z / 2
local halfFloor = math.max(floor.Size.X / 2, OUTER + 0.4)
local groundDepth = LINE_Z + 1 - floorBack
part(hub, "Ground", Vector3.new(halfFloor * 2, floor.Size.Y, groundDepth), floor.CFrame * CFrame.new(0, 0, floorBack + groundDepth / 2), floor.Color, floor.Material)

-- Dalle de l'étage : au-dessus des guichets du bas, plus la galerie devant et un palier au bout de chaque escalier.
local function buildUpper()
	local model = Instance.new("Model")
	model.Name = "Upper"
	local top = STOREY
	local galleryZ = FRONT_Z - GALLERY
	local slabDepth = LINE_Z + 0.5 - FRONT_Z
	part(model, "Slab", Vector3.new(HALF * 2 + 0.6, 1, slabDepth), floorTop * CFrame.new(0, top - 0.5, FRONT_Z + slabDepth / 2), floor.Color, floor.Material)
	part(model, "Gallery", Vector3.new(OUTER * 2, 1, GALLERY), floorTop * CFrame.new(0, top - 0.5, galleryZ + GALLERY / 2), floor.Color, floor.Material)
	-- Bandeau doré sur la tranche, entre les deux escaliers.
	part(model, "Fascia", Vector3.new(HALF * 2 + 1, 1.5, 0.4), floorTop * CFrame.new(0, top - 0.55, galleryZ - 0.2), GOLD, Enum.Material.Metal)

	-- Garde-corps : vitre basse (on voit les guichets du haut depuis la plaza) et main courante dorée.
	local function rail(from: Vector3, to: Vector3)
		local middle = (from + to) / 2
		local length = (to - from).Magnitude
		local cf = floorTop * CFrame.lookAt(middle, to)
		local glass = part(model, "RailGlass", Vector3.new(0.25, 3, length), cf * CFrame.new(0, 1.5, 0), Color3.fromRGB(190, 225, 235), Enum.Material.SmoothPlastic)
		glass.Transparency = 0.7
		glass.CastShadow = false
		part(model, "RailTop", Vector3.new(0.6, 0.4, length + 0.4), cf * CFrame.new(0, 3.2, 0), GOLD, Enum.Material.Metal)
	end
	rail(Vector3.new(-HALF - 0.3, top, galleryZ + 0.3), Vector3.new(HALF + 0.3, top, galleryZ + 0.3))
	for _, side in { -1, 1 } do
		rail(Vector3.new(side * (OUTER - 0.3), top, galleryZ), Vector3.new(side * (OUTER - 0.3), top, FRONT_Z))
		rail(Vector3.new(side * (HALF + 0.4), top, FRONT_Z - 0.3), Vector3.new(side * OUTER, top, FRONT_Z - 0.3))
	end

	-- Colonnes sous la galerie, dans l'axe des cloisons.
	for i = 0, COUNT do
		local x = HALF - i * PITCH
		local height = STOREY - 1
		local column = part(model, "Column", Vector3.new(height, 1.5, 1.5), floorTop * CFrame.new(x, height / 2, galleryZ + 1) * CFrame.Angles(0, 0, math.pi / 2), MARBLE, Enum.Material.Marble)
		column.Shape = Enum.PartType.Cylinder
		for _, y in { 0.4, height - 0.4 } do
			part(model, "ColumnRing", Vector3.new(2.2, 0.8, 2.2), floorTop * CFrame.new(x, y, galleryZ + 1), GOLD, Enum.Material.Metal)
		end
	end

	-- Escaliers : marches pleines (comme ceux des musées des joueurs), nez doré, tapis rouge et rampes.
	local run = (STEPS - 1) * TREAD -- la dernière marche est la galerie
	local startZ = galleryZ - run
	for _, side in { -1, 1 } do
		local x = side * (HALF + 0.5 + STAIR_WIDTH / 2)
		for index = 1, STEPS - 1 do
			local z = startZ + (index - 0.5) * TREAD
			part(model, "Step", Vector3.new(STAIR_WIDTH, index, TREAD), floorTop * CFrame.new(x, index / 2, z), MARBLE, Enum.Material.Marble)
			part(model, "StepRunner", Vector3.new(STAIR_WIDTH - 2.4, 0.08, TREAD), floorTop * CFrame.new(x, index + 0.04, z), Color3.fromRGB(120, 24, 34), Enum.Material.Fabric)
			part(model, "StepNose", Vector3.new(STAIR_WIDTH, 0.22, 0.2), floorTop * CFrame.new(x, index - 0.09, z - TREAD / 2 - 0.05), GOLD, Enum.Material.Metal)
		end
		for _, edge in { -1, 1 } do
			local railX = x + edge * (STAIR_WIDTH / 2 - 0.3)
			rail(Vector3.new(railX, 1, startZ), Vector3.new(railX, STOREY, galleryZ))
		end
	end

	-- Le monde n'a pas de lumière ambiante : dalles lumineuses sous le plafond du bas, vers le bas seulement (comme MuseumService).
	for i = 1, COUNT do
		local x = HALF - (i - 0.5) * PITCH
		for _, z in { FRONT_Z + 4, LINE_Z - 6 } do
			local lamp = part(model, "CeilingLamp", Vector3.new(5, 0.3, 3), floorTop * CFrame.new(x, STOREY - 1.15, z), Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
			lamp.CanCollide = false
			lamp.CastShadow = false
			local light = Instance.new("SurfaceLight")
			light.Face = Enum.NormalId.Bottom
			light.Angle = 150
			light.Range = 24
			light.Brightness = 1.1
			light.Color = Color3.fromRGB(255, 232, 196)
			light.Shadows = false
			light.Parent = lamp
		end
	end
	model.Parent = hub
end

for level, booths in LEVELS do
	for index, spec in booths do
		buildBooth(spec, HALF - (index - 0.5) * PITCH, level)
	end
	buildDividers(level)
end
buildUpper()
-- Toujours chargé sur les clients (StreamingEnabled) : sinon un téléphone qui démarre loin du hub ne trouve pas les dalles (bug du 2026-12-22).
hub.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
hub.Parent = workspace
return "MenuHub construit : " .. #hub:GetDescendants() .. " éléments"
