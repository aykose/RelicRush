--!strict

-- Récompense de connexion (thème musée) : sept cases (jours 1 à 7), la case du jour à réclamer, un gros bouton « Réclamer » et le compte à rebours jusqu'à la prochaine. Tout est AFFICHAGE :
-- le jour du cycle (DailyNext) et le dernier jour réclamé (DailyLastDay) viennent d'attributs écrits par le serveur ; le client n'envoie que DailyClaim (sans paramètre) et le serveur vérifie
-- tout. Le client lit l'heure du SERVEUR (GetServerTimeNow) pour l'affichage seulement. La fenêtre s'ouvre toute seule une fois par session quand une récompense attend (le tutoriel fini) ;
-- un petit bouton « cadeau » reste visible tant qu'elle n'est pas réclamée. Conception 620 x 372, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local DailyUI = {}

local player = Players.LocalPlayer

local CELL_HEIGHT = 84
local CELL_GAP = 8

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

local function rewardText(reward: DailyReward.Reward): string
	if reward.kind == "coins" then
		return text("daily.reward.coins", reward.minutes or 0)
	elseif reward.kind == "tickets" then
		return text("daily.reward.tickets", reward.count or 0)
	elseif reward.kind == "luck" then
		return text("daily.reward.luck", reward.minutes or 0)
	elseif reward.kind == "fragments" then
		return text("daily.reward.fragments", reward.count or 0)
	end
	return text("daily.reward.crate", reward.count or 0)
end

-- « 5 h 12 min » ou « 12 min ».
local function untilText(seconds: number): string
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes >= 60 then
		return text("daily.hours", math.floor(minutes / 60), minutes % 60)
	end
	return text("daily.minutes", minutes)
end

-- Heure du serveur (secondes UTC), pour l'affichage seulement.
local function serverNow(): number
	return math.floor(workspace:GetServerTimeNow())
end

-- Une récompense attend-elle ? (les attributs du serveur doivent être arrivés)
local function available(): boolean
	local last = player:GetAttribute("DailyLastDay")
	return type(last) == "number" and DailyRules.dayNumber(serverNow()) > last
end

