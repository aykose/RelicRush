--!strict

-- Interface du tutoriel, mobile d'abord : une bulle en haut de l'écran avec le texte de l'étape en cours, une flèche qui rebondit
-- au-dessus de la cible, et un petit bouton « Passer » toujours visible. Tout vient de l'attribut TutorialStep écrit par le serveur
-- (affichage seulement) ; le client n'envoie que TutorialSkip, et le serveur seul valide les étapes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local COLOR_PANEL = Color3.fromRGB(24, 26, 34)
local COLOR_TEXT = Color3.fromRGB(245, 245, 250)
local COLOR_GOLD = Color3.fromRGB(255, 215, 90)
local COLOR_MUTED = Color3.fromRGB(170, 174, 190)

local TutorialUI = {}

local player = Players.LocalPlayer

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

-- Ma vitrine 1 (étape « relique offerte »), lue sur le socle de MON musée.
local function findMyFirstPedestal(): BasePart?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local pedestal = museum:FindFirstChild("Pedestals") and museum.Pedestals:FindFirstChild("Slot_1")
			return if pedestal ~= nil and pedestal:IsA("BasePart") then pedestal else nil
		end
	end
	return nil
end

local function findMySpawn(): BasePart?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local spawn = museum:FindFirstChild("Spawn")
			return if spawn ~= nil and spawn:IsA("BasePart") then spawn else nil
		end
	end
	return nil
end

-- Cible de la flèche selon l'étape (identifiant de Tutorial.Steps).
local function findTarget(stepId: string): BasePart?
	if stepId == "gift" then
		return findMyFirstPedestal()
	elseif stepId == "buy" then
		local conveyor = workspace:FindFirstChild("Conveyor")
		local start = conveyor and conveyor:FindFirstChild("ConveyorStart")
		return if start ~= nil and start:IsA("BasePart") then start else nil
	end
	return findMySpawn()
end

function TutorialUI.start()
	local gui = new("ScreenGui", {
		Name = "TutorialGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	-- Bulle en haut, sous la zone des messages.
	local bubble = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(420, 78),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.1,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, bubble)
	new("UIStroke", { Color = COLOR_GOLD, Thickness = 2.5 }, bubble)
	new("UISizeConstraint", { MaxSize = Vector2.new(420, 120) }, bubble)
	bubble.Size = UDim2.new(0.8, 0, 0, 78)
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -28, 1, -12),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 22,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
	}, bubble)

	-- « Passer » : petit, discret, mais toujours là (un joueur coincé n'est jamais bloqué).
	local skip = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 168),
		Size = UDim2.fromOffset(120, 36),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.25,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = COLOR_MUTED,
		Text = text("tutorial.skip"),
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, skip)
	skip.Activated:Connect(function()
		Remotes.get(Remotes.Names.TutorialSkip):FireServer()
	end)

	-- Flèche : un seul indicateur réutilisé, posé sur la cible de l'étape.
	local arrow = new("BillboardGui", {
		Name = "TutorialArrow",
		Size = UDim2.fromOffset(60, 60),
		StudsOffset = Vector3.new(0, 6, 0),
		AlwaysOnTop = true,
		Enabled = false,
	}, gui)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = COLOR_GOLD,
		TextStrokeTransparency = 0.2,
		Text = "v",
	}, arrow)

	local currentStepId: string? = nil
	local function refresh()
		local index = player:GetAttribute("TutorialStep")
		local step = if type(index) == "number" then Tutorial.Steps[index] else nil
		if step == nil then
			currentStepId = nil
			gui.Enabled = false
			arrow.Adornee = nil
			arrow.Enabled = false
			return
		end
		currentStepId = step.id
		label.Text = text(step.textKey)
		gui.Enabled = true
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refresh)
	refresh()

	-- La cible peut apparaître après l'étape (musée assigné, tapis chargé) : on la cherche à chaque pas, à faible fréquence.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.3 then
			return
		end
		elapsed = 0
		local stepId = currentStepId
		if stepId == nil then
			return
		end
		local target = findTarget(stepId)
		if arrow.Adornee ~= target then
			arrow.Adornee = target
		end
		arrow.Enabled = target ~= nil
		arrow.StudsOffset = Vector3.new(0, 6 + math.sin(os.clock() * 4) * 0.8, 0)
	end)
end

return TutorialUI
