--!strict

-- AUTEL DES AILES (demande du propriétaire, 2026-12-22 : « trop de boutons ») : un petit autel au bord du Gouffre remplace le bouton
-- « Aile : … » du HUD. Son invite ouvre la fenêtre de choix (PitWingUI) ; l'objet qui flotte dessus et son étiquette montrent l'Aile
-- ACTUELLE du joueur. Tout est local : chacun voit son propre choix, et le serveur revalide le changement (PitService.handleWing).
-- Place et emblèmes : Config/Pit.WingAltar. Caché tant qu'une seule Aile est débloquée (rien à choisir).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local PitDecorView = require(script.Parent.PitDecorView)
local PitWingUI = require(script.Parent.PitWingUI)

local C = BaseUI.Colors
local player = Players.LocalPlayer

local PitAltarView = {}

local SPIN = math.rad(35) -- radians par seconde
local SPIN_RANGE = 120 -- studs : au-delà, l'emblème ne tourne plus (rien à voir)

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

-- Modèle 3D d'une relique du jeu, à la taille de l'emblème (nil si le maillage ne charge pas : l'autel marche quand même).
local function relicEmblem(itemId: string): MeshPart?
	local def = RelicModels.get(itemId)
	local base = if def ~= nil then PitDecorView.template(def.mesh) else nil
	if def == nil or base == nil then
		return nil
	end
	local part = base:Clone()
	part.Name = "WingEmblem"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TextureID = def.texture or ""
	part.Size = def.size * Pit.WingAltar.emblemStuds
	return part
end

-- Petit autel de marbre et d'or, dans le style des socles de statues de la plaza : deux marches, un corps avec une plaque, un plateau.
-- Rend le modèle, son corps (porte les points d'attache) et la hauteur du plateau par rapport au centre du corps.
local MARBLE = Color3.fromRGB(236, 226, 204)
local GOLD = Color3.fromRGB(217, 162, 74)
local EMERALD = Color3.fromRGB(24, 74, 58) -- le vert des marbres de la Rotonde
local function buildAltar(ground: CFrame): (Model, Part, number)
	local model = Instance.new("Model")
	model.Name = "WingAltar"
	local function block(name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false -- comme tout le décor du bord : jamais d'obstacle dans ce passage étroit
		part.CanQuery = false
		part.CanTouch = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = size
		part.CFrame = ground * CFrame.new(offset)
		part.Color = color
		part.Material = material
		part.Parent = model
		return part
	end
	block("StepLow", Vector3.new(4, 0.45, 4), Vector3.new(0, 0.22, 0), EMERALD, Enum.Material.Marble)
	block("StepHigh", Vector3.new(3.3, 0.45, 3.3), Vector3.new(0, 0.67, 0), GOLD, Enum.Material.Metal)
	local body = block("Body", Vector3.new(2.3, 1.9, 2.3), Vector3.new(0, 1.85, 0), MARBLE, Enum.Material.Marble)
	for _, turn in { 0, 90 } do
		local plaque =
			block("Plaque", Vector3.new(1.4, 1.1, 2.42), Vector3.new(0, 1.85, 0), EMERALD, Enum.Material.Marble)
		plaque.CFrame *= CFrame.Angles(0, math.rad(turn), 0)
	end
	block("Neck", Vector3.new(2.6, 0.25, 2.6), Vector3.new(0, 2.9, 0), GOLD, Enum.Material.Metal)
	block("Top", Vector3.new(3.1, 0.4, 3.1), Vector3.new(0, 3.2, 0), MARBLE, Enum.Material.Marble)
	block("TopRim", Vector3.new(3.3, 0.16, 3.3), Vector3.new(0, 3.12, 0), GOLD, Enum.Material.Metal)
	model.PrimaryPart = body
	return model, body, 3.4 - 1.85
end

local function buildLabel(anchor: Attachment): TextLabel
	local board = Instance.new("BillboardGui")
	board.Name = "WingBoard"
	board.Size = UDim2.fromScale(5.6, 1.2)
	board.MaxDistance = 90
	board.LightInfluence = 0
	board.AlwaysOnTop = false
	board.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = C.NIGHT
	label.BackgroundTransparency = 0.1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = C.TEXT
	label.TextScaled = true
	label.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.GOLD
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.14, 0)
	padding.PaddingBottom = UDim.new(0.14, 0)
	padding.Parent = label
	return label
end

local function setup()
	local marker = Workspace:WaitForChild("PitOrigin", 30)
	local origin = if marker ~= nil and marker:IsA("BasePart") then marker.Position else Vector3.zero
	local config = Pit.WingAltar
	local angle = math.rad(config.angle)
	local spot = origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * config.radius
	local altar, pedestal, top = buildAltar(CFrame.lookAt(spot, Vector3.new(origin.X, spot.Y, origin.Z)))
	local glowPoint = Instance.new("Attachment")
	glowPoint.Name = "Glow"
	glowPoint.Position = Vector3.new(0, top + config.hover, 0)
	glowPoint.Parent = pedestal
	local glow = Instance.new("PointLight")
	glow.Range = 12
	glow.Brightness = 0.7
	glow.Shadows = false
	glow.Parent = glowPoint
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Rate = 5
	sparkle.Lifetime = NumberRange.new(1.2, 2)
	sparkle.Speed = NumberRange.new(0.8, 1.6)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.3, 0)
	sparkle.LightEmission = 0.7
	sparkle.Parent = glowPoint

	local labelPoint = Instance.new("Attachment")
	labelPoint.Name = "Label"
	labelPoint.Position = Vector3.new(0, top + config.hover + 2.6, 0)
	labelPoint.Parent = pedestal
	local label = buildLabel(labelPoint)

	-- À hauteur des yeux : Roblox cache une invite dont le point d'attache sort de l'écran.
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "PromptAnchor"
	promptPoint.Position = Vector3.new(0, top + 0.8, 0)
	promptPoint.Parent = pedestal
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "WingPrompt"
	prompt.ObjectText = text("pit.wing.altar")
	prompt.ActionText = text("pit.wing.choose")
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- pas E : E achète la relique visée sur le tapis, juste à côté
	prompt.GamepadKeyCode = Controls.Prompt.wingAltar
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint
	prompt.Triggered:Connect(function()
		BaseUI.playClick()
		BaseUI.openPanel("pitWing")
	end)

	local emblems: { [string]: MeshPart } = {}
	local emblem: MeshPart? = nil
	local shownWing: string? = nil
	local function refresh()
		local visible = #WingRules.unlocked(tonumber(player:GetAttribute("Rebirths")) or 0) > 1
		altar.Parent = if visible then Workspace else nil
		local wingId = PitWingUI.current()
		if wingId ~= shownWing then
			shownWing = wingId
			label.Text = text("pit.wing.button", PitWingUI.wingName(wingId))
			local look = config.emblems[wingId]
			local color = if look ~= nil then look.light else C.GOLD
			glow.Color = color
			sparkle.Color = ColorSequence.new(color)
			local nextEmblem = emblems[wingId]
			if nextEmblem == nil and look ~= nil then
				local created = relicEmblem(look.relic)
				if created ~= nil then
					created.CFrame = pedestal.CFrame * CFrame.new(0, top + config.hover, 0)
					emblems[wingId] = created
					nextEmblem = created
				end
			end
			if emblem ~= nil then
				emblem.Parent = nil
			end
			emblem = nextEmblem
		end
		if emblem ~= nil then
			emblem.Parent = altar.Parent
		end
	end

	RunService.Heartbeat:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		local piece = emblem
		if piece == nil or piece.Parent == nil or camera == nil then
			return
		end
		if (camera.CFrame.Position - piece.Position).Magnitude < SPIN_RANGE then
			piece.CFrame *= CFrame.Angles(0, SPIN * dt, 0)
		end
	end)
	PitWingUI.changed:Connect(refresh)
	player:GetAttributeChangedSignal("Rebirths"):Connect(refresh)
	refresh()
end

function PitAltarView.start()
	task.spawn(setup) -- les maillages se chargent en asynchrone : ne bloque pas le démarrage
end

return PitAltarView
