--!strict

-- Bandeau de la Nuit des Voleurs (refonte 2026-12-19, section 7). Affichage pur : le calendrier vient de HeistRules (heure UTC du serveur),
-- le serveur décide seul si un vol est permis. 5 minutes avant : un panneau au-dessus du Gouffre, rien à l'écran. 1 minute avant, puis au début :
-- un message quelques secondes, ensuite une petite pastille avec le temps. Pendant la Nuit, lumière plus sombre (effet local, n'altère pas LightingMood).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local MeteorView = require(script.Parent.MeteorView)
local NewYearTeaser = require(script.Parent.NewYearTeaser)
local ScreenFlow = require(script.Parent.ScreenFlow)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

local C = BaseUI.Colors
local new = BaseUI.new

local HeistUI = {}

local player = Players.LocalPlayer

local PANEL_BELOW = 300 -- s : le panneau au-dessus du Gouffre annonce la Nuit 5 minutes avant, rien à l'écran
local PANEL_LOW = Vector3.new(0, 33, 0)
local PANEL_HIGH = Vector3.new(0, 47, 0) -- au-dessus de celui du Nouvel An (NewYearTeaser)
local PANEL_SIZE = UDim2.fromScale(32, 10) -- en studs
local MESSAGE_SECONDS = 6 -- le message en grand, puis une petite pastille avec le temps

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
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.TEXT,
		TextScaled = true,
		Visible = false,
	}, gui)
	ScreenFlow.stack(banner, 3) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (Nuit des Voleurs)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, banner)
	local padding = new("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
	}, banner)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3 }, banner)
	local icon = BaseUI.icon(banner, "clock", {
		Name = "Clock",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -28, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		Visible = false,
	})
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
		-- Ciel ouvert (météorites, Nouvel An) : il fait déjà nuit, assombrir encore rendait le musée presque noir.
		local goal = if active
			then {
				Brightness = if MeteorView.isOpen() then 0 else -0.12,
				Saturation = -0.25,
				TintColor = Color3.fromRGB(170, 185, 255),
			}
			else { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
		TweenService:Create(mood, TweenInfo.new(2.5, Enum.EasingStyle.Sine), goal):Play()
		if active then
			BaseUI.play("alarm")
		end
	end

	local panel: Part? = nil
	local panelTimer: TextLabel? = nil
	-- Panneau du décor : seulement avant la Nuit.
	local function setPanel(startsIn: number?)
		if startsIn == nil then
			if panel ~= nil then
				panel:Destroy()
				panel, panelTimer = nil, nil
			end
			return
		end
		if panel == nil then
			panel, panelTimer = NewYearTeaser.build(
				"HeistPanel",
				"heist.title",
				PANEL_LOW,
				PANEL_SIZE,
				ColorSequence.new(C.BORDEAUX, C.VELVET)
			)
		end
		local current = panel :: Part
		current.Position = if NewYearRules.teaserLeft(EventClock.now()) ~= nil then PANEL_HIGH else PANEL_LOW;
		(panelTimer :: TextLabel).Text = clock(startsIn)
	end

	task.spawn(function()
		while gui.Parent ~= nil do
			local phase = HeistRules.phase(Workspace:GetServerTimeNow())
			local ready = BaseUI.tutorialDone() -- un débutant ne peut pas être volé : rien pendant le tutoriel
			local inHall = player:GetAttribute("ExpeditionState") ~= "inExpedition"
			setPanel(
				if ready and inHall and not phase.active and phase.startsIn <= PANEL_BELOW then phase.startsIn else nil
			)
			banner.Visible = ready and (phase.active or phase.warning)
			if banner.Visible then
				local config = Social2.Heist
				local left = if phase.active then phase.endsIn else phase.startsIn
				local elapsed = (if phase.active then config.durationSeconds else config.warnSeconds) - left
				local big = elapsed < MESSAGE_SECONDS
				banner.Size = if big then UDim2.fromOffset(420, 42) else UDim2.fromOffset(100, 34)
				banner.BackgroundColor3 = if phase.active then C.BORDEAUX else C.VELVET
				banner.Text = if big
					then text(if phase.active then "heist.active" else "heist.warning", clock(left))
					else clock(left)
				icon.Visible = not big
				padding.PaddingLeft = UDim.new(0, if big then 12 else 36)
			end
			setNight(phase.active and ready)
			task.wait(0.5)
		end
	end)
end

return HeistUI
