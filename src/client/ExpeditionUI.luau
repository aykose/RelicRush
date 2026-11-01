--!strict

-- Panneau « Fouilles » provisoire (en attendant le vrai Portail dans la plaza) : départ en solo, file anonyme, quitter la file, et l'état (délai avant la
-- prochaine expédition, tickets, vague en cours, temps restant). Tout vient d'attributs écrits par le serveur ; le client n'envoie que ExpeditionJoin(mode)
-- et ExpeditionLeave, que le serveur contrôle (droit, délai, ticket). Les chiffres affichés sont une estimation : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(24, 26, 34)
local COLOR_TEXT = Color3.fromRGB(245, 245, 250)
local COLOR_MUTED = Color3.fromRGB(170, 174, 190)
local COLOR_GO = Color3.fromRGB(46, 160, 87)
local COLOR_QUEUE = Color3.fromRGB(90, 140, 220)
local COLOR_LEAVE = Color3.fromRGB(150, 70, 70)
local COLOR_GOLD = Color3.fromRGB(255, 215, 90)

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

	-- Bouton d'ouverture (sous le HUD des pièces), puis panneau.
	local toggle = new("TextButton", {
		Position = UDim2.fromOffset(16, 104),
		Size = UDim2.fromOffset(130, 48),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = COLOR_GOLD,
		Text = text("expedition.title"),
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, toggle)

	local panel = new("Frame", {
		Position = UDim2.fromOffset(16, 158),
		Size = UDim2.fromOffset(260, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, panel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, panel)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

	local order = 0
	local function button(label: string, color: Color3): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextColor3 = COLOR_TEXT,
			Text = label,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
		return b
	end
	order += 1
	local status = new("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 18,
		TextColor3 = COLOR_MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, panel)
	local soloButton = button(text("expedition.solo"), COLOR_GO)
	local queueButton = button(text("expedition.queue"), COLOR_QUEUE)
	local leaveButton = button(text("expedition.leave"), COLOR_LEAVE)

	soloButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("solo")
	end)
	queueButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("queue")
	end)
	leaveButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
	end)
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	-- Pendant l'expédition : vague en cours et temps restant, en haut de l'écran (à droite de la barre de santé).
	local runLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0.5, 150, 0, 12),
		Size = UDim2.fromOffset(190, 26),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = COLOR_TEXT,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, runLabel)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		local state = player:GetAttribute("ExpeditionState")
		local inRun = state == "inExpedition"
		toggle.Visible = not inRun
		panel.Visible = panel.Visible and not inRun
		soloButton.Visible = state == nil
		queueButton.Visible = state == nil
		leaveButton.Visible = state == "queued"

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
			local line = if check.kind == "free"
				then text("expedition.freeReady")
				elseif check.kind == "ready" then text("expedition.ready")
				elseif check.kind == "ticket" then text(
					"expedition.waitOrTicket",
					clock(check.waitSeconds),
					digs.tickets
				)
				else text("expedition.wait", clock(check.waitSeconds))
			status.Text = line
		end

		runLabel.Visible = inRun
		if inRun then
			local endsAt = player:GetAttribute("ExpeditionEndsAt")
			runLabel.Text = text(
				"expedition.progress",
				number("ExpeditionWave"),
				number("ExpeditionWaves"),
				clock(if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0)
			)
		end
	end)
end

return ExpeditionUI
