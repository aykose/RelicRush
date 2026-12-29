--!strict

-- Le Gouffre vu par le client (refonte 2026-12-19). Reconstruit la grille à partir de la GRAINE envoyée par le serveur (PitRules.blockAt :
-- même résultat partout), ne dessine que les blocs à l'air libre (performance mobile), et envoie des INTENTIONS de coup (PitHit).
-- Le serveur valide tout : ici, rien ne décide d'un butin ni d'un bloc cassé. Les fissures sont un retour local immédiat (prédiction).
--
-- Contrôles : maintenir le clic (ou le doigt) sur un bloc = creuser à la cadence de la pioche.
-- ÉCRIT SANS STUDIO (2026-12-19) : à tester en Play, interrupteur Settings.Features.pit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local PitAudio = require(script.Parent.PitAudio)
local Gamepad = require(script.Parent.Gamepad)
local HotbarUI = require(script.Parent.HotbarUI)
local PickaxeView = require(script.Parent.PickaxeView)
local PitDecorView = require(script.Parent.PitDecorView)
local BlockFx = require(script.Parent.BlockFx)

local PitView = {}

local player = Players.LocalPlayer

local SPECIAL_LOOK: { [string]: { color: Color3?, material: Enum.Material?, glow: Color3? } } = {
	cracked = { material = Enum.Material.Slate },
	goldVein = {
		color = Color3.fromRGB(255, 246, 72),
		material = Enum.Material.Foil,
		glow = Color3.fromRGB(255, 190, 80),
	},
	buriedChest = { color = Color3.fromRGB(150, 95, 40), glow = Color3.fromRGB(255, 220, 120) },
	giant = { glow = Color3.fromRGB(120, 255, 160) },
	dynamite = { color = Color3.fromRGB(220, 50, 40), material = Enum.Material.Neon },
}

local folder: Folder
local siteId = "Classic"
local seed = 0
local originPos = Vector3.zero
local broken: { [string]: boolean } = {}
local parts: { [string]: BasePart } = {}
local localDamage: { [string]: number } = {}
local contactAt: { [string]: number } = {} -- moment où ma pioche touche ce bloc : la casse affichée attend ce contact
local rubble: { [string]: boolean } = {} -- cases remplies par les éboulis (Pit.Rubble) : bloc ordinaire, comme côté serveur
local pickaxeLevel = 1
local refilling = false -- Effondrement en cours (12 s) : le serveur refuse les coups, donc pas de fissure ni de son
local tombWasOpen = false -- pour le grondement : joué quand le Tombeau s'ouvre, puis quand il s'effondre
local renown = 0

local hitRemote: RemoteEvent

local function site(): Pit.Site?
	return PitRules.getSite(siteId)
end

local function cellOf(part: Instance): (number?, number?, number?)
	local x, y, z = part:GetAttribute("X"), part:GetAttribute("Y"), part:GetAttribute("Z")
	if type(x) == "number" and type(y) == "number" and type(z) == "number" then
		return x, y, z
	end
	return nil, nil, nil
end

local function makePart(x: number, y: number, z: number)
	local key = PitRules.key(x, y, z)
	local current = site()
	if parts[key] ~= nil or broken[key] or current == nil then
		return
	end
	local block = PitRules.blockAt(current, seed, x, y, z, rubble[key])
	local ox, oy, oz = PitRules.worldOffset(x, y, z)
	local size = Pit.Grid.blockSize
	local part = Instance.new("Part")
	part.Name = key
	part.Anchored = true
	part.CanCollide = true
	part.CastShadow = false
	part.Size = Vector3.new(size, size, size)
	part.Position = originPos + Vector3.new(ox, oy, oz)
	part.Color = current.colors[block.layerIndex]
	part.Material = current.look.materials[block.layerIndex] or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("X", x)
	part:SetAttribute("Y", y)
	part:SetAttribute("Z", z)
	part:SetAttribute("Surface", current.look.surfaces[block.layerIndex] or "hard") -- son du coup et de la casse (Config/Sounds.Pit)
	local special = block.special
	if special ~= nil then
		local look = SPECIAL_LOOK[special.id]
		if look ~= nil then
			if look.color ~= nil then
				part.Color = look.color
			end
			if look.material ~= nil then
				part.Material = look.material
			end
			if look.glow ~= nil then
				local highlight = Instance.new("Highlight")
				highlight.FillTransparency = 0.8
				highlight.OutlineColor = look.glow
				highlight.DepthMode = Enum.HighlightDepthMode.Occluded
				highlight.Parent = part
			end
		end
	end
	part:SetAttribute("BaseColor", part.Color) -- couleur finale (bloc spécial compris) : la fissure l'assombrit à partir d'elle
	part.Parent = folder
	parts[key] = part
