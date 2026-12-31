--!strict

-- Ciel de l'event du Nouvel An (Config/NewYear) : la coupole reste ouverte sur la nuit (MeteorView), avec des aurores, une neige légère et des
-- feux d'artifice au loin. À minuit : grand bouquet, puis tirs réguliers. Purement local, rien pendant une Fouille.
-- Léger pour les téléphones : 5 rubans, un émetteur de neige, au plus MAX_ROCKETS fusées à la fois.
-- À minuit, les fusées partent du Gouffre et d'autres tombent du ciel dans le Grand Hall (panneau géant et explosion : NewYearShow).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local MeteorView = require(script.Parent.MeteorView)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local NewYearShow = require(script.Parent.NewYearShow)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local NewYearView = {}

local MAX_ROCKETS = 22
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

-- Éclat d'une fusée. `size` : 1 = au loin, 1.7 = bouquet de minuit, 0.9 = dans le Grand Hall. Trois formes : boule, deux couleurs, pluie d'or.
local function burst(position: Vector3, color: Color3, size: number, parent: Instance)
	local part = anchor("Burst", position, Vector3.one, parent)
	local shape = if size > 1 then math.random(1, 3) else 1
	local life = if shape == 3 then BURST_LIFE * 1.5 else BURST_LIFE
	local function sparks(tint: Color3, speed: number, count: number)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(tint)
		emitter.LightEmission = 0.35 -- plus haut, la couleur vire au blanc
		emitter.LightInfluence = 0
		emitter.Lifetime = NumberRange.new(life * 0.65, life)
		emitter.Speed = NumberRange.new(speed, speed * 1.2)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 1.6
		emitter.Acceleration = Vector3.new(0, if shape == 3 then -20 else -9, 0)
		emitter.Size = NumberSequence.new(4 * size, 0)
		emitter.Parent = part
		emitter:Emit(count)
	end
	local count = if size > 1 then 80 else 45
	if shape == 2 then
		sparks(color, 44 * size, count // 2)
		sparks(COLORS[math.random(1, #COLORS)], 22 * size, count // 2)
	else
		sparks(if shape == 3 then COLORS[1] else color, 38 * size, count)
	end
	if size ~= 1 then
		-- Cœur de lumière très bref.
		local glow = Instance.new("ParticleEmitter")
		glow.Enabled = false
		glow.Texture = RelicModels.auraImage
		glow.Color = ColorSequence.new(color)
		glow.LightEmission = 1
		glow.LightInfluence = 0
		glow.Lifetime = NumberRange.new(0.35)
		glow.Speed = NumberRange.new(0)
		glow.Size = NumberSequence.new(20 * size, 55 * size)
		glow.Transparency = NumberSequence.new(0.35, 1)
		glow.Parent = part
		glow:Emit(1)
	end
	if size < 1 then
		-- Le Grand Hall s'éclaire de la couleur de la fusée.
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 55
		light.Brightness = 5
		light.Parent = part
		TweenService:Create(light, TweenInfo.new(0.9), { Brightness = 0 }):Play()
	end
	task.delay(life + 0.2, function()
		part:Destroy()
	end)
end

-- Une fusée va de `from` à `to` avec une traînée, puis éclate.
local function fly(from: Vector3, to: Vector3, seconds: number, size: number)
	local parent = folder
	if parent == nil or rockets >= MAX_ROCKETS then
		return
	end
	rockets += 1
	local color = COLORS[math.random(1, #COLORS)]
	local rocket = anchor("Rocket", from, Vector3.new(1, 3, 1), parent)
	rocket.Transparency = 0
	rocket.Material = Enum.Material.Neon
	rocket.Color = color
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0.6, 0, 0)
	bottom.Position = Vector3.new(-0.6, 0, 0)
	top.Parent = rocket
	bottom.Parent = rocket
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Lifetime = 0.5
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = rocket

	local tween = TweenService:Create(rocket, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = to,
	})
	tween.Completed:Once(function()
		rockets = math.max(0, rockets - 1)
		rocket:Destroy()
		if folder == parent then
			burst(to, color, size, parent)
		end
	end)
	tween:Play()
end

-- Téléphone et tablette : moitié moins de fusées pendant le bouquet.
local function onPhone(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function around(minimum: number, maximum: number, y: number): Vector3
	local angle = math.random() * math.pi * 2
	local radius = minimum + math.random() * (maximum - minimum)
	return Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius)
end

-- Au loin, pendant tout l'event.
local function launchFar()
	local to = around(70, 130, 150 + math.random() * 55)
	fly(to - Vector3.new(0, 75, 0), to, 1.1, 1)
end

-- Minuit : la fusée part du Gouffre et éclate dans le ciel ouvert.
local function launchBig()
	fly(around(0, 18, -10), around(10, 85, 115 + math.random() * 75), 1, 1.8)
end

-- Minuit : une fusée tombe du ciel et éclate dans le Grand Hall, toujours au-dessus des têtes.
local function launchInside()
	fly(around(5, 35, 185), around(28, 88, 30 + math.random() * 30), 0.9, 0.9)
end

-- Bruit du feu d'artifice : un seul enregistrement en boucle, dont le volume suit le spectacle. `level` : part du volume réglé (0 = silence).
local bedLevel = 0
local function setBed(level: number)
	if level == bedLevel then
		return
	end
	bedLevel = level
	local bed = BaseUI.loadSound("fireworks")
	if bed == nil then
		return
	end
	bed.Looped = true
	if not bed.IsPlaying then
		bed.Volume = 0
		bed:Play()
	end
	local fade =
		TweenService:Create(bed, TweenInfo.new(2, Enum.EasingStyle.Sine), { Volume = Sounds.Volume.fireworks * level })
	fade.Completed:Once(function()
		if bedLevel == 0 then
			bed:Stop()
		end
	end)
	fade:Play()
end

local function visible(now: number): boolean
	return NewYearRules.skyOn(now) and player:GetAttribute("ExpeditionState") ~= "inExpedition"
end

function NewYearView.start()
	local exploded = 0
	task.spawn(function()
		while true do
			local now = EventClock.now()
			MeteorView.refresh() -- la coupole suit l'heure de l'event
			local wait = 1
			if visible(now) then
				if folder == nil then
					folder = build()
				end
				-- « Revoir le film » : le premier plan se tourne toujours sous le bouquet.
				local show = NewYearRules.showAt(now)
					or (if player:GetAttribute("Film") == "hall" then now - 20 else nil)
				if show == nil or player:GetAttribute("Film") == "stage" then
					setBed(0)
				else
					setBed(if now - show < NewYear.finaleSeconds then 1 else 0.35)
				end
				if show == nil then
					exploded = 0
					launchFar()
					wait = 5 + math.random() * 4
					-- Ne jamais dormir par-dessus minuit.
					local nextShow = NewYearRules.nextShow(now, 15)
					if nextShow ~= nil then
						wait = math.clamp(nextShow - now, 0.1, wait)
					end
				elseif player:GetAttribute("Film") ~= "stage" then -- le film est tourné ailleurs : ni fusées ni bruit
					local finale = now - show < NewYear.finaleSeconds
					if exploded ~= show then
						exploded = show
						if now - show < 5 then -- pas pour celui qui arrive au milieu
							NewYearShow.explode()
							for _ = 1, 6 do
								launchBig()
							end
						end
					end
					launchBig()
					if finale and not onPhone() then
						launchBig()
					end
					if math.random() < (if finale then 0.6 else 0.35) then
						launchInside()
					end
					wait = if finale then 0.35 else 1.3
				end
			elseif folder ~= nil then
				setBed(0)
				folder:Destroy()
				folder = nil
				rockets = 0
			end
			task.wait(wait)
		end
	end)
end

return NewYearView
