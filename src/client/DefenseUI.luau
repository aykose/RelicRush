--!strict

-- Interface de défense, mobile d'abord : bandeau d'alerte et gros bouton FILET pendant qu'on te vole, et bouton ALARME
-- avec son état (active, gratuite, ou prix). Tout vient d'attributs écrits par le serveur (affichage seulement) ; le
-- client n'envoie que des intentions (UseNet, ActivateAlarm) que le serveur contrôle (distance, cadence, prix, recharge).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AlarmRules = require(ReplicatedStorage.Shared.AlarmRules)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local REFRESH = 0.2 -- secondes entre deux mises à jour de l'affichage
local PRESS_DEBOUNCE = 0.3

local BaseUI = require(script.Parent.BaseUI)

local COLOR_PANEL = Color3.fromRGB(40, 29, 23)
local COLOR_ALERT = Color3.fromRGB(128, 38, 52)
local COLOR_ALARM_ON = Color3.fromRGB(36, 104, 78)
local COLOR_TEXT = Color3.fromRGB(243, 234, 214)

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
		Name = "DefenseHud",
		ResetOnSpawn = false,
		DisplayOrder = 11, -- le filet passe au-dessus des boutons de menu quand il apparaît
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Aucun vol pendant une expédition (le serveur l'interdit) : alarme, filet et alerte sont masqués pour libérer l'écran.
	RunService.Heartbeat:Connect(function()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end)

	-- Bandeau d'alerte : qui te vole, et le temps qui reste avant que la relique ne revienne toute seule.
	local banner = new("TextLabel", {
		Name = "StealAlert",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 78), -- centre, sous la rangée du haut (pièces, Rebirth)
		Size = UDim2.new(1, -472, 0, 56),
		BackgroundColor3 = COLOR_ALERT,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBlack,
		TextSize = 22,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
		Visible = false,
	}, gui)
	rounded(banner, 12)
	BaseUI.brass(banner)
	new("UISizeConstraint", { MaxSize = Vector2.new(460, 56) }, banner)

	-- Filet : gros bouton colonne droite, sous Rebirth (loin du joystick en bas à gauche et du saut en bas à droite), visible seulement pendant un vol.
	local netButton = new("TextButton", {
		Name = "NetButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 62),
		Size = UDim2.fromOffset(150, 84),
		BackgroundColor3 = COLOR_ALERT,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.net"),
		Visible = false,
	}, gui)
	rounded(netButton, 18)
	BaseUI.brass(netButton, 3)
	new("UITextSizeConstraint", { MaxTextSize = 40 }, netButton)

	-- Alarme : colonne gauche, sous le bouton Maison.
	local alarmButton = new("TextButton", {
		Name = "AlarmButton",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(12, 108),
		Size = UDim2.fromOffset(126, 46),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.alarm"),
	}, gui)
	rounded(alarmButton, 14)
	BaseUI.brass(alarmButton)
	new("UITextSizeConstraint", { MaxTextSize = 22 }, alarmButton)

	local lastNet = -math.huge
	netButton.Activated:Connect(function()
		local clock = os.clock()
		if clock - lastNet < PRESS_DEBOUNCE then
			return
		end
		lastNet = clock
		Remotes.get(Remotes.Names.UseNet):FireServer()
	end)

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
		netButton.Visible = underAttack
		if underAttack then
			banner.Text = text("ui.stealAlert", stealer) .. "  " .. math.ceil((stealUntil :: number) - serverNow) .. "s"
		end

		-- Alarme : active (compte à rebours), gratuite, ou prix estimé (le serveur décide du vrai prix).
		local alarmUntil = number("AlarmUntil")
		if alarmUntil ~= nil and alarmUntil > serverNow then
			alarmButton.Text = text("ui.alarmActive", math.ceil(alarmUntil - serverNow))
			alarmButton.BackgroundColor3 = COLOR_ALARM_ON
			alarmButton.BackgroundTransparency = 0
		elseif (number("AlarmReadyAt") or 0) > serverNow then
			-- Délai de recharge après un bouclier : aucune réactivation possible, gratuite ou payante.
			alarmButton.Text = text("ui.alarmCooldown", math.ceil((number("AlarmReadyAt") :: number) - serverNow))
			alarmButton.BackgroundColor3 = COLOR_PANEL
			alarmButton.BackgroundTransparency = 0.5
		else
			local freeAt = number("AlarmFreeAt") or 0
			if freeAt <= serverNow then
				alarmButton.Text = text("ui.alarmFree")
			else
				alarmButton.Text =
					text("ui.alarmPrice", Format.number(AlarmRules.getPrice(number("IncomePerSecond") or 0)))
			end
			alarmButton.BackgroundColor3 = COLOR_PANEL
			alarmButton.BackgroundTransparency = 0.2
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