end

-- Dessine les blocs encore pleins autour d'une case vide, sur DEUX épaisseurs (2026-12-21) : avec une seule, la caméra qui frôle la
-- paroi d'un puits étroit voyait le vide derrière (« le Gouffre paraît creux »). Seuls les blocs proches d'un trou existent : le reste
-- de la masse n'est jamais dessiné (performance mobile).
local NEIGHBOURS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 0, 1, 0 }, { 0, -1, 0 } }
local REVEAL_DEPTH = 2
local function revealAround(x: number, y: number, z: number, depth: number?)
	local left = depth or REVEAL_DEPTH
	for _, offset in NEIGHBOURS do
		local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
		if PitRules.inBounds(nx, ny, nz) and not broken[PitRules.key(nx, ny, nz)] then
			makePart(nx, ny, nz)
			if left > 1 then
				revealAround(nx, ny, nz, left - 1)
			end
		end
	end
end

local function rebuild()
	folder:ClearAllChildren()
	parts = {}
	localDamage = {}
	contactAt = {}
	local r = Pit.Grid.radius
	for x = -r, r do
		for z = -r, r do
			if PitRules.inBounds(x, 1, z) then
				makePart(x, 1, z)
			end
		end
	end
	for key in broken do
		local x, y, z = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
		if x ~= nil then
			revealAround(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number)
		end
	end
	for key in broken do
		local part = parts[key]
		if part ~= nil then
			part:Destroy()
			parts[key] = nil
		end
	end
end

-- Gerbe d'éclats à la couleur du bloc cassé (purement visuel, local). Un seul émetteur réutilisé, déplacé à chaque casse.
local debrisAttachment: Attachment? = nil
local debrisEmitter: ParticleEmitter? = nil
local function burst(position: Vector3, color: Color3, count: number)
	if debrisAttachment == nil or debrisAttachment.Parent == nil then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PitDebris"
		attachment.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Lifetime = NumberRange.new(0.5, 0.95)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.Drag = 3
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -9, 0)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-60, 60)
		emitter.Size = NumberSequence.new(1.2, 3)
		emitter.Transparency = NumberSequence.new(0.45, 1)
		emitter.LightEmission = 0.35
		emitter.Parent = attachment
		debrisAttachment, debrisEmitter = attachment, emitter
	end
	local attachment = debrisAttachment :: Attachment
	local emitter = debrisEmitter :: ParticleEmitter
	attachment.WorldPosition = position
	emitter.Color = ColorSequence.new(color)
	emitter:Emit(count)
end

-- La casse affichée : son, poussière, morceaux (BlockFx).
local function shatter(part: BasePart, floor: number)
	if part.Parent == nil then
		return
	end
	burst(part.Position, part.Color, 10)
	-- La casse seulement pour les blocs proches, plus faible avec la distance : à 11 joueurs, entendre tout le Gouffre deviendrait un
	-- bruit de fond.
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local distance = if root ~= nil and root:IsA("BasePart")
		then (root.Position - part.Position).Magnitude
		else math.huge
	if distance < 24 then
		local soft = part:GetAttribute("Surface") == "soft"
		PitAudio.play(if soft then "breakSoft" else "breakHard", 1 - distance / 32)
	end
	BlockFx.shatter(part, floor)
end

local function removeBlock(key: string)
	broken[key] = true
	localDamage[key] = nil
	rubble[key] = nil
	local part = parts[key]
	local pending = (contactAt[key] or 0) - os.clock()
	contactAt[key] = nil
	if part ~= nil then
		parts[key] = nil
		part.CanCollide = false
		part.CanQuery = false -- la pioche vise déjà le bloc de derrière
		local bx, by, bz = cellOf(part)
		local floor = -math.huge
		if bx ~= nil and by ~= nil and bz ~= nil and not broken[PitRules.key(bx, by + 1, bz)] then
			floor = part.Position.Y - part.Size.Y / 2
		end
		if pending > 0 then
			task.delay(pending, shatter, part, floor) -- la pioche est encore en l'air
		else
			shatter(part, floor)
		end
	end
	local x, y, z = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
	if x ~= nil then
		revealAround(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number)
	end
