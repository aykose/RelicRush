--!strict

-- Actu « L'échange est là ! » : une grande carte, une seule fois par compte, dès que le joueur peut échanger (attribut TradeReady du serveur).
-- Un ancien joueur la voit donc en arrivant, un nouveau après Social2.Trade.minPlayTimeSeconds. Interrupteur : Settings.Features.trade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local NewsUI = {}

local player = Players.LocalPlayer

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

local function open(done: () -> ())
	local gui = new("ScreenGui", {
		Name = "NewsGui",
		ResetOnSpawn = false,
		DisplayOrder = 19,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = 440,
		height = 330,
		title = text("news.trade.title"),
		icon = "friends",
		color = C.BLUE,
	})
	BaseUI.icon(content, "friends", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(92, 92),
	})
	BaseUI.fit(new("TextLabel", {
		Name = "Body",
		Position = UDim2.fromOffset(20, 100),
		Size = UDim2.new(1, -40, 0, 76),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		TextColor3 = C.TEXT,
		TextWrapped = true,
		Text = text("news.trade.body"),
	}, content))
	local okButton = new("TextButton", {
		Name = "Ok",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(240, 58),
		Font = Enum.Font.FredokaOne,
		TextSize = 26,
		TextColor3 = C.TEXT,
		Text = text("welcomeBack.ok"),
	}, content)
	BaseUI.skinButton(okButton, "vert")
	local function close()
		gui:Destroy()
		Remotes.get(Remotes.Names.TutorialHintSeen):FireServer(Tutorial.tradeNewsId)
		done()
	end
	okButton.Activated:Once(close)
	closeButton.Activated:Once(close)
end

function NewsUI.start()
	if not Settings.Features.trade then
		return
	end
	local shown = false
	local function check()
		local seen = player:GetAttribute("TutorialSeen")
		if
			shown
			or type(seen) ~= "string"
			or table.find(string.split(seen, ","), Tutorial.tradeNewsId) ~= nil
			or player:GetAttribute("TradeReady") ~= true
			or not BaseUI.tutorialDone()
			or player:GetAttribute("ExpeditionState") ~= nil
		then
			return
		end
		shown = true
		ScreenFlow.show("news", open, { priority = ScreenFlow.Priority.welcome, cover = true })
	end
	for _, name in { "TutorialSeen", "TradeReady", "TutorialStep", "ExpeditionState" } do
		player:GetAttributeChangedSignal(name):Connect(check)
	end
	check()
end

return NewsUI
