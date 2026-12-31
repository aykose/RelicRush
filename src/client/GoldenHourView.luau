--!strict

-- Habillage de l'« Heure Dorée » (2026-12-31, demande du propriétaire) : la salle passe doucement en doré, des rayons descendent de la coupole vers
-- le Gouffre, des paillettes et quelques pièces tombent. AFFICHAGE local : le revenu x2 est appliqué par le serveur (Config/Events).
-- Ciel ouvert (Nouvel An) : seulement la pluie d'or, la nuit reste comme elle est.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)

local GoldenHourView = {}

local FADE = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local GOLD = Color3.fromRGB(255, 200, 90)
local LIGHT = { TintColor = Color3.fromRGB(255, 220, 150), Brightness = 0.04, Saturation = 0.15 }
local REST = { TintColor = Color3.new(1, 1, 1), Brightness = 0, Saturation = 0 }
local RAYS = 8
local RAY_TOP = Vector3.new(0, 175, 0) -- le centre de la coupole
local RAY_RADIUS = 48 -- les rayons touchent le bord du Gouffre
local RAIN_LIFE = 13 -- s : du haut de la salle jusqu'au sol

local player = Players.LocalPlayer
local folder: Folder? = nil
local light: ColorCorrectionEffect? = nil

local function anchor(position: Vector3, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.Position = position
	part.Parent = parent
	return part
end

local function rain(parent: Instance, texture: string, rate: number, size: number, glow: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(RAIN_LIFE - 2, RAIN_LIFE)
	emitter.Speed = NumberRange.new(8.5, 10)
	emitter.SpreadAngle = Vector2.new(10, 10)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Size = NumberSequence.new(size)
	emitter.LightEmission = glow
	emitter.LightInfluence = 0
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	if glow > 0 then
		emitter.Color = ColorSequence.new(GOLD)
	end
	emitter.Parent = parent
end

local function turnOn()
	local created = Instance.new("Folder")
	created.Name = "GoldenHourVisuals" -- local à ce client
	folder = created
	local cloud = anchor(Vector3.new(0, 108, 0), Vector3.new(170, 1, 170), created)
	rain(cloud, "rbxasset://textures/particles/sparkles_main.dds", 40, 1.1, 1)
	rain(cloud, Icons.get("coin"), 5, 1.6, 0)
	if not NewYearRules.skyOn(EventClock.now()) then
		local top = anchor(RAY_TOP, Vector3.one, created)
		local from = Instance.new("Attachment")
		from.Parent = top
		for index = 1, RAYS do
			local angle = index / RAYS * math.pi * 2
			local to = Instance.new("Attachment")
			to.Position = Vector3.new(math.cos(angle) * RAY_RADIUS, 1 - RAY_TOP.Y, math.sin(angle) * RAY_RADIUS)
			to.Parent = top
			local ray = Instance.new("Beam")
			ray.Attachment0 = from
			ray.Attachment1 = to
			ray.Width0 = 3
			ray.Width1 = 20
			ray.FaceCamera = true
			ray.LightEmission = 1
			ray.LightInfluence = 0
			ray.Color = ColorSequence.new(GOLD)
			ray.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.6, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			})
			ray.Brightness = 0
			ray.Parent = top
			TweenService:Create(ray, FADE, { Brightness = 1 }):Play()
		end
		local effect = light or Instance.new("ColorCorrectionEffect")
		effect.Name = "GoldenHour"
		effect.Parent = Lighting
		light = effect
		TweenService:Create(effect, FADE, LIGHT):Play()
	end
	created.Parent = Workspace
end

-- Les rayons s'éteignent, la lumière revient, les dernières paillettes finissent de tomber.
local function turnOff(old: Folder)
	folder = nil
	for _, item in old:GetDescendants() do
		if item:IsA("Beam") then
			TweenService:Create(item, FADE, { Brightness = 0 }):Play()
		elseif item:IsA("ParticleEmitter") then
			item.Enabled = false
		end
	end
	if light ~= nil then
		TweenService:Create(light, FADE, REST):Play()
	end
	task.delay(RAIN_LIFE, old.Destroy, old)
end

local function sync()
	local on = Workspace:GetAttribute("ServerEvent") == "goldenHour"
		and player:GetAttribute("ExpeditionState") ~= "inExpedition"
	local current = folder
	if on and current == nil then
		turnOn()
	elseif not on and current ~= nil then
		turnOff(current)
	end
end

function GoldenHourView.start()
	Workspace:GetAttributeChangedSignal("ServerEvent"):Connect(sync)
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(sync)
	sync()
end

return GoldenHourView
