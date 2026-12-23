--!strict

-- Feu et ombres des salles de Fouille (2026-12-23), purement CLIENT. Une ombre par lampe coûterait trop cher sur téléphone (plus de cent lampes) :
-- seules les plus proches du joueur en ont (Config/Look.rooms.shadowBudget). Les braseros visibles et proches reçoivent un feu et une lumière qui
-- vacille ; ceux des décors cachés (chaque salle porte les décors de tous ses types) n'ont rien.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Look = require(ReplicatedStorage.Shared.Config.Look)

local config = Look.rooms
local player = Players.LocalPlayer
local RoomLights = {}

type Flame = { holder: Attachment, light: PointLight, seed: number }
local flames: { [BasePart]: Flame } = {}
local shadowed: { [Light]: boolean } = {}

local function addFlame(brazier: BasePart)
	local holder = Instance.new("Attachment")
	holder.Name = "BrazierFire"
	holder.Position = Vector3.new(0, brazier.Size.Y * 0.35, 0)
	local light = Instance.new("PointLight")
	light.Color = config.fireColor
	light.Brightness = config.fireBrightness
	light.Range = config.fireLightRange
	light.Shadows = false
	light.Parent = holder
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 160, 60)
	fire.SecondaryColor = Color3.fromRGB(200, 70, 30)
	fire.Parent = holder
	holder.Parent = brazier
	flames[brazier] = { holder = holder, light = light, seed = math.random() * 100 }
end

local function removeFlame(brazier: BasePart)
	local flame = flames[brazier]
	if flame ~= nil then
		flame.holder:Destroy()
		flames[brazier] = nil
	end
end

-- Poussière qui flotte dans la lumière, autour du joueur (un seul émetteur).
local dust: Attachment? = nil
local function placeDust(origin: Vector3)
	local holder = dust
	if holder == nil then
		holder = Instance.new("Attachment")
		holder.Name = "RoomDust"
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Rate = config.dustRate
		emitter.Lifetime = NumberRange.new(4, 6)
		emitter.Speed = NumberRange.new(4, 11)
		emitter.Drag = 1.2
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.1),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new(0.45)
		emitter.Color = ColorSequence.new(config.dustColor)
		emitter.LightEmission = 0.5
		emitter.Parent = holder
		holder.Parent = Workspace.Terrain
		dust = holder
	end
	(holder :: Attachment).WorldPosition = origin + Vector3.yAxis * 3
end

-- Lueur qui suit le joueur, placée entre lui et la caméra pour éclairer les faces que l'on voit.
local glow: Attachment? = nil
local function placeGlow(origin: Vector3)
	local holder = glow
	if holder == nil then
		holder = Instance.new("Attachment")
		holder.Name = "PlayerGlow"
		local light = Instance.new("PointLight")
		light.Color = config.player.color
		light.Brightness = config.player.brightness
		light.Range = config.player.range
		light.Shadows = false
		light.Parent = holder
		holder.Parent = Workspace.Terrain
		glow = holder
	end
	local camera = Workspace.CurrentCamera
	local offset = if camera ~= nil then (camera.CFrame.Position - origin) * Vector3.new(1, 0, 1) else Vector3.zero
	local toCamera = if offset.Magnitude > 0.1
		then offset.Unit * math.min(offset.Magnitude, config.player.toCamera)
		else Vector3.zero;
	(holder :: Attachment).WorldPosition = origin + toCamera + Vector3.yAxis * config.player.height
end

local function clear()
	if glow ~= nil then
		glow:Destroy()
		glow = nil
	end
	if dust ~= nil then
		dust:Destroy()
		dust = nil
	end
	for brazier in flames do
		removeFlame(brazier)
	end
	for light in shadowed do
		light.Shadows = false
	end
	table.clear(shadowed)
end

local function refresh(origin: Vector3)
	for _, brazier in CollectionService:GetTagged(config.brazierTag) do
		if brazier:IsA("BasePart") then
			local wanted = brazier.Transparency < 1 and (brazier.Position - origin).Magnitude < config.fireRange
			if wanted and flames[brazier] == nil then
				addFlame(brazier)
			elseif not wanted then
				removeFlame(brazier)
			end
		end
	end
	for brazier in flames do
		if not brazier:IsDescendantOf(Workspace) then -- salle retirée par le streaming
			removeFlame(brazier)
		end
	end

	local near: { { light: Light, distance: number } } = {}
	for _, light in CollectionService:GetTagged(config.lightTag) do
		local bulb = light.Parent
		if light:IsA("Light") and bulb ~= nil and bulb:IsA("BasePart") and light.Enabled then
			local distance = (bulb.Position - origin).Magnitude
			if distance < config.shadowRange then
				table.insert(near, { light = light, distance = distance })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local keep: { [Light]: boolean } = {}
	for index = 1, math.min(config.shadowBudget, #near) do
		keep[near[index].light] = true
	end
	for light in shadowed do
		if not keep[light] then
			light.Shadows = false
			shadowed[light] = nil
		end
	end
	for light in keep do
		if not shadowed[light] then
			light.Shadows = true
			shadowed[light] = true
		end
	end
end

function RoomLights.start()
	local elapsed = 0
	local connection: RBXScriptConnection? = nil

	local function step(dt: number)
		elapsed += dt
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") then
			placeGlow(root.Position)
			if elapsed >= config.refresh then
				elapsed = 0
				refresh(root.Position)
				placeDust(root.Position)
			end
		end
		local now = os.clock()
		for _, flame in flames do
			flame.light.Brightness = config.fireBrightness * (1 + config.flicker * math.noise(now * 5, flame.seed))
		end
	end

	local function update()
		local inside = player:GetAttribute("ExpeditionState") == "inExpedition"
		if inside and connection == nil then
			connection = RunService.Heartbeat:Connect(step)
		elseif not inside and connection ~= nil then
			connection:Disconnect()
			connection = nil
			clear()
		end
	end
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(update)
	update()
end

return RoomLights
