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
		DisplayOrder = 12, -- au-dessus du HUD (boutons) : le panneau du portail ne doit jamais être recouvert
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Carte à deux volets (conception 520 x 320, mise à l'échelle de l'écran) : à gauche l'illustration de la faille (éclair violet), à droite le cartel, l'état et les boutons.
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 320),
		BackgroundColor3 = COLOR_PANEL,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	local fitScale = new("UIScale", {}, panel)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.8 / 520, size.Y * 0.74 / 320), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Volet gauche : fond violet nuit, halo, éclair en zigzag (segments tournés : néon = trait large pâle + trait fin blanc), étincelles.
	local art = new("Frame", {
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(200, 304),
		BackgroundColor3 = Color3.fromRGB(28, 20, 66),
		ClipsDescendants = true,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, art)
	BaseUI.brass(art, 1.5, BaseUI.Colors.BRASS_DARK)
	for _, halo in { { 190, 0.82 }, { 120, 0.6 } } do
		local disc = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(halo[1], halo[1]),
			BackgroundColor3 = Color3.fromRGB(120, 90, 230),
			BackgroundTransparency = halo[2],
			BorderSizePixel = 0,
		}, art)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	end
	local boltFractions = {
		Vector2.new(0.515, 0),
		Vector2.new(0.45, 0.139),
		Vector2.new(0.56, 0.221),
		Vector2.new(0.432, 0.342),
		Vector2.new(0.532, 0.441),
		Vector2.new(0.415, 0.581),
		Vector2.new(0.503, 0.702),
		Vector2.new(0.45, 0.883),
		Vector2.new(0.532, 1),
	}
	local function drawBolt(thickness: number, color: Color3, transparency: number)
		for index = 1, #boltFractions - 1 do
			local a = boltFractions[index] * Vector2.new(200, 304)
			local b = boltFractions[index + 1] * Vector2.new(200, 304)
			local middle = (a + b) / 2
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(middle.X, middle.Y),
				Size = UDim2.fromOffset((b - a).Magnitude + thickness * 0.6, thickness),
				Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)),
				BackgroundColor3 = color,
				BackgroundTransparency = transparency,
				BorderSizePixel = 0,
			}, art)
		end
	end
	drawBolt(16, Color3.fromRGB(140, 110, 255), 0.82)
	drawBolt(8, Color3.fromRGB(190, 170, 255), 0.5)
	drawBolt(3, Color3.fromRGB(255, 255, 255), 0)
	for _, spark in
		{
			{ 0.25, 0.15, 5, true },
			{ 0.78, 0.33, 4, false },
			{ 0.12, 0.49, 3, false },
			{ 0.18, 0.68, 4, true },
			{ 0.85, 0.7, 4, false },
			{ 0.5, 0.18, 3, false },
		}
	do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(spark[1], spark[2]),
			Size = UDim2.fromOffset(spark[3], spark[3]),
			Rotation = if spark[4] then 45 else 0,
			BackgroundColor3 = if spark[4] then BaseUI.Colors.BRASS_LIGHT else Color3.fromRGB(220, 210, 255),
			BorderSizePixel = 0,
		}, art)
	end
	local chips = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.fromOffset(180, 56),
		BackgroundTransparency = 1,
	}, art)
	new("UIListLayout", { Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Bottom }, chips)
	for _, key in { "expedition.chipPlayers", "expedition.chipLoot" } do
		local chip = label(chips, {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 0.3,
			BackgroundColor3 = Color3.fromRGB(28, 20, 66),
			TextSize = 11,
			TextColor3 = Color3.fromRGB(226, 218, 255),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = true,
			Text = text(key),
		})
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, chip)
		new("UIStroke", {
			Color = Color3.fromRGB(150, 130, 230),
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, chip)
	end
	local openingLabel = label(art, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -16, 0, 20),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(226, 218, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("expedition.opening"),
		Visible = false,
	})

	-- Volet droit : cartel (sous-titre + titre), état et Fragments, puis les boutons empilés.
	local title = label(panel, {
		Position = UDim2.fromOffset(224, 22),
		Size = UDim2.fromOffset(282, 58),
		Font = Enum.Font.Merriweather,
		TextSize = 28,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = text("expedition.title"),
	})
	BaseUI.placard(title)
	new("UIPadding", { PaddingBottom = UDim.new(0, 4) }, title)
	label(title, {
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 14),
		TextSize = 11,
		TextColor3 = BaseUI.Colors.BRASS_DARK,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("expedition.access"),
	})
	local status = label(panel, {
		Position = UDim2.fromOffset(224, 88),
		Size = UDim2.fromOffset(176, 32),
		TextSize = 14,
		TextColor3 = COLOR_MUTED,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local fragmentsLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(506, 88),
		Size = UDim2.fromOffset(100, 32),
		TextSize = 14,
		TextColor3 = COLOR_GOLD,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local buttons = new("Frame", {
		Position = UDim2.fromOffset(224, 126),
		Size = UDim2.fromOffset(282, 140),
		BackgroundTransparency = 1,
	}, panel)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, buttons)
	local order = 0
	local function button(textValue: string, kind: string, height: number): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			Font = Enum.Font.GothamBlack,
			TextSize = 18,
			TextWrapped = true,
			Text = textValue,
		}, buttons)
		BaseUI.skinButton(b, kind)
		return b
	end
	-- Quatre cases d'équipe, visibles pendant la recherche : « TOI » (vert), les autres joueurs déjà en file (bronze), puis « LIBRE ».
	local slotsRow = new("Frame", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Visible = false,
	}, buttons)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, slotsRow)
	local slots: { TextLabel } = {}
	for index = 1, 4 do
		local slot = label(slotsRow, {
			LayoutOrder = index,
			Size = UDim2.new(0.25, -5, 1, 0),
			BackgroundTransparency = 0,
			Font = Enum.Font.GothamBlack,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, slot)
		BaseUI.brass(slot, 1.5)
		slots[index] = slot
	end
	local soloButton = button(text("expedition.solo"), "vert", 44)
	local queueButton = button(text("expedition.queue"), "bronze", 44)
	local leaveButton = button(text("expedition.leave"), "velours", 44)
	local crateButton = button(text("expedition.crates"), "bois", 40)
	crateButton.TextColor3 = COLOR_GOLD
	local closeButton = new("TextButton", {
		Position = UDim2.fromOffset(224, 272),
		Size = UDim2.fromOffset(282, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		Text = text("ui.close"),
	}, panel)
	BaseUI.skinButton(closeButton, "bois")
	closeButton.TextColor3 = BaseUI.Colors.MUTED

	local function openPanel()
		panel.Visible = true
		BaseUI.notifyPanelOpened("rift") -- le tutoriel attend l'ouverture de l'écran de la Faille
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
				Font = Enum.Font.GothamBlack,
				TextSize = 20,
				Text = text("expedition.title"),
			}, gui)
			BaseUI.skinButton(fallback, "bronze")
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
		chips.Visible = state ~= "queued"
		slotsRow.Visible = state == "queued"
		local queuedCount = math.clamp(number("ExpeditionQueueCount"), 1, 4)
		for index, slot in slots do
			if index == 1 then
				slot.Text = text("expedition.slotYou")
				slot.BackgroundColor3 = BaseUI.Colors.GREEN
				slot.TextColor3 = BaseUI.Colors.CREAM
			elseif index <= queuedCount then
				slot.Text = text("expedition.slotPlayer")
				slot.BackgroundColor3 = BaseUI.Colors.BRONZE
				slot.TextColor3 = BaseUI.Colors.CREAM
			else
				slot.Text = text("expedition.slotFree")
				slot.BackgroundColor3 = BaseUI.Colors.WOOD
				slot.TextColor3 = BaseUI.Colors.MUTED
			end
		end
		openingLabel.Visible = state == "queued"
		fragmentsLabel.Text = text("ui.crates.fragments", number("Fragments"))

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
