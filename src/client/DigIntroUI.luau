--!strict

-- Explication de la PREMIÈRE Fouille d'une Aile (demande du propriétaire, 2026-12-20 ; nouvel habillage le 2026-12-27) : trois images et une phrase courte
-- chacune (quoi chercher, l'énigme, qui battre), sans fenêtre, sur la Fouille assombrie, comme l'écran de fin. Le serveur l'envoie une seule fois par compte et
-- par Fouille (DigIntro, au départ). Le bouton « Compris » reste bloqué `Settings.UI.digIntroLockSeconds` secondes, pour que le joueur lise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PopupRules = require(ReplicatedStorage.Shared.PopupRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local new = BaseUI.new

local STEP_WIDTH = 280
local ICON = 150

local DigIntroUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function DigIntroUI.start()
	local gui = new("ScreenGui", {
		Name = "DigIntroGui",
		ResetOnSpawn = false,
		DisplayOrder = 30, -- au-dessus du HUD de la Fouille et de la carte
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false,
	}, player:WaitForChild("PlayerGui"))

	-- Nommé « Dim » : la manette y navigue. Pas de croix : un seul bouton.
	local dim = new("TextButton", {
		Name = "Dim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 400, 1, 400),
		BackgroundColor3 = Color3.fromRGB(15, 4, 4),
		BackgroundTransparency = 0.28,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		Visible = false,
	}, gui)
	dim:SetAttribute("GamepadKeepOpen", true)
	local cover = new("Frame", {
		Name = "Cover",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -400, 1, -400),
		BackgroundTransparency = 1,
	}, dim)
	local board = new("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1000, 490),
		BackgroundTransparency = 1,
	}, DigKit.stage(gui, cover))

	local title, titleStroke = DigKit.text(board, {
		Name = "Title",
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 64),
		TextSize = 52,
		TextColor3 = DigKit.GOLD,
		Text = "",
	}, 5)
	local strokes = { titleStroke }
	local steps: { { icon: ImageLabel, label: TextLabel, scale: UIScale } } = {}
	for index = 1, 3 do
		local step = new("Frame", {
			Name = "Step" .. index,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(500 + (index - 2) * (STEP_WIDTH + 30), 104),
			Size = UDim2.fromOffset(STEP_WIDTH, 270),
			BackgroundTransparency = 1,
		}, board)
		local icon = BaseUI.icon(step, "question", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(ICON, ICON),
		})
		local label, stroke = DigKit.text(step, {
			Position = UDim2.fromOffset(0, ICON + 10),
			Size = UDim2.new(1, 0, 0, 104),
			TextSize = 27,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = "",
		})
		table.insert(strokes, stroke)
		steps[index] = { icon = icon, label = label, scale = new("UIScale", {}, step) }
	end

	local okButton = new("TextButton", {
		Name = "Ok",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(290, 66),
		Font = Enum.Font.FredokaOne,
		TextSize = 28,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
	}, board)
	BaseUI.skinButton(okButton, "vert")

	local openedAt = 0
	okButton.Activated:Connect(function()
		if PopupRules.lockLeft(openedAt, os.clock(), Settings.UI.digIntroLockSeconds) == 0 then
			dim.Visible = false -- sinon encore bloqué : le joueur doit lire
		end
	end)

	local function show(digId: string)
		local dig = DigRules.get(digId)
		if dig == nil then
			return
		end
		local look = DigLooks.get(dig.id)
		title.Text = text("digIntro." .. dig.id .. ".title")
		for index, iconName in { look.relic, look.middle or "question", look.boss } do
			steps[index].icon.Image = Icons.get(iconName)
			steps[index].label.Text = text("digIntro." .. dig.id .. "." .. index)
		end
		for _, stroke in strokes do
			stroke.Color = look.outline
		end
		ScreenFlow.show("digIntro", function(done)
			openedAt = os.clock()
			dim.Visible = true
			for index, step in steps do
				step.scale.Scale = 0
				TweenService:Create(
					step.scale,
					TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15 * index),
					{ Scale = 1 }
				):Play()
			end
			task.spawn(function()
				while dim.Visible do
					local left = PopupRules.lockLeft(openedAt, os.clock(), Settings.UI.digIntroLockSeconds)
					okButton.Text = if left > 0 then text("digIntro.wait", left) else text("digIntro.ok")
					okButton.AutoButtonColor = left == 0
					okButton.BackgroundTransparency = if left > 0 then 0.4 else 0
					task.wait(0.2)
				end
			end)
			ScreenFlow.untilHidden(dim, done)
		end, { priority = ScreenFlow.Priority.welcome, cover = true })
	end
	-- La Fouille est finie : l'explication ne sert plus.
	local function closeIfOver()
		if
			player:GetAttribute("ExpeditionState") ~= "inExpedition"
			or player:GetAttribute("ExpeditionEnding") == true
		then
			dim.Visible = false
		end
	end
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(closeIfOver)
	player:GetAttributeChangedSignal("ExpeditionEnding"):Connect(closeIfOver)
	Remotes.get(Remotes.Names.DigIntro).OnClientEvent:Connect(function(digId: any)
		if type(digId) == "string" then
			show(digId)
		end
	end)
end

return DigIntroUI