function DailyUI.start()
	local gui = new("ScreenGui", {
		Name = "DailyGui",
		ResetOnSpawn = false,
		DisplayOrder = 17,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Petit bouton « cadeau » : visible seulement quand une récompense attend et que la fenêtre est fermée. Ce n'est pas un bouton de menu du HUD (il ne se cache pas en mode plaques).
	local giftButton = new("TextButton", {
		Name = "DailyButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 208),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.Merriweather,
		TextSize = 14,
		TextWrapped = true,
		Text = text("ui.daily"),
		Visible = false,
	}, gui)
	BaseUI.skinButton(giftButton, "vert")

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 372),
	}, dim)
	BaseUI.parchment(panel)
	local fitScale = new("UIScale", {}, panel)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.96 / 620, size.Y * 0.84 / 372), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.Font = props.Font or Enum.Font.Merriweather
		props.TextColor3 = props.TextColor3 or C.INK
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	label(panel, {
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 12,
		TextColor3 = C.SEPIA,
		Text = string.upper(text("daily.caption")),
	})
	label(panel, {
		Position = UDim2.fromOffset(24, 30),
		Size = UDim2.fromOffset(480, 38),
		TextSize = 28,
		Text = text("daily.title"),
	})
	local closeButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(36, 36),
		TextSize = 20,
		Text = "X",
	}, panel)
	BaseUI.skinButton(closeButton, "velours")

	-- Sept cases : 4 sur la première rangée, puis les jours 5 et 6 et un jour 7 double (la caisse).
	local cellWidth = (572 - 3 * CELL_GAP) / 4
	local cells: { Frame } = {}
	for day = 1, DailyReward.cycleLength do
		local row = if day <= 4 then 0 else 1
		local column = if day <= 4 then day - 1 else day - 5
		local frame = new("Frame", {
			Position = UDim2.fromOffset(24 + column * (cellWidth + CELL_GAP), 80 + row * (CELL_HEIGHT + CELL_GAP)),
			Size = UDim2.fromOffset(
				if day == DailyReward.cycleLength then cellWidth * 2 + CELL_GAP else cellWidth,
				CELL_HEIGHT
			),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, frame)
		cells[day] = frame
	end

	local claimButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 264),
		Size = UDim2.fromOffset(300, 52),
		TextSize = 20,
		Text = text("daily.claim"),
	}, panel)
	BaseUI.skinButton(claimButton, "vert")
	local noteLabel = label(panel, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 324),
		Size = UDim2.fromOffset(572, 34),
		Font = Enum.Font.Garamond,
		TextSize = 16,
		TextColor3 = C.INK_SOFT,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("daily.note"),
	})
	_ = noteLabel

	-- Remplit les cases selon l'état (jamais plus de 7 cases : on reconstruit leur contenu seulement quand l'état change).
	local function renderCells()
		local nextDay = number("DailyNext", 1)
		local canClaim = available()
		-- Jours déjà faits : ceux avant `nextDay`, ou tout le cycle si le jour 7 vient d'être réclamé aujourd'hui.
		local doneCount = nextDay - 1
		if not canClaim and nextDay == 1 and number("DailyLastDay", 0) > 0 then
			doneCount = DailyReward.cycleLength
		end
		for day, frame in cells do
			for _, child in frame:GetChildren() do
				if not child:IsA("UICorner") then
					child:Destroy()
				end
			end
			local reward = DailyRules.rewardAt(day)
			local done = day <= doneCount
			local isToday = canClaim and day == nextDay
			frame.BackgroundColor3 = if isToday then C.FOREST elseif done then C.PARCH_DARK else C.PARCH_LIGHT
			BaseUI.brass(frame, if isToday then 2.5 else 1.5, C.BRASS)
			label(frame, {
				Position = UDim2.fromOffset(6, 4),
				Size = UDim2.new(1, -12, 0, 18),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = if isToday then C.BRASS_LIGHT else C.SEPIA,
				Text = string.upper(text("daily.day", day)),
			})
			if reward ~= nil then
				label(frame, {
					Position = UDim2.fromOffset(6, 24),
					Size = UDim2.new(1, -12, 0, 36),
					Font = Enum.Font.Garamond,
					TextSize = 17,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextColor3 = if isToday then C.PARCH elseif done then C.SEPIA else C.INK,
					Text = rewardText(reward),
				})
			end
			label(frame, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -5),
				Size = UDim2.new(1, -12, 0, 18),
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = if isToday then C.PARCH else C.SEPIA,
				Text = if done then text("daily.claimed") elseif isToday then text("daily.today") else "",
			})
		end
	end

	-- Bouton principal : « Réclamer » (vert) ou le compte à rebours (éteint).
	local function renderButton()
		if available() then
			claimButton.Text = text("daily.claim")
			BaseUI.skinButton(claimButton, "vert")
		else
			claimButton.Text = text("daily.nextIn", untilText(DailyRules.secondsToNextDay(serverNow())))
			BaseUI.skinButton(claimButton, "bois")
		end
	end

	local function refreshGift()
		giftButton.Visible = available() and not dim.Visible
	end

	local function refresh()
		renderCells()
		renderButton()
		refreshGift()
	end

	claimButton.Activated:Connect(function()
		if available() then
			Remotes.get(Remotes.Names.DailyClaim):FireServer()
		end
	end)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)

	local function open()
		dim.Visible = true
		refresh()
	end
	giftButton.Activated:Connect(open)
	-- Enregistrement auprès de BaseUI (ouverture par plaque, les autres boutons du HUD se cachent pendant que la fenêtre est ouverte). On lui passe un bouton FANTÔME : BaseUI force
	-- la visibilité des boutons enregistrés (cachés en mode plaques), alors que le bouton cadeau doit rester visible tant qu'une récompense attend.
	local hudProxy = new("TextButton", { Name = "DailyHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("daily", dim, hudProxy, open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshGift)

	for _, name in { "DailyNext", "DailyLastDay" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end

	-- Ouverture automatique : une seule fois par session, quand une récompense attend et que le tutoriel est terminé (ou sauté). Le compte à rebours et le passage de minuit sont suivis à 1 Hz
	-- seulement pendant que la fenêtre est ouverte ; le bouton cadeau se met à jour toutes les 20 s.
	task.spawn(function()
		local autoOpened = false
		while true do
			if dim.Visible then
				renderButton()
			elseif not autoOpened and available() and number("TutorialStep", 1) > #Tutorial.Steps then
				autoOpened = true
				open()
			end
			if not dim.Visible then
				refreshGift()
			end
			task.wait(if dim.Visible then 1 else 20)
		end
	end)
	refresh()
end

return DailyUI
