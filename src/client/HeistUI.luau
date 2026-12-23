--!strict

-- Bandeau de la Nuit des Voleurs (refonte 2026-12-19, section 7). Affichage pur : le calendrier vient de HeistRules (heure UTC du serveur),
-- le serveur décide seul si un vol est permis. En temps normal, une petite pastille donne le compte à rebours ; 1 minute avant, une alerte ;
-- pendant la Nuit, un grand bandeau rouge et une lumière plus sombre (effet local, n'altère pas LightingMood).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local HeistUI = {}

local player = Players.LocalPlayer

local NEXT_SHOWN_BELOW = 600 -- la pastille « prochaine Nuit » n'apparaît que dans les 10 dernières minutes (pas de bruit permanent)

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

function HeistUI.start()
	if not Settings.Features.heistNight then
		return
	end
	local gui = new("ScreenGui", {
		Name = "HeistGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local banner = new("TextLabel", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.fromOffset(300, 34),
		BackgroundColor3 = C.PARCH,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.TEXT,
		TextScaled = true,
		Visible = false,
	}, gui)
	ScreenFlow.stack(banner, 3) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (Nuit des Voleurs)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, banner)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
	}, banner)
	local stroke = new("UIStroke", { Color = C.OUTLINE, Thickness = 3 }, banner)
	new("UITextSizeConstraint", { MaxTextSize = 22 }, banner)
	-- Petit écran : le bandeau (jusqu'à 500 px) cachait les boutons d'alarme à gauche (simulateur iPhone, 750 px de large).
	local bannerScale = new("UIScale", {}, banner)
	local function fitBanner()
		bannerScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitBanner)
	fitBanner()

	local mood = new("ColorCorrectionEffect", {
		Name = "HeistNight",
		Enabled = true,
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}, Lighting)

	local wasActive = false
	local function setNight(active: boolean)
		if active == wasActive then
			return
		end
		wasActive = active
		local goal = if active
			then { Brightness = -0.12, Saturation = -0.25, TintColor = Color3.fromRGB(170, 185, 255) }
			else { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
		TweenService:Create(mood, TweenInfo.new(2.5, Enum.EasingStyle.Sine), goal):Play()
		if active then
			BaseUI.play("alarm")
		end
	end

	task.spawn(function()
		while gui.Parent ~= nil do
			local phase = HeistRules.phase(Workspace:GetServerTimeNow())
			local ready = BaseUI.tutorialDone() -- un débutant ne peut pas être volé : rien pendant le tutoriel
			if phase.active and ready then
				banner.Visible = true
				banner.Size = UDim2.fromOffset(500, 60) -- deux lignes lisibles sur téléphone (vu en Play : 44 px rendait le texte minuscule)
				banner.BackgroundColor3 = C.BORDEAUX
				stroke.Color = C.OUTLINE
				banner.Text = text("heist.active", clock(phase.endsIn))
			elseif phase.warning and ready then
				banner.Visible = true
				banner.Size = UDim2.fromOffset(500, 60)
				banner.BackgroundColor3 = C.VELVET
				banner.Text = text("heist.warning", clock(phase.startsIn))
			elseif phase.startsIn <= NEXT_SHOWN_BELOW and not phase.active and ready then
				banner.Visible = true
				banner.Size = UDim2.fromOffset(300, 34)
				banner.BackgroundColor3 = C.PARCH
				banner.Text = text("heist.next", clock(phase.startsIn))
			else
				banner.Visible = false
			end
			setNight(phase.active and ready)
			task.wait(0.5)
		end
	end)
end

return HeistUI
