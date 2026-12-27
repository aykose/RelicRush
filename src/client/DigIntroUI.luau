--!strict

-- Écran d'explication de la PREMIÈRE Fouille d'une Aile (demande du propriétaire, 2026-12-20) : un texte par Aile, 3 lignes
-- (quoi chercher, comment ouvrir, qui battre). Le serveur l'envoie une seule fois par compte et par Fouille (DigIntro, au départ).
-- Le bouton « Compris » et la croix restent bloqués `Settings.UI.digIntroLockSeconds` secondes, pour que le joueur lise.
-- C'est un moment (ScreenFlow) : il passe un par un avec les autres fenêtres qui s'ouvrent seules.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PopupRules = require(ReplicatedStorage.Shared.PopupRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DigRules = require(ReplicatedStorage.Shared.DigRules)

local C = BaseUI.Colors
local new = BaseUI.new

local DigIntroUI = {}

local player = Players.LocalPlayer

local WIDTH = 520
local HEIGHT = 340
local LINE_ICONS = { "eg_eye", "tile_diamond", "sword" } -- explorer, énigme, combattre (même ordre que les 3 lignes de chaque Aile)

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function DigIntroUI.start()
	local gui = new("ScreenGui", {
		Name = "DigIntroGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	dim:SetAttribute("GamepadKeepOpen", true) -- manette : B va sur la croix, qui a ses propres règles
	local panel, content, closeButton = BaseUI.window(dim, {
		width = WIDTH,
		height = HEIGHT,
		title = "",
		icon = "eg_pyramid",
		color = C.BLUE,
	})

	local list = new("Frame", {
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.new(1, -36, 0, 200),
		BackgroundTransparency = 1,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local lines: { TextLabel } = {}
	for index, iconName in LINE_ICONS do
		local row = new("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 60),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, list)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
		BaseUI.icon(row, iconName, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(44, 44),
		})
		local label = new("TextLabel", {
			Position = UDim2.fromOffset(62, 4),
			Size = UDim2.new(1, -70, 1, -8),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextColor3 = C.TEXT,
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		new("UITextSizeConstraint", { MaxTextSize = 20 }, label)
		lines[index] = label
	end

	local okButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(260, 56),
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		TextColor3 = C.TEXT,
		Text = "",
	}, content)
	BaseUI.skinButton(okButton, "vert")

	local openedAt = 0
	local function close()
		if PopupRules.lockLeft(openedAt, os.clock(), Settings.UI.digIntroLockSeconds) > 0 then
			return -- encore bloqué : le joueur doit lire
		end
		dim.Visible = false
	end
	okButton.Activated:Connect(close)
	closeButton.Activated:Connect(close)

	local function show(digId: string)
		local dig = DigRules.get(digId)
		if dig == nil then
			return
		end
		local titleLabel = panel:FindFirstChild("Title", true)
		if titleLabel ~= nil and titleLabel:IsA("TextLabel") then
			titleLabel.Text = text("digIntro." .. dig.id .. ".title")
		end
		for index, label in lines do
			label.Text = text("digIntro." .. dig.id .. "." .. index)
		end
		ScreenFlow.show("digIntro", function(done)
			openedAt = os.clock()
			dim.Visible = true
			-- Compte à rebours sur le bouton ; la croix n'apparaît qu'une fois débloquée.
			task.spawn(function()
				while dim.Visible do
					local left = PopupRules.lockLeft(openedAt, os.clock(), Settings.UI.digIntroLockSeconds)
					okButton.Text = if left > 0 then text("digIntro.wait", left) else text("digIntro.ok")
					okButton.AutoButtonColor = left == 0
					okButton.BackgroundTransparency = if left > 0 then 0.4 else 0
					closeButton.Visible = left == 0
					task.wait(0.2)
				end
			end)
			ScreenFlow.untilHidden(dim, done)
		end, { priority = ScreenFlow.Priority.welcome, cover = true })
	end
	-- La Fouille est finie : l'explication ne sert plus.
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(function()
		if player:GetAttribute("ExpeditionState") ~= "inExpedition" then
			dim.Visible = false
		end
	end)
	Remotes.get(Remotes.Names.DigIntro).OnClientEvent:Connect(function(digId: any)
		if type(digId) == "string" then
			show(digId)
		end
	end)
end

return DigIntroUI
