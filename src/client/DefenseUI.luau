--!strict

-- Interface de défense, mobile d'abord : bandeau d'alerte et gros bouton FILET pendant qu'on te vole, et bouton ALARME
-- avec son état (active, gratuite, ou prix). Tout vient d'attributs écrits par le serveur (affichage seulement) ; le
-- client n'envoie que des intentions (UseNet, ActivateAlarm) que le serveur contrôle (distance, cadence, prix, recharge).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AlarmRules = require(ReplicatedStorage.Shared.AlarmRules)
local Format = require(ReplicatedStorage.Shared.Format)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local REFRESH = 0.2 -- secondes entre deux mises à jour de l'affichage
local PRESS_DEBOUNCE = 0.3

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)

local COLOR_ALERT = BaseUI.Colors.BORDEAUX_LIGHT
local COLOR_TEXT = BaseUI.Colors.TEXT

local DefenseUI = {}

local player = Players.LocalPlayer

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function rounded(parent: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

function DefenseUI.start()
	local gui = new("ScreenGui", {
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Name = "DefenseHud",
		ResetOnSpawn = false,
		DisplayOrder = 11, -- le filet passe au-dessus des boutons de menu quand il apparaît
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Aucun vol pendant une expédition (le serveur l'interdit) : alarme, filet et alerte sont masqués pour libérer l'écran.
	BaseUI.hideInExpedition(gui)

	-- Bandeau d'alerte : qui te vole, et le temps qui reste avant que la relique ne revienne toute seule.
	local banner = new("TextLabel", {
		Name = "StealAlert",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 78), -- centre, sous la rangée du haut (pièces, Rebirth)
		Size = UDim2.new(1, -472, 0, 56),
		BackgroundColor3 = COLOR_ALERT,
		BackgroundTransparency = 0,
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
		Visible = false,
	}, gui)
	rounded(banner, 6)
	BaseUI.brass(banner)
	new("UISizeConstraint", { MaxSize = Vector2.new(460, 56) }, banner)

	-- Filet (retour du 2026-12-22 : « boutons filet mal placés ») : il était posé sur les pièces et la colonne du Gouffre, sans réduction
	-- sur téléphone. Il prend maintenant la place de la colonne du Gouffre (à droite, sous les pièces, sous le pouce droit qui ne tient
	-- pas le joystick), et cette colonne se cache pendant un vol (attribut local NetShown, lu par PitUI). Porteur + UIScale comme le HUD.
	local netHolder = new("Frame", {
		Name = "NetHolder",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 90),
		Size = UDim2.fromOffset(180, 84),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	BaseUI.hugRight(gui, function(x)
		netHolder.Position = UDim2.new(1, x, 0, 90)
	end)
	local netScale = new("UIScale", {}, netHolder)
	local function fitNet()
		netScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitNet)
	fitNet()
	local netButton = new("TextButton", {
		Name = "NetButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLOR_ALERT,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.net"),
	}, netHolder)
	new("UIPadding", { PaddingLeft = UDim.new(0, 68) }, netButton)
	BaseUI.skinButton(netButton, "velours")
	BaseUI.icon(netButton, "net", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -60, 0.5, 0), -- padding gauche 68 -> x réel = 8
		Size = UDim2.fromOffset(60, 60),
	})
	new("UITextSizeConstraint", { MaxTextSize = 34 }, netButton)

	-- Alarme : en dernier dans la pile de gauche, pour ne jamais déplacer « Musée » et « Amis » sous le pouce. La pastille dit le temps ou le prix.
	local alarmHolder = BaseUI.stackLeft(gui, "AlarmHolder", 3)
	alarmHolder.Visible = false
	local alarm = BaseUI.roundButton(alarmHolder, {
		name = "AlarmButton",
		kind = "laiton",
		icon = "bell",
		label = text("ui.alarm"),
	})
	local alarmButton = alarm.button

	local lastNet = -math.huge
	local function useNet()
		local clock = os.clock()
		if clock - lastNet < PRESS_DEBOUNCE then
			return
		end
		lastNet = clock
		Remotes.get(Remotes.Names.UseNet):FireServer()
	end
	netButton.Activated:Connect(useNet)
	Gamepad.button("Net", netButton, Controls.Pad.net, useNet, "left", 48, netHolder)

	local lastAlarm = -math.huge
	alarmButton.Activated:Connect(function()
		local clock = os.clock()
		if clock - lastAlarm < PRESS_DEBOUNCE then
			return
		end
		lastAlarm = clock
		Remotes.get(Remotes.Names.ActivateAlarm):FireServer()
	end)

	local function number(name: string): number?
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else nil
	end

	local function refresh()
		local serverNow = workspace:GetServerTimeNow()

		-- Alerte et filet : seulement tant qu'un vol contre moi est en cours.
		local stealer = player:GetAttribute("StealerName")
		local stealUntil = number("StealUntil")
		local underAttack = type(stealer) == "string" and stealUntil ~= nil and stealUntil > serverNow
		banner.Visible = underAttack
		netHolder.Visible = underAttack
		if player:GetAttribute("NetShown") ~= underAttack then
			player:SetAttribute("NetShown", underAttack) -- local : PitUI cache sa colonne pendant ce temps
		end
		if underAttack then
			banner.Text = text("ui.stealAlert", stealer) .. "  " .. math.ceil((stealUntil :: number) - serverNow) .. "s"
		end

		-- Alarme : active (compte à rebours), gratuite, ou prix estimé (le serveur décide du vrai prix).
		local alarmUntil = number("AlarmUntil")
		-- Ménage du HUD (2026-12-20) : on ne vole que pendant la Nuit des Voleurs, le bouton n'apparaît que quand il sert.
		alarmHolder.Visible = BaseUI.tutorialDone()
			and HeistRules.alarmUseful(
				serverNow,
				Settings.Features.heistNight == true,
				alarmUntil ~= nil and alarmUntil > serverNow
			)
		local readyAt = number("AlarmReadyAt") or 0
		if alarmUntil ~= nil and alarmUntil > serverNow then
			alarm.setBadge(text("ui.alarmSeconds", math.ceil(alarmUntil - serverNow)), BaseUI.Colors.GREEN)
			alarm.setKind("vert")
			BaseUI.aura(alarmButton, false)
		elseif readyAt > serverNow then
			-- Délai de recharge après un bouclier : aucune réactivation possible, gratuite ou payante.
			alarm.setBadge(text("ui.alarmSeconds", math.ceil(readyAt - serverNow)), BaseUI.Colors.LOCKED)
			alarm.setKind("bois")
			BaseUI.aura(alarmButton, false)
		else
			local free = (number("AlarmFreeAt") or 0) <= serverNow
			alarm.setBadge(
				if free then nil else Format.number(AlarmRules.getPrice(number("IncomePerSecond") or 0)),
				BaseUI.Colors.BRASS_DARK
			)
			alarm.setKind("laiton")
			BaseUI.aura(alarmButton, free)
		end
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= REFRESH then
			elapsed = 0
			refresh()
		end
	end)
	refresh()
end

return DefenseUI
