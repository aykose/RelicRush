--!strict

-- Habillage de la « Pluie de météorites » : pendant l'événement, la COUPOLE de la Rotonde s'efface et laisse voir un CIEL ÉTOILÉ de nuit, avec des aurores colorées, des étoiles qui scintillent et une
-- pluie de météorites. C'est de l'AFFICHAGE purement local, aucun effet sur le jeu (le x3 de chance est appliqué par le serveur) : il lit l'attribut de Workspace « ServerEvent » écrit par le serveur
-- (EventService). Rien n'est créé hors de l'événement.
--   * le dôme (pièces de Workspace.Rotunda.Shell et DomeBacking au-dessus du mur, y >= DOME_Y) devient invisible POUR CE JOUEUR (LocalTransparencyModifier) et ses lumières s'éteignent ;
--   * l'éclairage passe en nuit en douceur (ClockTime, ambiance bleutée, étoiles du ciel de Roblox, moins de brume) puis revient à l'identique à la fin ;
--   * pendant une expédition le ciel est suspendu (LightingMood gère l'ambiance sombre des labyrinthes) et revient ensuite si l'événement dure encore ;
--   * léger pour les téléphones : peu d'émetteurs de particules à faible débit, au plus MAX_ACTIVE météorites (une pièce lumineuse + une traînée), détruites en fin de course.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local LightingMood = require(script.Parent.LightingMood)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local StyleCView = require(script.Parent.StyleCView)

local MeteorView = {}

local EVENT_ID = "meteorShower"
local DOME_Y = 121 -- au-dessus : le dôme (le mur de la Rotonde monte jusqu'à environ 120)
local MAX_ACTIVE = 9
local MIN_DELAY, MAX_DELAY = 0.3, 0.8 -- secondes entre deux météorites
local HEIGHT_MIN, HEIGHT_MAX = 135, 215 -- dans le ciel ouvert, au-dessus du mur
local COLORS = {
	Color3.fromRGB(150, 210, 255),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(210, 170, 255),
	Color3.fromRGB(255, 220, 150),
}
local FADE = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local DOME_FADE = TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local NIGHT = {
	ClockTime = 0,
	Brightness = 1.5,
	Ambient = Color3.fromRGB(92, 104, 176),
	OutdoorAmbient = Color3.fromRGB(84, 98, 168),
	ExposureCompensation = 0.3,
}

local AURORAS = {
	{ y = 205, z = -95, bend = 60, width = 70, a = Color3.fromRGB(70, 240, 170), b = Color3.fromRGB(60, 170, 240) },
	{ y = 225, z = -45, bend = -70, width = 60, a = Color3.fromRGB(80, 220, 220), b = Color3.fromRGB(150, 100, 240) },
	{ y = 240, z = 10, bend = 55, width = 75, a = Color3.fromRGB(100, 250, 160), b = Color3.fromRGB(90, 130, 250) },
	{ y = 222, z = 60, bend = -60, width = 60, a = Color3.fromRGB(200, 110, 240), b = Color3.fromRGB(80, 220, 200) },
	{ y = 205, z = 105, bend = 65, width = 65, a = Color3.fromRGB(80, 235, 190), b = Color3.fromRGB(120, 110, 250) },
}

local player = Players.LocalPlayer

local mode = "off" -- "off" | "on" | "suspended" (suspendu pendant une expédition)
local running = false
local active = 0
local folder: Folder? = nil
local restLighting: { [string]: any }? = nil
local restAtmosphere: { [string]: any } = {}
local restStars: number? = nil
local hiddenParts: { BasePart } = {}
local disabledLights: { Light } = {}

local function meteorsOn(): boolean
	return Workspace:GetAttribute("ServerEvent") == EVENT_ID
end

-- Le ciel est ouvert pendant la pluie de météorites, et tout le temps pendant l'event du Nouvel An (NewYearView ajoute le reste).
local function eventActive(): boolean
	return meteorsOn() or NewYearRules.skyOn(EventClock.now())
end

local function inExpedition(): boolean
	return player:GetAttribute("ExpeditionState") == "inExpedition"
end

local function container(): Folder
	local existing = folder
	if existing ~= nil and existing.Parent ~= nil then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "EventSkyVisuals" -- local à ce client, jamais répliqué
	created.Parent = Workspace
	folder = created
	return created
end

-- La coupole se dissout ou réapparaît en fondu. 0 = fermée, 1 = ouverte.
local domeOpen = Instance.new("NumberValue")
domeOpen.Changed:Connect(function(value)
	for _, part in hiddenParts do
		part.LocalTransparencyModifier = value
	end
end)

local function hideDome()
	if #hiddenParts == 0 then -- sinon : encore en train de se refermer, on la rouvre
		hiddenParts = StyleCView.domeParts()
		local rotunda = Workspace:FindFirstChild("Rotunda")
		for _, name in { "Shell", "DomeBacking" } do
			local group = rotunda and rotunda:FindFirstChild(name)
			for _, item in if group ~= nil then group:GetDescendants() else {} do
				local holder = if item:IsA("Light") then item.Parent else item
				if holder == nil or not holder:IsA("BasePart") or holder.Position.Y < DOME_Y then
					continue
				end
				if item:IsA("Light") then
					if item.Enabled then
						item.Enabled = false
						table.insert(disabledLights, item)
					end
				elseif holder.LocalTransparencyModifier < 1 then -- déjà cachée par StyleCView : ne pas la faire réapparaître après
					table.insert(hiddenParts, holder)
				end
			end
		end
	end
	TweenService:Create(domeOpen, DOME_FADE, { Value = 1 }):Play()
end

local function showDome()
	local tween = TweenService:Create(domeOpen, DOME_FADE, { Value = 0 })
	tween.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then
			return
		end
		hiddenParts = {}
		for _, light in disabledLights do
			light.Enabled = true
		end
		disabledLights = {}
	end)
	tween:Play()
end

-- Aurores (rubans doux et colorés qui ondulent) et étoiles qui scintillent, posées en hauteur au-dessus de la place.
local function buildSky()
	local parent = container()
	local function anchor(name: string, position: Vector3, size: number): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(size, size, size)
		part.Position = position
		part.Parent = parent
		return part
	end
	for index, ribbon in AURORAS do
		local part = anchor("Aurora" .. index, Vector3.new(0, ribbon.y, ribbon.z), 1)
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
		beam.Width0 = ribbon.width * 1.5
		beam.Width1 = ribbon.width * 1.5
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
			NumberSequenceKeypoint.new(0.3, 0.3),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = part
		-- Ondulation lente.
		TweenService:Create(
			beam,
			TweenInfo.new(9 + index * 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CurveSize0 = -ribbon.bend, CurveSize1 = ribbon.bend, Width0 = ribbon.width * 2.2 }
		):Play()
	end
	-- Étoiles qui scintillent : des étincelles sur une grande sphère centrée sur la place (la moitié sous le sol ne se voit pas).
	local sphere = anchor("Twinkle", Vector3.new(0, 0, 0), 520)
	local twinkle = Instance.new("ParticleEmitter")
	twinkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	twinkle.Shape = Enum.ParticleEmitterShape.Sphere
	twinkle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	twinkle.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	twinkle.LightEmission = 1
	twinkle.LightInfluence = 0
	twinkle.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 210, 255))
	twinkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 3.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	twinkle.Transparency = NumberSequence.new(0)
	twinkle.Lifetime = NumberRange.new(3, 8)
	twinkle.Speed = NumberRange.new(0, 0)
	twinkle.Rate = 70
	twinkle.Rotation = NumberRange.new(0, 360)
	twinkle.Parent = sphere
