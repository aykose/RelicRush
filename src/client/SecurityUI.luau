--!strict

-- Fenêtre « SÉCURITÉ » : deux améliorations de défense achetées en pièces (filet renforcé, alarme à recharge rapide), trois niveaux chacune (Config/Defense). C'est de l'AFFICHAGE : les niveaux
-- viennent des attributs DefenseNet / DefenseAlarm écrits par le serveur ; le prix affiché est une ESTIMATION (DefenseRules.upgradeCost sur le revenu affiché) ; le client n'envoie que
-- UpgradeDefense(piste) et le serveur revalide tout (niveau, prix réel, cadence). Améliorer demande DEUX appuis (« Améliorer » puis « Confirmer »). Un petit bouton « Sécurité » à gauche ouvre la fenêtre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Defense = require(ReplicatedStorage.Shared.Config.Defense)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = BaseUI.Colors
local new = BaseUI.new

local CONFIRM_SECONDS = 3 -- le bouton « Confirmer » redevient « Améliorer » après ce délai
local PRESS_LOCK = 0.8 -- pas d'appui répété avant ce délai (le serveur limite aussi)

local SecurityUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function minutes(seconds: number): string
	return Format.number(math.floor(seconds / 60 + 0.5))
end

-- Texte de l'effet d'une piste à un niveau donné.
local function effectText(track: string, level: number): string
	if track == "net" then
		return text("ui.security.net.effect", DefenseRules.netRange(level), DefenseRules.netStun(level))
	end
	return text("ui.security.alarm.effect", minutes(DefenseRules.alarmRecharge(level)))
end

function SecurityUI.start()
	local gui = new("ScreenGui", {
		Name = "SecurityGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Petit bouton texte à gauche (sous l'alarme).
	local openButton = new("TextButton", {
		Name = "SecurityButton",
		Position = UDim2.fromOffset(12, 112),
		Size = UDim2.fromOffset(140, 38),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		Text = text("ui.security"),
	}, gui)
	BaseUI.skinButton(openButton, "bronze")

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = 560,
		height = 392,
		title = text("ui.security"),
		icon = "bell",
		color = C.FOREST,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(20, 6),
		Size = UDim2.new(1, -40, 0, 36),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = C.SEPIA,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = text("ui.security.hint"),
	}, content)

	local refresh: () -> () = function() end
	local armedTrack: string? = nil
	local armedAt = -math.huge
	local lockedUntil = -math.huge
	local rows: { { track: string, name: TextLabel, level: TextLabel, effect: TextLabel, nextLabel: TextLabel, button: TextButton } } =
		{}

	for index, track in Defense.Tracks do
		local row = new("Frame", {
			Position = UDim2.fromOffset(16, 48 + (index - 1) * 124),
			Size = UDim2.new(1, -32, 0, 116),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, row)
		local nameLabel = new("TextLabel", {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -170, 0, 26),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TEXT,
			Text = text("ui.security." .. track),
		}, row)
		local levelLabel = new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 10),
			Size = UDim2.fromOffset(150, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.SEPIA,
		}, row)
		local effectLabel = new("TextLabel", {
			Position = UDim2.fromOffset(14, 38),
			Size = UDim2.new(1, -28, 0, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.INK_SOFT,
		}, row)
		local nextLabel = new("TextLabel", {
			Position = UDim2.fromOffset(14, 60),
			Size = UDim2.new(1, -28, 0, 20),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.MUTED,
		}, row)
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -12, 1, -8),
			Size = UDim2.fromOffset(230, 34),
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			TextWrapped = true,
			Text = "",
		}, row)
		BaseUI.skinButton(button, "vert")
		table.insert(rows, {
			track = track,
			name = nameLabel,
			level = levelLabel,
			effect = effectLabel,
			nextLabel = nextLabel,
			button = button,
		})
		button.Activated:Connect(function()
			if os.clock() < lockedUntil then
				return
			end
			local level = DefenseRules.clampLevel(number(if track == "net" then "DefenseNet" else "DefenseAlarm"))
			if DefenseRules.upgradeCost(level, number("IncomePerSecond")) == nil then
				return
			end
			if armedTrack == track and os.clock() - armedAt <= CONFIRM_SECONDS then
				armedTrack = nil
				lockedUntil = os.clock() + PRESS_LOCK
				Remotes.get(Remotes.Names.UpgradeDefense):FireServer(track)
			else
				armedTrack, armedAt = track, os.clock()
			end
			refresh()
		end)
	end

	function refresh()
		if armedTrack ~= nil and os.clock() - armedAt > CONFIRM_SECONDS then
			armedTrack = nil
		end
		for _, entry in rows do
			local level = DefenseRules.clampLevel(number(if entry.track == "net" then "DefenseNet" else "DefenseAlarm"))
			entry.level.Text = text("ui.security.level", level, Defense.maxLevel)
			entry.effect.Text = effectText(entry.track, level)
			local price = DefenseRules.upgradeCost(level, number("IncomePerSecond"))
			if price == nil then
				entry.nextLabel.Text = ""
				entry.button.Text = text("ui.security.max")
				BaseUI.skinButton(entry.button, "bois")
				entry.button.Active = false
			else
				entry.nextLabel.Text = text("ui.security.next", effectText(entry.track, level + 1))
				local armed = armedTrack == entry.track
				entry.button.Text =
					text(if armed then "ui.security.confirm" else "ui.security.upgrade", Format.number(price))
				BaseUI.skinButton(entry.button, if armed then "velours" else "vert")
				entry.button.Active = true
			end
		end
	end

	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local function open()
		dim.Visible = true
		refresh()
	end
	openButton.Activated:Connect(open)
	-- Enregistrement auprès de BaseUI (les autres panneaux se ferment) par un bouton FANTÔME : BaseUI cache les boutons enregistrés en mode plaques, ce petit bouton doit rester visible.
	local hudProxy =
		new("TextButton", { Name = "SecurityHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("security", dim, hudProxy, open)
	for _, name in { "DefenseNet", "DefenseAlarm", "IncomePerSecond" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible then
				refresh()
			end
		end)
	end
	refresh()
end

return SecurityUI