end

-- Retour immédiat d'un coup : le bloc s'assombrit selon les dégâts prévus (le serveur confirmera la casse).
local function crack(part: BasePart, key: string, delay: number)
	local current = site()
	local x, y, z = cellOf(part)
	if current == nil or x == nil then
		return
	end
	local block = PitRules.blockAt(current, seed, x :: number, y :: number, z :: number, rubble[key])
	-- Même dégâts que le serveur (coups minimum par couche compris), sinon la fissure annonce une casse qui n'arrive pas.
	localDamage[key] = (localDamage[key] or 0)
		+ ToolRules.hitDamage(pickaxeLevel, current, renown, block.health, block.layer.minHits)
	local ratio = math.clamp(localDamage[key] / block.health, 0, 0.95)
	-- Le bloc s'assombrit au lieu de rétrécir (2026-12-21) : rétréci, il ouvrait des fentes sur le vide non dessiné derrière lui.
	contactAt[key] = os.clock() + delay
	task.delay(delay, function()
		if part.Parent == nil then
			return
		end
		PitAudio.play(if part:GetAttribute("Surface") == "soft" then "hitSoft" else "hitHard")
		if parts[key] ~= part then
			return -- il casse sur ce coup : BlockFx.shatter s'en occupe
		end
		BlockFx.punch(part)
		burst(part.Position:Lerp(part.Position + Vector3.new(0, part.Size.Y / 2, 0), 0.9), part.Color, 3)
		local baseColor = part:GetAttribute("BaseColor")
		if typeof(baseColor) == "Color3" then
			local dark = baseColor:Lerp(Color3.new(0, 0, 0), 0.5 * ratio)
			TweenService:Create(part, TweenInfo.new(0.15), { Color = dark }):Play()
		end
	end)
end

local pointer: Vector2? = nil -- dernière position du doigt (tactile) ; nil = souris

-- Manette (2026-12-23) : pas de curseur, on vise avec la caméra (centre de l'écran). Si le centre tombe hors de portée (on regarde l'horizon),
-- on vise le bloc juste devant les pieds : R2 creuse toujours quelque chose. Le bloc visé est entouré (`padBox`).
local function blockAlong(origin: Vector3, direction: Vector3): BasePart?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local result = Workspace:Raycast(origin, direction, params)
	return if result ~= nil and result.Instance:IsA("BasePart") then result.Instance else nil
