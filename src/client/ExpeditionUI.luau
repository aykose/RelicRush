--!strict

-- Départ en expédition par le PORTAIL (la « faille » de la plaza, Workspace.Portal) : l'invite du portail ouvre le panneau de départ (solo, file anonyme, quitter la
-- file), l'état (délai avant la prochaine expédition, tickets) et l'accès aux caisses ; pendant l'expédition, vague et temps restant s'affichent en haut. Si le portail
-- n'existe pas dans la place, un bouton provisoire prend le relais. Tout vient d'attributs écrits par le serveur ; le client n'envoie que ExpeditionJoin(mode) et
-- ExpeditionLeave, que le serveur contrôle (droit, délai, ticket). Les chiffres affichés sont une estimation : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local CrateUI = require(script.Parent.CrateUI)
local EgyptUI = require(script.Parent.EgyptUI)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(40, 29, 23)
local COLOR_TEXT = Color3.fromRGB(243, 234, 214)
local COLOR_MUTED = Color3.fromRGB(190, 176, 150)
local COLOR_GO = Color3.fromRGB(36, 104, 78)
local COLOR_QUEUE = Color3.fromRGB(150, 108, 44)
local COLOR_LEAVE = Color3.fromRGB(128, 38, 52)
local COLOR_CRATE = Color3.fromRGB(110, 80, 36)
local COLOR_GOLD = Color3.fromRGB(236, 206, 132)
local CLOSE_DISTANCE = 32 -- le panneau se ferme si on s'éloigne du portail
local FALLBACK_AFTER = 8 -- secondes d'attente du portail avant d'afficher le bouton provisoire

local ExpeditionUI = {}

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

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function ExpeditionUI.start()
	local gui = new("ScreenGui", {
		Name = "ExpeditionGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.05,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, panel)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

	local order = 0
	local function label(size: number, font: Enum.Font, color: Color3): TextLabel
		order += 1
		return new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Font = font,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
	end
	local function button(textValue: string, color: Color3, height: number): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextColor3 = COLOR_TEXT,
			Text = textValue,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
		BaseUI.brass(b)
		return b
	end

	local title = label(24, Enum.Font.GothamBlack, COLOR_GOLD)
	title.Text = text("expedition.title")
	title.Size = UDim2.new(1, 0, 0, 40)
	title.AutomaticSize = Enum.AutomaticSize.None
	BaseUI.placard(title)
	local status = label(18, Enum.Font.GothamMedium, COLOR_MUTED)
	local soloButton = button(text("expedition.solo"), COLOR_GO, 52)
	local queueButton = button(text("expedition.queue"), COLOR_QUEUE, 52)
	local leaveButton = button(text("expedition.leave"), COLOR_LEAVE, 52)
	local crateButton = button(text("expedition.crates"), COLOR_CRATE, 46)
	local closeButton = button(text("ui.close"), Color3.fromRGB(86, 72, 62), 40)

	local function openPanel()
		panel.Visible = true
	end
	soloButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("solo")
	end)
	queueButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("queue")
	end)
	leaveButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
	end)
	crateButton.Activated:Connect(function()
		panel.Visible = false
		CrateUI.open()
	end)
	closeButton.Activated:Connect(function()
		panel.Visible = false
	end)

	-- Le portail : son invite ouvre le panneau. Attente limitée ; sans portail dans la place, un bouton provisoire sous le HUD le remplace.
	local portalPosition: Vector3? = nil
	task.spawn(function()
		local portal = workspace:WaitForChild("Portal", FALLBACK_AFTER)
		local rift = portal and portal:WaitForChild("Rift", FALLBACK_AFTER)
		local prompt = rift and rift:WaitForChild("RiftPrompt", FALLBACK_AFTER)
		if prompt ~= nil and prompt:IsA("ProximityPrompt") and rift ~= nil and rift:IsA("BasePart") then
			prompt.ActionText = text("expedition.portal")
			prompt.ObjectText = text("expedition.title")
			portalPosition = rift.Position
			prompt.Triggered:Connect(openPanel)
		else
			local fallback = new("TextButton", {
				Position = UDim2.fromOffset(16, 104),
				Size = UDim2.fromOffset(130, 48),
				BackgroundColor3 = COLOR_PANEL,
				BackgroundTransparency = 0.2,
				Font = Enum.Font.GothamBold,
				TextSize = 20,
				TextColor3 = COLOR_GOLD,
				Text = text("expedition.title"),
			}, gui)
			new("UICorner", { CornerRadius = UDim.new(0, 12) }, fallback)
			fallback.Activated:Connect(openPanel)
		end
	end)

	-- Pendant l'expédition : salle et temps restant, en haut à droite (la barre de santé est au centre).
	local runLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12), -- ancré au bord droit : ne sort jamais de l'écran
		Size = UDim2.fromOffset(176, 26),
		BackgroundColor3 = EgyptUI.Colors.NIGHT,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = EgyptUI.Colors.SAND,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, runLabel)
	new(
		"UIStroke",
		{ Color = EgyptUI.Colors.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		runLabel
	)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		local state = player:GetAttribute("ExpeditionState")
		local inRun = state == "inExpedition"
		if inRun then
			panel.Visible = false
		end
		soloButton.Visible = state == nil
		queueButton.Visible = state == nil
		leaveButton.Visible = state == "queued"

		-- Trop loin du portail : le panneau se ferme tout seul.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if panel.Visible and portalPosition ~= nil and root ~= nil and root:IsA("BasePart") then
			if (root.Position - portalPosition).Magnitude > CLOSE_DISTANCE then
				panel.Visible = false
			end
		end

		if state == "queued" then
			local since = player:GetAttribute("ExpeditionQueuedAt")
			status.Text = text(
				"expedition.searching",
				clock(if type(since) == "number" then workspace:GetServerTimeNow() - since else 0)
			)
		else
			local digs: ExpeditionRules.Digs = {
				freeDay = number("ExpeditionFreeDay"),
				cooldownUntil = number("ExpeditionCooldownUntil"),
				tickets = number("ExpeditionTickets"),
				reserved = false,
			}
			local check = ExpeditionRules.check(digs, os.time())
			status.Text = if check.kind == "free"
				then text("expedition.freeReady")
				elseif check.kind == "ready" then text("expedition.ready")
				elseif check.kind == "ticket" then text(
					"expedition.waitOrTicket",
					clock(check.waitSeconds),
					digs.tickets
				)
				else text("expedition.wait", clock(check.waitSeconds))
		end

		runLabel.Visible = inRun
		if inRun then
			local endsAt = player:GetAttribute("ExpeditionEndsAt")
			local boss = player:GetAttribute("ExpeditionBossHealth")
			local remaining = clock(if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0)
			runLabel.Text = if type(boss) == "number"
				then text("expedition.bossProgress", remaining)
				else text("expedition.progress", number("ExpeditionWave"), number("ExpeditionWaves"), remaining)
		end
	end)
end

return ExpeditionUI
