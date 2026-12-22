--!strict

-- Codes cadeaux (2026-12-22) : un bouton « Codes » à droite d'« Inviter des amis » et une petite fenêtre (un champ, un bouton). Le client
-- n'envoie que le texte tapé ; le serveur (CodeService) décide et répond par un message (Notify).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local CodeRules = require(ReplicatedStorage.Shared.CodeRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local CodeUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function CodeUI.start()
	if not Settings.Features.codes then
		return
	end
	local gui = new("ScreenGui", {
		Name = "CodeGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Bouton : même gabarit et même échelle que la pile de gauche, dans la colonne d'à côté.
	local holder = new("Frame", {
		Name = "CodeHolder",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(112, 44),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local holderScale = new("UIScale", {}, holder)
	local button = new("TextButton", {
		Name = "CodeButton",
		Size = UDim2.fromScale(1, 1),
		TextSize = 16,
		Text = text("code.button"),
	}, holder)
	BaseUI.skinButton(button, "laiton")
	BaseUI.buttonIcon(button, "ticket", 26, -56 + 22)
	BaseUI.insetText(button, 36)
	local function place()
		local scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		holderScale.Scale = scale
		holder.Position = UDim2.new(0, 12 + 158 * scale, 1, BaseUI.leftStackBottom() - 52 * scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	BaseUI.onPreferredInputChanged(place)
	place()

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = ClassicUI.window(dim, {
		width = 480,
		height = 232,
		title = text("code.caption"),
		icon = "ticket",
	})
	local hint = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(1, -48, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = C.TEXT,
		Text = text("code.hint"),
	}, content)
	BaseUI.fit(hint, 11)
	local box = new("TextBox", {
		Name = "CodeBox",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 50),
		Size = UDim2.new(1, -64, 0, 52),
		BackgroundColor3 = C.PARCH_LIGHT,
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		TextColor3 = C.GOLD_LIGHT,
		PlaceholderText = text("code.placeholder"),
		PlaceholderColor3 = C.INK_SOFT,
		ClearTextOnFocus = false,
		Text = "",
	}, content)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, box)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	local submit = new("TextButton", {
		Name = "CodeSubmit",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 118),
		Size = UDim2.fromOffset(220, 52),
		TextSize = 20,
		Text = text("code.submit"),
	}, content)
	BaseUI.skinButton(submit, "vert")

	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = string.sub(string.upper((string.gsub(box.Text, "%s", ""))), 1, CodeRules.maxLength)
		if clean ~= box.Text then
			box.Text = clean
		end
	end)
	local function send()
		if box.Text ~= "" then
			Remotes.get(Remotes.Names.CodeRedeem):FireServer(box.Text)
		end
	end
	submit.Activated:Connect(send)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			send()
		end
	end)
	-- Code accepté : le champ se vide (un code refusé reste affiché, pour corriger une faute de frappe).
	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any)
		if key == "ok.code.claimed" or key == "ok.code.relic" then
			box.Text = ""
		end
	end)

	local function refreshButton()
		local step = player:GetAttribute("TutorialStep")
		local tutorialDone = type(step) == "number" and step > #Tutorial.Steps
		holder.Visible = tutorialDone and not dim.Visible and not BaseUI.anyPanelOpen()
	end
	local function open()
		dim.Visible = true
	end
	button.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	-- Bouton FANTÔME pour BaseUI (comme PlayGiftUI) : une seule fenêtre ouverte à la fois.
	local proxy = new("TextButton", { Name = "CodeHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("codes", dim, proxy, open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshButton)
	BaseUI.panelsChanged:Connect(refreshButton)
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshButton)
	refreshButton()
end

return CodeUI
