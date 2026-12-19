--!strict

-- Bouton « Maison » : demande au serveur de ramener le personnage à son musée (MuseumService.goHome, cadence limitée côté serveur).
-- Le brief le prévoyait ; le remote existait sans bouton (vu en Play le 2026-12-19). Avec le Gouffre, c'est aussi la façon rapide de vider son sac
-- (entrer dans son musée dépose les Gangues).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = BaseUI.Colors
local new = BaseUI.new

local HomeUI = {}

local player = Players.LocalPlayer

function HomeUI.start()
	local gui = new("ScreenGui", {
		Name = "HomeGui",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local button = new("TextButton", {
		Name = "Home",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -94),
		Size = UDim2.fromOffset(170, 48),
		BackgroundColor3 = C.LAPIS_LIGHT,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.TEXT,
		TextScaled = true,
		Text = Locale.get(player.LocaleId, "home.button"),
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, button)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, button)

	local remote = Remotes.get(Remotes.Names.GoHome)
	button.Activated:Connect(function()
		BaseUI.playClick()
		remote:FireServer()
	end)
end

return HomeUI
