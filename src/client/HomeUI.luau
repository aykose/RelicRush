--!strict

-- Bouton « Musée » : demande au serveur de ramener le personnage à son musée (MuseumService.goHome, cadence limitée côté serveur).
-- Le brief le prévoyait ; le remote existait sans bouton (vu en Play le 2026-12-19). Avec le Gouffre, c'est aussi la façon rapide de vider son sac
-- (entrer dans son musée dépose les Gangues).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local Guide = require(script.Parent.Guide)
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

	local holder = BaseUI.stackLeft(gui, "HomeHolder", 1)
	local button = BaseUI.roundButton(holder, {
		name = "Home",
		kind = "velours",
		icon = "museum",
		label = Locale.get(player.LocaleId, "hud.museum"),
	}).button

	-- Un débutant le découvre quand il a de quoi rentrer (Guide).
	Guide.register("g_home", button)
	local function updateGuided()
		holder.Visible = Guide.shown("g_home")
	end
	Guide.changed:Connect(updateGuided)
	updateGuided()

	local remote = Remotes.get(Remotes.Names.GoHome)
	local function goHome()
		remote:FireServer()
	end
	button.Activated:Connect(goHome)
	Gamepad.button("Home", button, Controls.Pad.home, goHome, "right")
end

return HomeUI