end

local function launch()
	if active >= MAX_ACTIVE then
		return
	end
	active += 1
	local angle = math.random() * math.pi * 2
	local radius = 20 + math.random() * 130
	local start = Vector3.new(
		math.cos(angle) * radius,
		HEIGHT_MIN + math.random() * (HEIGHT_MAX - HEIGHT_MIN),
		math.sin(angle) * radius
	)
	-- Trajectoire : tangente au cercle et descendante (elle reste au-dessus de la place).
	local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * (if math.random() < 0.5 then 1 else -1)
	local direction = (tangent + Vector3.new(0, -0.55, 0)).Unit
	local finish = start + direction * (110 + math.random() * 60)
	local color = COLORS[math.random(1, #COLORS)]

	local meteor = Instance.new("Part")
	meteor.Name = "Meteor"
	meteor.Shape = Enum.PartType.Ball
	meteor.Size = Vector3.new(3.4, 3.4, 3.4)
	meteor.Material = Enum.Material.Neon
	meteor.Color = color
	meteor.Anchored = true
	meteor.CanCollide = false
	meteor.CanQuery = false
	meteor.CanTouch = false
	meteor.CastShadow = false
	meteor.CFrame = CFrame.new(start)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1.7, 0)
	top.Parent = meteor
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1.7, 0)
	bottom.Parent = meteor
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(color, Color3.fromRGB(120, 140, 255))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 1.1
	trail.LightEmission = 1
	trail.MinLength = 0
	trail.Parent = meteor
	meteor.Parent = container()

	local duration = 1.5 + math.random() * 1.1
	local tween = TweenService:Create(
		meteor,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = CFrame.new(finish) }
	)
	tween.Completed:Once(function()
		active -= 1
		meteor:Destroy()
	end)
	tween:Play()
