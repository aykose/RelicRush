--!strict

-- Bannière des événements de serveur (Heure Dorée, pluie de météorites…) et petit message quand le bonus d'amis augmente. Tout est AFFICHAGE : le serveur publie l'événement en cours dans
-- les attributs de Workspace (ServerEvent = id, ServerEventUntil = os.time() de fin) et le bonus d'amis dans l'attribut du joueur (FriendBonus) ; le client n'envoie rien. Le compte à
-- rebours lit l'heure du SERVEUR (GetServerTimeNow). Placée en haut au centre ; cachée pendant le tutoriel (un nouveau joueur n'a qu'une chose à faire à la fois).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local EventUI = {}

local player = Players.LocalPlayer

local ANNOUNCE_SECONDS = 7
local ICONS: { [string]: string } = { goldenHour = "coin", meteorShower = "star", heist = "bolt", midnight = "clock" }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function definitionOf(id: any): Events.EventDef?
	if type(id) ~= "string" then
		return nil
	end
	for _, definition in Events.List do
		if definition.id == id then
			return definition
		end
	end
	return nil
end

-- « 4:32 » (secondes restantes, jamais négatif).
local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

function EventUI.start()
	local gui = new("ScreenGui", {
		Name = "EventGui",
		ResetOnSpawn = false,
		DisplayOrder = 7,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Bannière d'événement.
	local banner = new("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(330, 58),
		BackgroundColor3 = C.WHITE,
		Visible = false,
	}, gui)
	ScreenFlow.stack(banner, 2) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (événement)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, banner)
	local bannerScale = new("UIScale", { Scale = 1 }, banner)
	local gradient = new("UIGradient", { Rotation = 90 }, banner)
	BaseUI.brass(banner, 2)
	local icon = BaseUI.icon(banner, "coin", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(42, 42),
	})
	local titleLabel = new("TextLabel", {
		Position = UDim2.fromOffset(58, 5),
		Size = UDim2.new(1, -140, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 21,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, banner)
	BaseUI.fit(titleLabel, 12)
	local descLabel = new("TextLabel", {
		Position = UDim2.fromOffset(58, 32),
		Size = UDim2.new(1, -140, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 14,
		TextColor3 = C.INK,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, banner)
	BaseUI.fit(descLabel, 9)
	local timerLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(70, 34),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 26,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, banner)

	-- Message du bonus d'amis (3 s), sous la bannière.
	local toast = new("Frame", {
		Name = "FriendToast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(300, 38),
		BackgroundColor3 = C.OUTLINE,
		BackgroundTransparency = 0.12,
		Visible = false,
	}, gui)
	ScreenFlow.stack(toast, 6) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (message d'événement)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, toast)
	BaseUI.brass(toast, 1.5)
	BaseUI.icon(toast, "friends", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
	})
	local toastLabel = new("TextLabel", {
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -48, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		TextColor3 = C.WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, toast)
	BaseUI.fit(toastLabel, 10)

	-- Annonce en grand quelques secondes, puis une seule petite ligne (l'effet et le temps restant) : le haut de l'écran reste libre.
	-- À minuit, le panneau 3D du Gouffre annonce déjà tout : petite ligne tout de suite.
	local function setCompact(compact: boolean)
		banner.Size = if compact then UDim2.fromOffset(250, 36) else UDim2.fromOffset(330, 58)
		titleLabel.Visible = not compact
		descLabel.Position = if compact then UDim2.fromOffset(40, 0) else UDim2.fromOffset(58, 32)
		descLabel.Size = if compact then UDim2.new(1, -100, 1, 0) else UDim2.new(1, -140, 0, 20)
		timerLabel.TextSize = if compact then 18 else 26
		icon.Size = if compact then UDim2.fromOffset(26, 26) else UDim2.fromOffset(42, 42)
	end

	local shownId: string? = nil

	local function tutorialDone(): boolean
		local step = player:GetAttribute("TutorialStep")
		return type(step) == "number" and step > #Tutorial.Steps
	end

	local function refresh()
		local definition = definitionOf(workspace:GetAttribute("ServerEvent"))
		local untilTime = workspace:GetAttribute("ServerEventUntil")
		local remaining = if type(untilTime) == "number" then untilTime - workspace:GetServerTimeNow() else 0
		if definition == nil or remaining <= 0 or not tutorialDone() then
			banner.Visible = false
			shownId = nil
			return
		end
		titleLabel.Text = text(definition.nameKey)
		descLabel.Text = text(definition.descKey)
		timerLabel.Text = clock(remaining)
		icon.Image = Icons.get(ICONS[definition.id] or "star")
		gradient.Color = ColorSequence.new(definition.color:Lerp(C.WHITE, 0.3), definition.color)
		if shownId ~= definition.id then
			shownId = definition.id
			banner.Visible = true
			setCompact(definition.id == "midnight")
			task.delay(ANNOUNCE_SECONDS, function()
				if shownId == definition.id then
					setCompact(true)
				end
			end)
			-- Apparition « pop » (une seule fois par événement).
			bannerScale.Scale = 0.6
			TweenService
				:Create(
					bannerScale,
					TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				)
				:Play()
		end
	end

	workspace:GetAttributeChangedSignal("ServerEvent"):Connect(refresh)
	workspace:GetAttributeChangedSignal("ServerEventUntil"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refresh)

	-- Bonus d'amis : un message quand il AUGMENTE (un ami arrive), jamais quand il baisse.
	local lastBonus = 0
	local toastToken = 0
	player:GetAttributeChangedSignal("FriendBonus"):Connect(function()
		local bonus = player:GetAttribute("FriendBonus")
		if type(bonus) ~= "number" then
			return
		end
		if bonus > lastBonus then
			toastToken += 1
			local mine = toastToken
			toastLabel.Text = text("ui.friendBonus", math.floor(bonus * 100 + 0.5))
			toast.Visible = true
			task.delay(3, function()
				if toastToken == mine then
					toast.Visible = false
				end
			end)
		end
		lastBonus = bonus
	end)

	-- Compte à rebours : une fois par seconde, seulement pendant qu'un événement est affiché.
	task.spawn(function()
		while true do
			task.wait(1)
			if banner.Visible then
				refresh()
			end
		end
	end)
	refresh()
end

return EventUI
