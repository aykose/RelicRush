--!strict

-- Habillage de la « Pluie de météorites » : pendant l'événement, des étoiles filantes traversent la voûte de la place centrale (la Rotonde). C'est de l'AFFICHAGE purement local : il lit l'attribut
-- de Workspace « ServerEvent » écrit par le serveur (EventService) et ne change rien au jeu (le x3 de chance est appliqué par le serveur). Léger pour les téléphones : au plus MAX_ACTIVE météorites
-- à la fois, chacune une seule pièce lumineuse avec une traînée, détruite en fin de course ; rien n'est créé hors de l'événement.

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local MeteorView = {}

local EVENT_ID = "meteorShower"
local CENTER = Vector3.new(0, 0, 0) -- centre de la place (le Portail des Fouilles)
local MAX_ACTIVE = 10
local MIN_DELAY, MAX_DELAY = 0.22, 0.6 -- secondes entre deux météorites
local HEIGHT_MIN, HEIGHT_MAX = 38, 88 -- devant les murs rouges, SOUS la voûte lumineuse (la voûte et le lustre, vers 110 à 134, noieraient les étoiles)
local COLORS = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 150, 255) }

local active = 0
local running = false
local folder: Folder? = nil

local function container(): Folder
	local existing = folder
	if existing ~= nil and existing.Parent ~= nil then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "MeteorVisuals" -- local à ce client, jamais répliqué
	created.Parent = Workspace
	folder = created
	return created
end

local function launch()
	if active >= MAX_ACTIVE then
		return
	end
	active += 1
	local angle = math.random() * math.pi * 2
	local radius = 25 + math.random() * 75
	local start = CENTER
		+ Vector3.new(
			math.cos(angle) * radius,
			HEIGHT_MIN + math.random() * (HEIGHT_MAX - HEIGHT_MIN),
			math.sin(angle) * radius
		)
	-- Trajectoire : tangente au cercle (elle reste dans la voûte) et descendante.
	local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * (if math.random() < 0.5 then 1 else -1)
	local direction = (tangent + Vector3.new(0, -0.45, 0)).Unit
	local finish = start + direction * (55 + math.random() * 35)
	local color = COLORS[math.random(1, #COLORS)]

	local meteor = Instance.new("Part")
	meteor.Name = "Meteor"
	meteor.Shape = Enum.PartType.Ball
	meteor.Size = Vector3.new(3, 3, 3)
	meteor.Material = Enum.Material.Neon
	meteor.Color = color
	meteor.Anchored = true
	meteor.CanCollide = false
	meteor.CanQuery = false
	meteor.CanTouch = false
	meteor.CastShadow = false
	meteor.CFrame = CFrame.new(start)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1.5, 0)
	top.Parent = meteor
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1.5, 0)
	bottom.Parent = meteor
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.9
	trail.LightEmission = 1
	trail.MinLength = 0
	trail.Parent = meteor
	meteor.Parent = container()

	local duration = 1.6 + math.random() * 1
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

local function loop()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while Workspace:GetAttribute("ServerEvent") == EVENT_ID do
			launch()
			task.wait(MIN_DELAY + math.random() * (MAX_DELAY - MIN_DELAY))
		end
		running = false
	end)
end

function MeteorView.start()
	Workspace:GetAttributeChangedSignal("ServerEvent"):Connect(function()
		if Workspace:GetAttribute("ServerEvent") == EVENT_ID then
			loop()
		end
	end)
	if Workspace:GetAttribute("ServerEvent") == EVENT_ID then
		loop()
	end
end

return MeteorView
