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

local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local BaseUI = require(script.Parent.BaseUI)

local PitView = {}

local player = Players.LocalPlayer

local SPECIAL_LOOK: { [string]: { color: Color3?, material: Enum.Material?, glow: Color3? } } = {
	cracked = { material = Enum.Material.Slate },
	goldVein = { color = Color3.fromRGB(255, 200, 40), material = Enum.Material.Neon },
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
local rubble: { [string]: boolean } = {} -- cases remplies par les éboulis (Pit.Rubble) : bloc ordinaire, comme côté serveur
local pickaxeLevel = 1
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
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("X", x)
	part:SetAttribute("Y", y)
	part:SetAttribute("Z", z)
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
local function burst(position: Vector3, color: Color3)
	if debrisAttachment == nil or debrisAttachment.Parent == nil then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PitDebris"
		attachment.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Lifetime = NumberRange.new(0.35, 0.7)
		emitter.Speed = NumberRange.new(9, 16)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -50, 0)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-200, 200)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
		emitter.LightEmission = 0.35
		emitter.Parent = attachment
		debrisAttachment, debrisEmitter = attachment, emitter
	end
	local attachment = debrisAttachment :: Attachment
	local emitter = debrisEmitter :: ParticleEmitter
	attachment.WorldPosition = position
	emitter.Color = ColorSequence.new(color)
	emitter:Emit(18)
end

local function removeBlock(key: string)
	broken[key] = true
	localDamage[key] = nil
	rubble[key] = nil
	local part = parts[key]
	if part ~= nil then
		parts[key] = nil
		burst(part.Position, part.Color)
		-- Le « pop » seulement pour les casses proches : à 11 joueurs, entendre tout le Gouffre deviendrait un bruit de fond.
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") and (root.Position - part.Position).Magnitude < 20 then
			BaseUI.play("tick")
		end
		part.CanCollide = false
		local tween = TweenService:Create(part, TweenInfo.new(0.18), { Size = Vector3.zero, Transparency = 1 })
		tween.Completed:Once(function()
			part:Destroy()
		end)
		tween:Play()
	end
	local x, y, z = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
	if x ~= nil then
		revealAround(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number)
	end
end

-- Retour immédiat d'un coup : le bloc s'assombrit selon les dégâts prévus (le serveur confirmera la casse).
local function crack(part: BasePart, key: string)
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
	local baseColor = part:GetAttribute("BaseColor")
	if typeof(baseColor) == "Color3" then
		part.Color = baseColor:Lerp(Color3.new(0, 0, 0), 0.5 * ratio)
	end
	BaseUI.play("hit")
end

local pointer: Vector2? = nil -- dernière position du doigt (tactile) ; nil = souris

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

function PitView.start()
	if not Settings.Features.pit then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "PitBlocks"
	folder.Parent = Workspace
	hitRemote = Remotes.get(Remotes.Names.PitHit)

	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or type(state.seed) ~= "number" then
			return
		end
		siteId = if type(state.site) == "string" then state.site else "Classic"
		seed = state.seed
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
	local holding = false
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
			pointer = nil
		elseif input.UserInputType == Enum.UserInputType.Touch then
			holding = true
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and holding then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			holding = false
		end
	end)
	local nextHit = 0
	local nextRefused = 0 -- coup que le serveur refusera (pioche trop faible, bloc trop loin) : envoyé rarement, pour son message seulement
	RunService.RenderStepped:Connect(function()
		if not holding then
			return
		end
		local now = os.clock()
		if now < nextHit then
			return
		end
		local part = targetUnderPointer()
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
		if tooHard or tooFar then
			if now >= nextRefused then
				nextRefused = now + 1.5
				hitRemote:FireServer(x, y, z) -- le serveur répond par le message (« Trop dur ! », « Trop loin ! »)
			end
			return
		end
		crack(part, part.Name)
		hitRemote:FireServer(x, y, z)
	end)

	-- Caméra courte sous la surface du Gouffre (2026-12-21) : loin derrière le personnage, dans un puits large d'un bloc, elle passait
	-- dans la roche et montrait le vide. Le recul normal revient dès qu'on remonte.
	local normalZoom = player.CameraMaxZoomDistance
	local insidePit = false
	task.spawn(function()
		while true do
			task.wait(0.25)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local below = false
			if root ~= nil and root:IsA("BasePart") then
				local offset = root.Position - originPos
				local radius = (Pit.Grid.radius + 1) * Pit.Grid.blockSize
				below = offset.Y < -Pit.Grid.blockSize and Vector2.new(offset.X, offset.Z).Magnitude < radius
			end
			if below ~= insidePit then
				insidePit = below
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
