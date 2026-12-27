--!strict

-- Coups des Fouilles rendus visibles (2026-12-23) : geste avec la pioche (PickaxeView), puis au contact flash et recul de l'ennemi (EnemyView),
-- étincelles, chiffre des dégâts, son ; pour le pouvoir, un anneau doré qui grandit jusqu'à la VRAIE portée. Le serveur a déjà tout décidé et
-- appliqué : le message CombatHit ne sert qu'à l'affichage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BaseUI = require(script.Parent.BaseUI)
local EnemyView = require(script.Parent.EnemyView)
local PickaxeView = require(script.Parent.PickaxeView)

local CombatFx = {}

local GOLD = Color3.fromRGB(255, 206, 70)
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(20, 14, 34)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local NUMBER_TIME = 0.9 -- s
local RING_TIME = 0.6 -- s

local localPlayer = Players.LocalPlayer
local anchor: Part -- support invisible des effets, fixe à l'origine du monde

local function sparks(position: Vector3, color: Color3, count: number)
	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = anchor
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK
	emitter.Color = ColorSequence.new(WHITE, color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(0.7, 0)
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 5
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = attachment
	emitter:Emit(count)
	task.delay(0.8, attachment.Destroy, attachment)
end

local function number(position: Vector3, amount: number, color: Color3, big: boolean)
	local attachment = Instance.new("Attachment")
	attachment.Position = position + Vector3.new(math.random() * 1.6 - 0.8, 0, math.random() * 1.6 - 0.8)
	attachment.Parent = anchor
	local gui = Instance.new("BillboardGui")
	gui.Name = "HitNumber"
	gui.Size = UDim2.fromOffset(140, 60)
	gui.AlwaysOnTop = false -- dans le décor : visible aussi dans les captures vidéo
	gui.LightInfluence = 0
	gui.StudsOffset = Vector3.new(0, 0, 2) -- vers la caméra : pas caché par l'ennemi
	gui.MaxDistance = 90
	gui.Adornee = attachment
	gui.Parent = attachment
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.TextSize = if big then 46 else 34
	label.TextColor3 = color
	label.Text = tostring(math.floor(amount + 0.5))
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = NIGHT
	stroke.Thickness = 3
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = label
	TweenService:Create(scale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	TweenService:Create(
		gui,
		TweenInfo.new(NUMBER_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffset = Vector3.new(0, 2.6, 2) }
	):Play()
	local fade = TweenInfo.new(0.22, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, NUMBER_TIME - 0.22)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	task.delay(NUMBER_TIME + 0.05, attachment.Destroy, attachment)
end

-- Anneau posé au sol : bord net à la portée réelle du pouvoir.
local function ring(position: Vector3, radius: number)
	local shape = Instance.new("CylinderHandleAdornment")
	shape.Name = "PowerRing"
	shape.Adornee = anchor
	shape.CFrame = CFrame.new(position) * CFrame.Angles(math.pi / 2, 0, 0)
	shape.Height = 0.25
	shape.Radius = 1.5
	shape.InnerRadius = 0.2
	shape.Color3 = GOLD
	shape.Transparency = 0.1
	shape.Parent = anchor
	local info = TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(shape, info, { Radius = radius, InnerRadius = radius - 0.7 }):Play()
	TweenService:Create(
		shape,
		TweenInfo.new(0.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, RING_TIME - 0.1),
		{ Transparency = 1 }
	):Play()
	task.delay(RING_TIME + 0.15, shape.Destroy, shape)
end

-- Sol sous le personnage (hauteur des pieds), sans lancer de rayon.
local function feet(character: Model, root: BasePart): Vector3
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hip = if humanoid ~= nil then humanoid.HipHeight else 2
	return root.Position - Vector3.new(0, hip + root.Size.Y / 2 - 0.2, 0)
end

local function onHit(userId: any, kind: any, level: any, hits: any)
	if type(userId) ~= "number" or type(level) ~= "number" or type(hits) ~= "table" then
		return
	end
	local attacker = Players:GetPlayerByUserId(userId)
	local character = attacker and attacker.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if attacker == nil or character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local power = kind == "power"
	local mine = attacker == localPlayer
	local delay = PickaxeView.attack(attacker, level, if power then "power" else "swing")
	if mine then
		task.delay(delay * 0.5, BaseUI.play, "slash") -- quand la pioche part, après l'élan
	end
	if power then
		task.delay(delay, function()
			if root.Parent ~= nil then
				local ground = feet(character, root)
				ring(ground, Combat.Powers[1].radius)
				sparks(ground + root.CFrame.LookVector * 2.5, GOLD, 14)
			end
		end)
	end
	if mine and (power or #hits > 0) then
		task.delay(delay, BaseUI.play, "impact")
	end
	for _, hit in hits do
		EnemyView.hurt(hit.id, root.Position, delay, function(position, height)
			sparks(position, if power then GOLD else WHITE, if power then 6 else 9)
			number(position + Vector3.new(0, height / 2 + 0.6, 0), hit.amount, if power then GOLD else WHITE, power)
		end)
	end
end

function CombatFx.start()
	anchor = Instance.new("Part")
	anchor.Name = "CombatFx" -- local à ce client
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.identity
	anchor.Parent = Workspace
	Remotes.get(Remotes.Names.CombatHit).OnClientEvent:Connect(onHit)
	Remotes.get(Remotes.Names.DodgeStart).OnClientEvent:Connect(function(x: any, z: any)
		if type(x) == "number" and type(z) == "number" and x == x and z == z then
			PickaxeView.dodge(Vector3.new(x, 0, z))
		end
	end)
end

return CombatFx