end
local function targetForPad(): BasePart?
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if camera == nil or root == nil or not root:IsA("BasePart") then
		return nil
	end
	local look = camera.CFrame.LookVector
	local aimed = blockAlong(camera.CFrame.Position, look * 120)
	if aimed ~= nil and (aimed.Position - root.Position).Magnitude <= Pit.Grid.reach then
		return aimed
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		return nil
	end
	local size = Pit.Grid.blockSize
	local ahead = blockAlong(root.Position, flat.Unit * size * 1.5) -- un mur devant le joueur
	-- Sinon le sol devant lui (même au fond d'un trou), puis le bloc sous ses pieds.
	for _, start in { root.Position + flat.Unit * size, root.Position } do
		if ahead ~= nil then
			break
		end
		ahead = blockAlong(start, Vector3.new(0, -Pit.Grid.reach, 0))
	end
	return ahead
end

local function targetUnderPointer(): BasePart?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local location = pointer or UserInputService:GetMouseLocation()
	-- GetMouseLocation compte la barre du haut, la position tactile non : ViewportPointToRay attend le repère de la fenêtre entière.
	local ray = if pointer ~= nil
		then camera:ScreenPointToRay(location.X, location.Y)
		else camera:ViewportPointToRay(location.X, location.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 120, params)
	if result ~= nil and result.Instance:IsA("BasePart") then
		return result.Instance
	end
	return nil
end

-- Ambiance du Site (étape 5a, 2026-12-21) : teinte de l'image et poussière dans le Gouffre, sable qui coule du bord en Égypte.
-- Tout est local et léger (mobile) : 1 émetteur de poussière qui suit le joueur, 6 filets de sable au plus.
local RIM_FALLS = 6
local tintEffect: ColorCorrectionEffect? = nil
local dustAttachment: Attachment? = nil
local dustEmitter: ParticleEmitter? = nil
local rimFalls: { Attachment } = {}
local haze: Part? = nil -- surface invisible au-dessus du Gouffre, d'où montent les grains (brume visible des abords)

local function ensureAmbience()
	if tintEffect == nil or tintEffect.Parent == nil then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "PitTint"
		effect.TintColor = Color3.new(1, 1, 1)
		effect.Parent = Lighting
		tintEffect = effect
	end
	if dustAttachment == nil or dustAttachment.Parent == nil then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PitDust"
		attachment.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		-- Une attache n'a pas de volume : les grains partent du joueur dans tous les sens puis ralentissent (Drag) et flottent autour.
		emitter.Rate = 8
		emitter.Lifetime = NumberRange.new(3, 5)
		emitter.Speed = NumberRange.new(3, 7)
		emitter.Drag = 1.2
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.LightEmission = 0.6
		emitter.Parent = attachment
		dustAttachment, dustEmitter = attachment, emitter
	end
end

-- Brume au-dessus du Gouffre : une plaque invisible de la taille du Gouffre émet des grains lents qui montent, à la couleur de l'Aile.
-- Active seulement quand le joueur est aux abords ou dedans (rien à calculer depuis le musée).
local function buildHaze(current: Pit.Site)
	if haze == nil or haze.Parent == nil then
		local plate = Instance.new("Part")
		plate.Name = "PitHaze"
		plate.Anchored = true
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
		plate.Transparency = 1
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Rate = Pit.Ambience.hazeRate
		emitter.Lifetime = NumberRange.new(5, 8)
		emitter.Speed = NumberRange.new(1, 2.5)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.LightEmission = 0.7
		emitter.Parent = plate
		plate.Parent = Workspace
		haze = plate
	end
	local plate = haze :: Part
	local diameter = (Pit.Grid.radius * 2 + 1) * Pit.Grid.blockSize
	plate.Size = Vector3.new(diameter, 0.2, diameter)
	plate.Position = originPos + Vector3.new(0, 0.5, 0)
	local emitter = plate:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	emitter.Color = ColorSequence.new(current.look.dust)
end

-- Les lanternes du bord (décor de la place, Workspace.PitDecor, parts « LanternFlame ») prennent la lumière de l'Aile.
local function tintLanterns(current: Pit.Site)
	local decor = Workspace:FindFirstChild("PitDecor")
	if decor == nil then
		return
	end
	for _, item in decor:GetDescendants() do
		if item.Name == "LanternFlame" and item:IsA("BasePart") then
			item.Color = current.look.light
			for _, light in item:GetChildren() do
				if light:IsA("Light") then
					light.Color = current.look.light
				end
			end
		end
	end
end

-- Filets de sable autour du bord (Sites avec look.rimFall) : reconstruits à chaque nouvelle graine.
local function buildRimFalls(current: Pit.Site)
	for _, old in rimFalls do
		old:Destroy()
	end
	rimFalls = {}
	local color = current.look.rimFall
	if color == nil then
		return
	end
	local size = Pit.Grid.blockSize
	local edge = (Pit.Grid.radius + 0.5) * size
	for index = 1, RIM_FALLS do
		local angle = (index - 1) / RIM_FALLS * math.pi * 2 + seed % 7 -- la graine fait tourner les filets d'un Gouffre à l'autre
		local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local attachment = Instance.new("Attachment")
		attachment.Name = "PitRimFall"
		attachment.WorldPosition = originPos + outward * edge + Vector3.new(0, 0.5, 0)
		attachment.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(color)
		emitter.Rate = 22
		emitter.Lifetime = NumberRange.new(2, 2.6)
		emitter.Speed = NumberRange.new(1.5, 2.5)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.SpreadAngle = Vector2.new(8, 8)
		emitter.Acceleration = Vector3.new(0, -30, 0) - outward * 1.5 -- tombe en longeant la paroi
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0.5) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.8) })
		emitter.Parent = attachment
		table.insert(rimFalls, attachment)
	end
end

