--!strict

-- Bouton « Maison » : demande au serveur de ramener le personnage à son musée (MuseumService.goHome, cadence limitée côté serveur).
-- Le brief le prévoyait ; le remote existait sans bouton (vu en Play le 2026-12-19). Avec le Gouffre, c'est aussi la façon rapide de vider son sac
-- (entrer dans son musée dépose les Gangues).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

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

	-- Bouton du kit (ménage du HUD, 2026-12-20) : relief, contour, icône. Le kit met déjà un UIScale sur le bouton (effet d'appui) :
	-- l'échelle « petit écran » (comme HeistUI) va sur un cadre porteur.
	local holder = new("Frame", {
		Name = "HomeHolder",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom()),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
	}, gui)
	local scale = new("UIScale", {}, holder)
	local button = new("TextButton", {
		Name = "Home",
		Size = UDim2.fromScale(1, 1),
		TextSize = 20,
		Text = Locale.get(player.LocaleId, "home.button"),
	}, holder)
	BaseUI.skinButton(button, "bleu")
	BaseUI.buttonIcon(button, "home", 26, -75 + 22)
	BaseUI.insetText(button, 36)
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		holder.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom())
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	BaseUI.onPreferredInputChanged(fit)
	fit()

	local remote = Remotes.get(Remotes.Names.GoHome)
	local function goHome()
		BaseUI.playClick()
		remote:FireServer()
	end
	button.Activated:Connect(goHome)
	Gamepad.button("Home", button, Controls.Pad.home, goHome, "right")
end

return HomeUI