end

local function meteorLoop()
	if running or not meteorsOn() or #hiddenParts == 0 then
		return
	end
	running = true
	task.spawn(function()
		while mode == "on" and meteorsOn() do
			launch()
			task.wait(MIN_DELAY + math.random() * (MAX_DELAY - MIN_DELAY))
		end
		running = false
	end)
end

-- Passe la scène de jour à la nuit étoilée.
local function turnOn()
	if mode == "on" then
		return
	end
	mode = "on"
	if restLighting == nil then
		local saved: { [string]: any } = {}
		for property in NIGHT do
			saved[property] = (Lighting :: any)[property]
		end
		restLighting = saved
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere ~= nil then
			restAtmosphere = { Density = atmosphere.Density, Haze = atmosphere.Haze, Glare = atmosphere.Glare }
		end
		local sky = Lighting:FindFirstChildOfClass("Sky")
		if sky ~= nil then
			restStars = sky.StarCount
		end
	end
	TweenService:Create(Lighting, FADE, NIGHT):Play()
	LightingMood.setDaylight(false)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere ~= nil then
		TweenService:Create(atmosphere, FADE, { Density = 0.08, Haze = 0, Glare = 0 }):Play()
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky ~= nil then
		sky.StarCount = 5000
		sky.CelestialBodiesShown = true
	end
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("SunRaysEffect") then
			effect.Enabled = false
		end
	end
	if folder == nil then
		buildSky()
	end
	-- La nuit tombe d'abord : sinon l'image des reflets (Look.sky) se voit 2 s à la place du ciel.
	task.delay(FADE.Time, function()
		if mode == "on" then
			hideDome()
			meteorLoop()
		end
	end)
end

-- Retire le ciel. `restoreLighting` : la coupole se referme d'abord, puis le jour revient (pas pendant une expédition : LightingMood s'en charge).
local function turnOff(restoreLighting: boolean, newMode: string)
	mode = newMode
	showDome()
	local function clear()
		LightingMood.setDaylight(true)
		if folder ~= nil then
			folder:Destroy()
			folder = nil
		end
		active = 0
		if restoreLighting then
			local saved = restLighting
			if saved ~= nil then
				TweenService:Create(Lighting, FADE, saved):Play()
			end
			local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
			if atmosphere ~= nil and restAtmosphere.Density ~= nil then
				TweenService:Create(atmosphere, FADE, restAtmosphere):Play()
			end
			local sky = Lighting:FindFirstChildOfClass("Sky")
			if sky ~= nil and restStars ~= nil then
				sky.StarCount = restStars
			end
			for _, effect in Lighting:GetChildren() do
				if effect:IsA("SunRaysEffect") then
					effect.Enabled = true
				end
			end
		end
		if newMode == "off" then
			restLighting = nil
			restAtmosphere = {}
			restStars = nil
		end
	end
	if not restoreLighting then
		clear()
		return
	end
	task.delay(DOME_FADE.Time + 0.1, function()
		if mode == newMode then -- un autre ciel a pu commencer entre-temps
			clear()
		elseif mode == "suspended" then -- parti en Fouille pendant le fondu
			restoreLighting = false
			clear()
		end
	end)
end

-- Décide de l'état selon l'événement en cours et la présence du joueur en expédition.
local function sync()
	-- Arrivé pendant l'événement : la coupole se pose après (jusqu'à 25 s) et refermerait le ciel.
	if not StyleCView.domePlaced then
		return
	end
	if eventActive() then
		if inExpedition() then
			if mode == "on" then
				turnOff(false, "suspended")
			elseif mode == "off" then
				mode = "suspended"
			end
		elseif mode ~= "on" then
			if mode == "suspended" then
				-- Au retour d'une expédition, LightingMood remet le jour en 1,6 s : on attend avant de refaire la nuit.
				task.delay(2.2, function()
					if eventActive() and not inExpedition() and mode == "suspended" then
						turnOn()
					end
				end)
			else
				turnOn()
			end
		end
		if mode == "on" then
			meteorLoop() -- la pluie peut commencer alors que le ciel est déjà ouvert
		end
	elseif mode == "on" then
		turnOff(true, "off")
	elseif mode == "suspended" then
		turnOff(false, "off")
	end
end

function MeteorView.isOpen(): boolean
	return mode == "on"
end

-- L'event du Nouvel An commence et finit à l'heure, sans attribut : NewYearView redemande l'état.
function MeteorView.refresh()
	sync()
end

function MeteorView.start()
	Workspace:GetAttributeChangedSignal("ServerEvent"):Connect(sync)
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(sync)
	task.spawn(function()
		while not StyleCView.domePlaced do
			task.wait(0.5)
		end
		sync()
	end)
end

return MeteorView
