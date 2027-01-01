--!strict

-- Décor du bord du Gouffre, par Site (étape 5b, 2026-12-21) : pièces des kits 3D des Fouilles (PitDecorKit), posées en cercle selon
-- Config/Pit.Sites[].look.decor, reconstruites quand le Site change. Tout est local (affichage) : aucune collision, aucune requête de rayon,
-- rien d'envoyé au serveur. Les maillages se chargent en asynchrone (AssetService) ; un gabarit par pièce, cloné ensuite.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitDecorKit = require(ReplicatedStorage.Shared.PitDecorKit)

local PitAudio = require(script.Parent.PitAudio)

local PitDecorView = {}

local templates: { [string]: MeshPart | false } = {}
local folder: Folder? = nil
local builtFor: string? = nil
local build = 0 -- numéro de construction : une construction dépassée (Site changé entre-temps) s'arrête

-- Partagé avec PitAltarView (un seul chargement par maillage).
function PitDecorView.template(mesh: string): MeshPart?
	local cached = templates[mesh]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(mesh))
	end)
	if not ok or result == nil then
		warn(`[PitDecorView] maillage {mesh} impossible à charger : {tostring(result)}`)
		templates[mesh] = false
		return nil
	end
	templates[mesh] = result
	return result
end

-- Hauteur du sol sous un point (le décor de la place, sans le Gouffre ni les joueurs) ; repli : la surface du Gouffre.
local function groundY(point: Vector3, origin: Vector3, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(Vector3.new(point.X, origin.Y + 30, point.Z), Vector3.new(0, -60, 0), params)
	return if hit ~= nil then hit.Position.Y else origin.Y
end

-- Feu d'un brasero : flamme (particules), lumière à la couleur de l'Aile, son de feu placé dans le monde.
local function addFire(piece: BasePart, light: Color3)
	local top = Instance.new("Attachment")
	top.Name = "Fire"
	top.Position = Vector3.new(0, piece.Size.Y / 2 - 0.4, 0)
	top.Parent = piece
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 90, 30))
	flame.LightEmission = 1
	flame.Rate = 24
	flame.Lifetime = NumberRange.new(0.5, 0.9)
	flame.Speed = NumberRange.new(3, 5)
	flame.SpreadAngle = Vector2.new(12, 12)
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flame.Parent = top
	local glow = Instance.new("PointLight")
	glow.Color = light
	glow.Range = 16
	glow.Brightness = 1.4
	glow.Shadows = false
	glow.Parent = top
	PitAudio.attachLoop("fire", top)
end

-- Lumière douce devant une pièce, au-dessus de sa mi-hauteur.
local function addGlow(piece: BasePart, color: Color3)
	local point = Instance.new("Attachment")
	point.Name = "Glow"
	point.Position = Vector3.new(0, piece.Size.Y * 0.15, -piece.Size.Z / 2 - 2.5)
	point.Parent = piece
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 14
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Parent = point
end

local function place(current: Pit.Site, placement: Pit.DecorPlacement, origin: Vector3, holder: Folder, ticket: number)
	local resolved = PitDecorKit.resolve(placement.kit, placement.piece)
	if resolved == nil then
		return
	end
	local base = PitDecorView.template(resolved.mesh)
	if base == nil or ticket ~= build then
		return
	end
	local size = resolved.size * placement.scale
	local ignore: { Instance } = { holder }
	-- Ni les blocs du Gouffre, ni le bord et les lanternes (cachées en Égypte, mais toujours là : un brasero se poserait dessus).
	for _, name in { "PitBlocks", "PitDecor" } do
		local skip = Workspace:FindFirstChild(name)
		if skip ~= nil then
			table.insert(ignore, skip)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character ~= nil then
			table.insert(ignore, other.Character)
		end
	end
	for _, degrees in placement.angles do
		local angle = math.rad(degrees)
		local flat = origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * placement.radius
		local y = if placement.wall == true
			then origin.Y + (placement.y or -1.5)
			else groundY(flat, origin, ignore) + size.Y / 2
		local position = Vector3.new(flat.X, y, flat.Z)
		local center = Vector3.new(origin.X, y, origin.Z)
		-- Face avant (-Z) vers le centre ; une pièce de paroi regarde aussi le centre, depuis le mur.
		local piece = base:Clone()
		piece.Name = placement.piece
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CastShadow = false
		piece.TextureID = resolved.texture
		piece.Size = size
		piece.CFrame = CFrame.lookAt(position, center)
		piece.Parent = holder
		if placement.fire == true then
			addFire(piece, current.look.light)
		end
		if placement.glow ~= nil then
			addGlow(piece, placement.glow)
		end
	end
end

local function setLanterns(visible: boolean)
	local decor = Workspace:FindFirstChild("PitDecor")
	if decor == nil then
		return
	end
	for _, item in decor:GetChildren() do
		if string.sub(item.Name, 1, 7) == "Lantern" and item:IsA("BasePart") then
			item.LocalTransparencyModifier = if visible then 0 else 1
			for _, light in item:GetDescendants() do
				if light:IsA("Light") then
					light.Enabled = visible
				end
			end
		end
	end
end

-- Pose le décor du Site (rien si c'est déjà celui-là). Appelé à chaque état du Gouffre ; le chargement des maillages ne bloque rien.
function PitDecorView.setSite(current: Pit.Site, origin: Vector3)
	if builtFor == current.id and folder ~= nil and folder.Parent ~= nil then
		return
	end
	builtFor = current.id
	build += 1
	local ticket = build
	-- Toujours le MÊME dossier : StyleCView le suit, un nouveau dossier resterait sans habillage.
	local holder = folder
	if holder == nil or holder.Parent == nil then
		holder = Instance.new("Folder")
		holder.Name = "PitSiteDecor"
		holder.Parent = Workspace
		folder = holder
	else
		holder:ClearAllChildren()
	end
	setLanterns(current.look.hideLanterns ~= true)
	for _, placement in current.look.decor do
		task.spawn(place, current, placement, origin, holder, ticket)
	end
end

return PitDecorView
