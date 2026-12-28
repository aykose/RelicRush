--!strict

-- Ciel de l'event du Nouvel An (Config/NewYear) : la coupole reste ouverte sur la nuit (MeteorView), avec des aurores, une neige légère et des
-- feux d'artifice au loin. À minuit : grand bouquet, puis tirs réguliers. Purement local, rien pendant une Fouille.
-- Léger pour les téléphones : 5 rubans, un émetteur de neige, au plus MAX_ROCKETS fusées à la fois.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local MeteorView = require(script.Parent.MeteorView)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)

local NewYearView = {}

local MAX_ROCKETS = 7
local BURST_LIFE = 2.6
local COLORS = {
	Color3.fromRGB(255, 205, 90),
	Color3.fromRGB(255, 95, 110),
	Color3.fromRGB(110, 200, 255),
	Color3.fromRGB(190, 120, 255),
	Color3.fromRGB(120, 240, 160),
	Color3.fromRGB(255, 255, 255),
}
local AURORAS = {
	{ y = 205, z = -95, bend = 60, width = 70, a = Color3.fromRGB(70, 240, 170), b = Color3.fromRGB(60, 170, 240) },
	{ y = 225, z = -45, bend = -70, width = 60, a = Color3.fromRGB(80, 220, 220), b = Color3.fromRGB(150, 100, 240) },
	{ y = 240, z = 10, bend = 55, width = 75, a = Color3.fromRGB(100, 250, 160), b = Color3.fromRGB(90, 130, 250) },
	{ y = 222, z = 60, bend = -60, width = 60, a = Color3.fromRGB(200, 110, 240), b = Color3.fromRGB(80, 220, 200) },
	{ y = 205, z = 105, bend = 65, width = 65, a = Color3.fromRGB(80, 235, 190), b = Color3.fromRGB(120, 110, 250) },
}

local player = Players.LocalPlayer
local folder: Folder? = nil
local rockets = 0

local function anchor(name: string, position: Vector3, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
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

local function build(): Folder
	local created = Instance.new("Folder")
	created.Name = "NewYearSky" -- local à ce client
	for index, ribbon in AURORAS do
		local part = anchor("Aurora" .. index, Vector3.new(0, ribbon.y, ribbon.z), Vector3.one, created)
		local left, right = Instance.new("Attachment"), Instance.new("Attachment")
		left.Position = Vector3.new(-210, 0, 0)
		right.Position = Vector3.new(210, 0, 0)
		left.Orientation = Vector3.new(0, 0, 0)
		left.Parent = part
		right.Parent = part
		local beam = Instance.new("Beam")
		beam.Attachment0 = left
		beam.Attachment1 = right
		beam.CurveSize0 = ribbon.bend
		beam.CurveSize1 = -ribbon.bend
		beam.Width0 = ribbon.width
		beam.Width1 = ribbon.width
		beam.Segments = 16
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Texture = RelicModels.auraImage -- halo doux étiré : bords fondus
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.Color = ColorSequence.new(ribbon.a, ribbon.b)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.6),
			NumberSequenceKeypoint.new(0.7, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = part
		-- Ondulation lente.
		TweenService:Create(
			beam,
			TweenInfo.new(9 + index * 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CurveSize0 = -ribbon.bend, CurveSize1 = ribbon.bend, Width0 = ribbon.width * 1.5 }
		):Play()
	end
	local cloud = anchor("Snow", Vector3.new(0, 112, 0), Vector3.new(170, 1, 170), created)
	local snow = Instance.new("ParticleEmitter")
	snow.Texture = RelicModels.auraImage -- flocon rond et doux
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate = 45
	snow.Lifetime = NumberRange.new(13, 16)
	snow.Speed = NumberRange.new(6, 8)
	snow.SpreadAngle = Vector2.new(14, 14)
	snow.Size = NumberSequence.new(0.8)
	snow.Color = ColorSequence.new(Color3.fromRGB(235, 243, 255))
	snow.LightEmission = 0.6
	snow.LightInfluence = 0
	snow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	snow.Parent = cloud
	created.Parent = Workspace
	return created
end

local function burst(position: Vector3, color: Color3, big: boolean, parent: Instance)
	local part = anchor("Burst", position, Vector3.one, parent)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(color)
	sparks.LightEmission = 0.35 -- plus haut, la couleur vire au blanc
	sparks.LightInfluence = 0
	sparks.Lifetime = NumberRange.new(BURST_LIFE * 0.65, BURST_LIFE)
	sparks.Speed = NumberRange.new(if big then 62 else 36, if big then 74 else 44)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 1.6
	sparks.Acceleration = Vector3.new(0, -9, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if big then 6 else 4),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = part
	sparks:Emit(if big then 90 else 45)
	task.delay(BURST_LIFE + 0.2, function()
		part:Destroy()
	end)
end

-- Une fusée monte puis éclate. `big` : bouquet de minuit, plus près et avec le son.
local function launch(big: boolean)
	local parent = folder
	if parent == nil or rockets >= MAX_ROCKETS then
		return
	end
	rockets += 1
	local angle = math.random() * math.pi * 2
	local radius = if big then 15 + math.random() * 65 else 70 + math.random() * 60
	local top = Vector3.new(math.cos(angle) * radius, 150 + math.random() * 55, math.sin(angle) * radius)
	local color = COLORS[math.random(1, #COLORS)]
	local rocket = anchor("Rocket", top - Vector3.new(0, 75, 0), Vector3.new(1, 3, 1), parent)
	rocket.Transparency = 0
	rocket.Material = Enum.Material.Neon
	rocket.Color = color

	local tween = TweenService:Create(
		rocket,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = top }
	)
	tween.Completed:Once(function()
		rockets -= 1
		rocket:Destroy()
		if folder == parent then
			burst(top, color, big, parent)
			if big then
				BaseUI.play("impact")
			end
		end
	end)
	tween:Play()
end

local function visible(now: number): boolean
	return NewYearRules.isOn(now) and player:GetAttribute("ExpeditionState") ~= "inExpedition"
end

function NewYearView.start()
	task.spawn(function()
		while true do
			local now = EventClock.now()
			MeteorView.refresh() -- la coupole suit l'heure de l'event
			local wait = 1
			if visible(now) then
				if folder == nil then
					folder = build()
				end
				local show = NewYearRules.showAt(now)
				if show == nil then
					launch(false)
					wait = 5 + math.random() * 4
					-- Ne jamais dormir par-dessus minuit.
					local nextShow = NewYearRules.nextShow(now, 15)
					if nextShow ~= nil then
						wait = math.clamp(nextShow - now, 0.1, wait)
					end
				else
					launch(true)
					wait = if now - show < NewYear.finaleSeconds then 0.35 else 1.3
				end
			elseif folder ~= nil then
				folder:Destroy()
				folder = nil
			end
			task.wait(wait)
		end
	end)
end

return NewYearView