-- Zones d'ambiance : "out" (musée), "near" (abords, jusqu'au tapis), "inside" (sous la surface du Gouffre). La teinte change en douceur.
-- Casque invisible (bug du 2026-12-22, vu par le propriétaire dans le Noyau) : la tête d'un personnage R15 n'a PAS de collision, et le corps
-- solide tient dans 4 studs. Dans un tunnel d'un seul bloc de haut (on casse le bloc du bas, celui du haut reste), le joueur avançait donc
-- avec la tête et la caméra DANS le bloc du dessus : il le « traversait ». Une boîte solide, invisible et sans masse, soudée à la tête,
-- rend le personnage trop grand pour ces tunnels (vérifié en Play : il s'arrête devant). Seulement dans le Gouffre, et seulement pour son
-- propre personnage (sa physique est calculée ici, sur ce client).
local HEAD_GUARD = "PitHeadGuard"
local function setHeadGuard(on: boolean)
	local character = player.Character
	local head = if character ~= nil then character:FindFirstChild("Head") else nil
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local existing = (character :: Model):FindFirstChild(HEAD_GUARD)
	if not on then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end
	if existing ~= nil then
		return
	end
	local guard = Instance.new("Part")
	guard.Name = HEAD_GUARD
	guard.Size = Vector3.new(1.4, 1.4, 1.4)
	guard.Transparency = 1
	guard.CanCollide = true
	guard.CanQuery = false -- ne gêne ni le pointage des blocs ni les rayons de la caméra
	guard.CanTouch = false
	guard.Massless = true
	guard.CastShadow = false
	guard.CFrame = head.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = guard
	weld.Parent = guard
	guard.Parent = character
end

local function setZone(zone: string)
	ensureAmbience()
	local current = site()
	local inside = zone == "inside"
	local near = zone ~= "out"
	PitAudio.setLoop("deep", inside) -- grondement sourd sous la surface seulement
	local tint = Color3.new(1, 1, 1)
	if current ~= nil and near then
		tint = if inside then current.look.tint else tint:Lerp(current.look.tint, Pit.Ambience.nearTintShare)
	end
	TweenService:Create(tintEffect :: ColorCorrectionEffect, TweenInfo.new(1.2), { TintColor = tint }):Play()
	local emitter = dustEmitter :: ParticleEmitter
	if current ~= nil then
		emitter.Color = ColorSequence.new(current.look.dust)
	end
	emitter.Enabled = near
	if haze ~= nil then
		(haze:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter).Enabled = near
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root ~= nil then
		local lamp = root:FindFirstChild("PitLamp")
		if inside and current ~= nil then
			if lamp == nil then
				local light = Instance.new("PointLight")
				light.Name = "PitLamp"
				light.Range = 22
				light.Brightness = 1.6
				light.Shadows = false
				light.Parent = root
				lamp = light
			end
			(lamp :: PointLight).Color = current.look.light
		elseif lamp ~= nil then
			lamp:Destroy()
		end
	end
end

function PitView.start()
	if not Settings.Features.pit then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "PitBlocks"
	BlockFx.start()
	folder.Parent = Workspace
	hitRemote = Remotes.get(Remotes.Names.PitHit)

	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or type(state.seed) ~= "number" then
			return
		end
		siteId = if type(state.site) == "string" then state.site else "Classic"
		seed = state.seed
		local nowRefilling = state.refilling == true
		local nowOpen = state.tombOpen == true
		if (nowOpen and not tombWasOpen) or (nowRefilling and not refilling) then
			PitAudio.play("tombOpen")
		end
		tombWasOpen = nowOpen
		refilling = nowRefilling
		originPos = if typeof(state.origin) == "Vector3" then state.origin else Vector3.zero
		broken = {}
		if type(state.broken) == "table" then
			for _, key in state.broken do
				if type(key) == "string" then
					broken[key] = true
				end
			end
		end
		rubble = {}
		if type(state.rubble) == "table" then
			for _, key in state.rubble do
				if type(key) == "string" then
					rubble[key] = true
				end
			end
		end
		rebuild()
		local current = site()
		if current ~= nil then
			buildRimFalls(current)
			buildHaze(current)
			tintLanterns(current)
			PitDecorView.setSite(current, originPos)
			ensureAmbience()
			local emitter = dustEmitter :: ParticleEmitter
			emitter.Color = ColorSequence.new(current.look.dust)
		end
	end)
	Remotes.get(Remotes.Names.PitBroken).OnClientEvent:Connect(function(keys: any)
		if type(keys) ~= "table" then
			return
		end
		for _, key in keys do
			if type(key) == "string" then
				removeBlock(key)
			end
		end
	end)
	-- Éboulis : la case redevient pleine. Le bloc tombe d'un demi-bloc et apparaît en fondu (le joueur voit d'où il vient).
	Remotes.get(Remotes.Names.PitRefill).OnClientEvent:Connect(function(keys: any)
		if type(keys) ~= "table" then
			return
		end
		for _, key in keys do
			if type(key) == "string" and broken[key] then
				local sx, sy, sz = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
				local x, y, z = tonumber(sx), tonumber(sy), tonumber(sz)
				if x ~= nil and y ~= nil and z ~= nil then
					broken[key] = nil
					localDamage[key] = nil
					rubble[key] = true
					makePart(x, y, z)
					local part = parts[key]
					if part ~= nil then
						local target = part.Position
						part.Position = target + Vector3.new(0, Pit.Grid.blockSize / 2, 0)
						part.Transparency = 1
						TweenService
							:Create(part, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								Position = target,
								Transparency = 0,
							})
							:Play()
						-- Le sable qui retombe, seulement pour un éboulis proche, plus faible avec la distance.
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
						if root ~= nil and root:IsA("BasePart") and (root.Position - target).Magnitude < 30 then
							PitAudio.play("rubble", 1 - (root.Position - target).Magnitude / 40)
						end
					end
				end
			end
		end
	end)
	Remotes.get(Remotes.Names.PitMine).OnClientEvent:Connect(function(mine: any)
		if type(mine) == "table" and type(mine.pickaxe) == "number" then
			pickaxeLevel = mine.pickaxe
		end
		local rebirths = player:GetAttribute("Rebirths")
		renown = if type(rebirths) == "number" then rebirths else 0
	end)

	-- Creuser : tant que le bouton (ou le doigt) est appuyé, un coup sur le bloc visé à la cadence de la pioche.
	-- Doigt (2026-12-22, bug « tourner la caméra casse un bloc ») : un doigt qui GLISSE tourne la caméra et ne creuse jamais ; un doigt
	-- immobile creuse en continu après un court instant ; un appui bref et immobile donne un seul coup (ToolRules.touchDig).
	local holding = false
	local padZone = "out" -- zone d'ambiance, recopiée plus bas : on n'entoure un bloc que près du Gouffre
	local digTouch: InputObject? = nil -- le doigt qui creuse (un autre doigt peut tenir le joystick)
	local touchStart = Vector2.zero
	local touchStartAt = 0
	local touchDragged = false
	local tapPending = false
	local function touchGesture(position: Vector2, ended: boolean): string
		local moved = (position - touchStart).Magnitude
		return ToolRules.touchDig(
			if touchDragged then math.huge else moved,
			os.clock() - touchStartAt,
			ended,
			Settings.UI.touchDragPixels,
			Settings.UI.touchHoldSeconds
		)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
			pointer = nil
		elseif input.UserInputType == Enum.UserInputType.Touch and digTouch == nil then
			digTouch = input
			touchStart = Vector2.new(input.Position.X, input.Position.Y)
			touchStartAt = os.clock()
			touchDragged = false
			pointer = touchStart
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == digTouch then
			local position = Vector2.new(input.Position.X, input.Position.Y)
			if touchGesture(position, false) == "drag" then
				touchDragged = true -- caméra : ce doigt ne creusera plus jusqu'à ce qu'il se lève
				holding = false
			end
			pointer = position
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = false
		elseif input == digTouch then
			if touchGesture(Vector2.new(input.Position.X, input.Position.Y), true) == "tap" then
				tapPending = true -- un seul coup, au prochain image
			end
			digTouch = nil
			holding = false
		end
	end)
	-- Le doigt immobile devient un creusage continu après touchHoldSeconds.
	RunService.Heartbeat:Connect(function()
		if digTouch ~= nil and not holding and not touchDragged then
			if touchGesture(Vector2.new(digTouch.Position.X, digTouch.Position.Y), false) == "hold" then
				holding = true
			end
		end
	end)
	local padHolding = false
	Gamepad.bind("Dig", Controls.Pad.dig, function()
		padHolding = true
	end, function()
		padHolding = false
	end)
	local padBox = Instance.new("SelectionBox")
	padBox.Name = "PadTarget"
	padBox.Color3 = Color3.new(1, 1, 1)
	padBox.LineThickness = 0.06
	padBox.Parent = player:WaitForChild("PlayerGui") -- pas dans `folder` : il est vidé à chaque reconstruction
	RunService.Heartbeat:Connect(function()
		local aiming = Gamepad.active() and padZone ~= "out" and not refilling and Gamepad.playing()
		padBox.Adornee = if aiming then targetForPad() else nil
		if padHolding and not Gamepad.playing() then
			padHolding = false -- un menu s'est ouvert pendant le maintien
		end
	end)
	local nextHit = 0
	local nextRefused = 0 -- coup que le serveur refusera (pioche trop faible, bloc trop loin) : envoyé rarement, pour son message seulement
	RunService.RenderStepped:Connect(function()
		if (not holding and not tapPending and not padHolding) or refilling then
			tapPending = false
			return
		end
		local now = os.clock()
		if now < nextHit then
			return -- un appui bref pendant la recharge de la pioche attend la fin de la recharge
		end
		tapPending = false
		local part = if padHolding then targetForPad() else targetUnderPointer()
		if part == nil then
			return
		end
		local x, y, z = cellOf(part)
		if x == nil then
			return
		end
		nextHit = now + 1 / ToolRules.pickaxe(pickaxeLevel).speed
		-- Même contrôle que le serveur avant la fissure : sinon le bloc rétrécit à chaque coup sans jamais casser (« ça ne creuse pas »).
		local current = site()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local tooHard = current ~= nil
			and not PitRules.canMine(
				pickaxeLevel,
				PitRules.blockAt(
					current,
					seed,
					x :: number,
					y :: number,
					z :: number,
					rubble[PitRules.key(x :: number, y :: number, z :: number)]
				)
			)
		local tooFar = root ~= nil
			and root:IsA("BasePart")
			and (root.Position - part.Position).Magnitude > Pit.Grid.reach + Pit.Grid.reachTolerance
		if not HotbarUI.holdingPickaxe() then
			-- Mains vides : pas de geste ni de fissure ; le serveur répond « prends ta pioche ». Un clic au loin ne dit rien.
			if not tooFar and now >= nextRefused then
				nextRefused = now + 1.5
				hitRemote:FireServer(x, y, z)
			end
			return
		end
		local contact = 0
		if not tooFar then
			contact = PickaxeView.hit(part.Position, pickaxeLevel) -- bloc trop dur : le geste part quand même, le message explique
		end
		if tooHard or tooFar then
			if now >= nextRefused then
				nextRefused = now + 1.5
				hitRemote:FireServer(x, y, z) -- le serveur répond par le message (« Trop dur ! », « Trop loin ! »)
			end
			return
		end
		crack(part, part.Name, contact)
		hitRemote:FireServer(x, y, z)
	end)

	-- Caméra courte sous la surface du Gouffre (2026-12-21) : loin derrière le personnage, dans un puits large d'un bloc, elle passait
	-- dans la roche et montrait le vide. Le recul normal revient dès qu'on remonte.
	local normalZoom = player.CameraMaxZoomDistance
	local insidePit = false
	local zone = "out"
	task.spawn(function()
		while true do
			task.wait(0.25)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local below = false
			local newZone = "out"
			if root ~= nil and root:IsA("BasePart") then
				local offset = root.Position - originPos
				local flat = Vector2.new(offset.X, offset.Z).Magnitude
				local radius = (Pit.Grid.radius + 1) * Pit.Grid.blockSize
				below = offset.Y < -Pit.Grid.blockSize and flat < radius
				if below then
					newZone = "inside"
				elseif
					flat < Pit.Ambience.nearRadius
					and offset.Y < Pit.Ambience.nearHeight
					and offset.Y > -Pit.Grid.blockSize * 2
				then
					newZone = "near"
				end
				if newZone ~= "out" and dustAttachment ~= nil then
					dustAttachment.WorldPosition = root.Position
				end
			end
			if newZone ~= zone then
				zone = newZone
				padZone = newZone
				setZone(newZone)
			end
			if below then
				setHeadGuard(true) -- aussi après une réapparition (nouveau personnage) ; ne fait rien s'il est déjà là
			end
			if below ~= insidePit then
				insidePit = below
				if not below then
					setHeadGuard(false)
				end
				if below then
					normalZoom = player.CameraMaxZoomDistance
					player.CameraMaxZoomDistance = math.min(normalZoom, Settings.UI.pitCameraZoom)
				else
					player.CameraMaxZoomDistance = normalZoom
				end
			end
		end
	end)

	Remotes.get(Remotes.Names.PitRequest):FireServer()
end

return PitView
