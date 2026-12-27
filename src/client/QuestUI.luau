--!strict

-- Quêtes quotidiennes : fenêtre « mobile d'abord » avec trois lignes (icône, intitulé, BARRE de progression, récompense, bouton d'état) puis la ligne du bonus du jour (Fragments) et le compte à rebours
-- avant les prochaines quêtes. Tout est AFFICHAGE : la progression et les objectifs viennent d'attributs écrits par le serveur (QuestCount, Quest<i>Id / Progress / Target / Claimed,
-- QuestBonusClaimed, QuestDay) ; le client n'envoie que QuestClaim (indice) et QuestClaimBonus (sans paramètre), et le serveur vérifie tout. Le client lit l'heure du SERVEUR
-- (GetServerTimeNow) pour le compte à rebours seulement. S'ouvre en marchant sur la plaque « Quêtes » (BaseUI.bindPanel).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local QuestRules = require(ReplicatedStorage.Shared.QuestRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local QuestUI = {}

local player = Players.LocalPlayer

local WIDTH = 560
local HEIGHT = 424
local ROW_H = 80
local ROW_GAP = 6
local BONUS_H = 64
local BUTTON_W = 104

-- Icône (Config/Icons) selon l'événement compté.
local EVENT_ICON: { [string]: string } = {
	relicBought = "amphora",
	rareBought = "star",
	coinsEarned = "coin",
	relicSold = "bag",
	expedition = "chest",
	playMinutes = "bolt",
}

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

local function serverNow(): number
	return math.floor(workspace:GetServerTimeNow())
end

-- « 5 h 12 min » ou « 12 min ».
local function untilText(seconds: number): string
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes >= 60 then
		return text("daily.hours", math.floor(minutes / 60), minutes % 60)
	end
	return text("daily.minutes", minutes)
end

-- Une quête terminée et pas encore réclamée attend-elle ? (pour une pastille éventuelle)
function QuestUI.hasClaimable(): boolean
	for i = 1, number("QuestCount", 0) do
		local progress, target = number(`Quest{i}Progress`, 0), number(`Quest{i}Target`, 1)
		if progress >= target and player:GetAttribute(`Quest{i}Claimed`) ~= true then
			return true
		end
	end
	return false
end

function QuestUI.start()
	local gui = new("ScreenGui", {
		Name = "QuestGui",
		ResetOnSpawn = false,
		DisplayOrder = 17,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Pastille « quête prête » : petit bouton rond (livre) sous le cadeau de la récompense de connexion, visible seulement quand une quête terminée attend et que la fenêtre est fermée.
	-- Pas pendant le tutoriel. Ce n'est pas un bouton de menu du HUD (il ne se cache pas en mode plaques).
	-- Calque à part, SOUS les fenêtres (16) : sur iPhone elle couvrait les boutons du Catalogue.
	local badgeGui = new("ScreenGui", {
		Name = "QuestBadgeGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(badgeGui)
	local badgeButton = new("TextButton", {
		Name = "QuestButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -194, 0, 90), -- à GAUCHE de la colonne du Gouffre (180 px) : elle passait par-dessus ses boutons
		Size = UDim2.fromOffset(64, 64),
		Text = "",
		Visible = false,
	}, badgeGui)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badgeButton) -- avant skinButton : il garde ce coin rond
	BaseUI.hugRight(badgeGui, function(x)
		badgeButton.Position = UDim2.new(1, x - 188, 0, 90)
	end)
	BaseUI.skinButton(badgeButton, "vert")
	BaseUI.icon(badgeButton, "book", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
	})
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 2, 0, -2),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = C.BORDEAUX_LIGHT,
	}, badgeButton)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
	BaseUI.brass(dot, 1)

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = WIDTH,
		height = HEIGHT,
		title = text("quest.caption"),
		icon = "book",
		color = C.ORANGE,
	})

	local rows: { Frame } = {}
	for i = 1, Quests.perDay do
		local row = new("Frame", {
			Name = `Row{i}`,
			Position = UDim2.fromOffset(16, 8 + (i - 1) * (ROW_H + ROW_GAP)),
			Size = UDim2.new(1, -32, 0, ROW_H),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
		rows[i] = row
	end
	local bonusRow = new("Frame", {
		Name = "Bonus",
		Position = UDim2.fromOffset(16, 8 + Quests.perDay * (ROW_H + ROW_GAP) + 4),
		Size = UDim2.new(1, -32, 0, BONUS_H),
		BackgroundColor3 = C.PARCH_LIGHT,
	}, content)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, bonusRow)
	local resetLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -32, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 14,
		TextColor3 = C.INK_SOFT,
		Text = "",
	}, content)

	local function clear(parent: Instance)
		for _, child in parent:GetChildren() do
			if
				not (
					child:IsA("UICorner")
					or child:IsA("UIGradient")
					or child:IsA("UIStroke")
					or child.Name == "Pattern"
				)
			then
				child:Destroy()
			end
		end
	end

	-- Bouton d'état à droite d'une ligne : Réclamer (vert), Fait (laiton) ou cadenas (bois).
	local function stateButton(parent: Frame, state: string, onClaim: (() -> ())?)
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON_W, 44),
			TextSize = 17,
			Text = "",
		}, parent)
		if state == "claim" then
			button.Text = text("daily.claim")
			BaseUI.skinButton(button, "vert")
			if onClaim ~= nil then
				button.Activated:Connect(onClaim)
			end
		elseif state == "done" then
			button.Text = text("daily.claimed")
			BaseUI.skinButton(button, "laiton")
			button.Active = false
		else
			BaseUI.skinButton(button, "bois")
			BaseUI.buttonIcon(button, "lock", 26)
			button.Active = false
		end
	end

	local function rewardText(): string
		local band = QuestRules.bandFor(number("Rebirths", 0))
		local line = text("daily.reward.coins", band.coinMinutes)
		if band.fragments > 0 then
			line ..= "  +  " .. text("daily.reward.fragments", band.fragments)
		end
		return line
	end

	local function renderRow(i: number)
		local row = rows[i]
		clear(row)
		local id = player:GetAttribute(`Quest{i}Id`)
		if type(id) ~= "string" then
			row.Visible = false
			return
		end
		row.Visible = true
		local quest = QuestRules.getQuest(id)
		local progress, target = number(`Quest{i}Progress`, 0), math.max(1, number(`Quest{i}Target`, 1))
		local claimed = player:GetAttribute(`Quest{i}Claimed`) == true
		local complete = progress >= target
		local accent = if claimed then C.DISABLED elseif complete then C.FOREST else C.ORANGE
		new("UIStroke", { Color = accent, Thickness = if complete and not claimed then 3 else 1.5 }, row)

		BaseUI.icon(row, if quest ~= nil then EVENT_ICON[quest.event] or "star" else "star", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(48, 48),
			ImageTransparency = if claimed then 0.4 else 0,
		})
		local textLeft = 70
		local textRight = BUTTON_W + 22
		BaseUI.fit(
			new("TextLabel", {
				Position = UDim2.fromOffset(textLeft, 6),
				Size = UDim2.new(1, -(textLeft + textRight), 0, 22),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 18,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TEXT,
				Text = text(`quest.{id}`, Format.number(target)),
			}, row),
			11
		)

		-- Barre de progression : rail sombre, remplissage (tweené) et « x / y » au centre.
		local rail = new("Frame", {
			Position = UDim2.fromOffset(textLeft, 34),
			Size = UDim2.new(1, -(textLeft + textRight), 0, 20),
			BackgroundColor3 = C.PARCH_DARK,
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rail)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 1.5 }, rail)
		local ratio = math.clamp(progress / target, 0, 1)
		local fill = new("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = if complete then C.FOREST else C.BRASS,
		}, rail)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(ratio, 1),
		}):Play()
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 13,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.3,
			ZIndex = 3,
			Text = `{Format.number(math.min(progress, target))} / {Format.number(target)}`,
		}, rail)
		new("TextLabel", {
			Position = UDim2.fromOffset(textLeft, 58),
			Size = UDim2.new(1, -(textLeft + textRight), 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.SEPIA,
			Text = rewardText(),
		}, row)

		stateButton(row, if claimed then "done" elseif complete then "claim" else "locked", function()
			Remotes.get(Remotes.Names.QuestClaim):FireServer(i)
		end)
	end

	local function renderBonus()
		clear(bonusRow)
		local claimed = player:GetAttribute("QuestBonusClaimed") == true
		local count = number("QuestCount", 0)
		local allClaimed = count > 0
		for i = 1, count do
			if player:GetAttribute(`Quest{i}Claimed`) ~= true then
				allClaimed = false
			end
		end
		new(
			"UIStroke",
			{ Color = if claimed then C.DISABLED elseif allClaimed then C.FOREST else C.BRASS_DARK, Thickness = 2 },
			bonusRow
		)
		BaseUI.icon(bonusRow, "gem", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(44, 44),
			ImageTransparency = if claimed then 0.4 else 0,
		})
		BaseUI.fit(
			new("TextLabel", {
				Position = UDim2.fromOffset(70, 8),
				Size = UDim2.new(1, -(70 + BUTTON_W + 22), 0, 24),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 18,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TEXT,
				Text = text("quest.bonus"),
			}, bonusRow),
			11
		)
		BaseUI.fit(
			new("TextLabel", {
				Position = UDim2.fromOffset(70, 34),
				Size = UDim2.new(1, -(70 + BUTTON_W + 22), 0, 20),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.SEPIA,
				Text = text("daily.reward.fragments", Quests.allDoneFragments),
			}, bonusRow),
			10
		)
		stateButton(bonusRow, if claimed then "done" elseif allClaimed then "claim" else "locked", function()
			Remotes.get(Remotes.Names.QuestClaimBonus):FireServer()
		end)
	end

	local function renderCountdown()
		resetLabel.Text = text("quest.resetIn", untilText(DailyRules.secondsToNextDay(serverNow())))
	end

	local function refresh()
		for i = 1, Quests.perDay do
			renderRow(i)
		end
		renderBonus()
		renderCountdown()
	end

	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local function refreshBadge()
		-- Pas pendant le tutoriel : un nouveau joueur n'a qu'une chose à faire à la fois.
		badgeButton.Visible = QuestUI.hasClaimable() and not dim.Visible and number("TutorialStep", 1) > #Tutorial.Steps
	end
	local function open()
		dim.Visible = true
		refresh()
		refreshBadge()
	end
	badgeButton.Activated:Connect(open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshBadge)
	-- Enregistrement auprès de BaseUI (ouverture par plaque, les autres boutons du HUD se cachent pendant que la fenêtre est ouverte). Bouton fantôme : aucun bouton de HUD pour les quêtes.
	local hudProxy = new("TextButton", { Name = "QuestHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("quests", dim, hudProxy, open)

	-- Les attributs arrivent par rafales (une progression change plusieurs attributs) : un seul rafraîchissement par image, et seulement si la fenêtre est ouverte.
	local pending = false
	local function scheduleRefresh()
		if pending or not dim.Visible then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if dim.Visible then
				refresh()
			end
		end)
	end
	local names = { "QuestCount", "QuestBonusClaimed", "QuestDay", "Rebirths" }
	for i = 1, Quests.perDay do
		table.insert(names, `Quest{i}Id`)
		table.insert(names, `Quest{i}Progress`)
		table.insert(names, `Quest{i}Target`)
		table.insert(names, `Quest{i}Claimed`)
	end
	for _, name in names do
		player:GetAttributeChangedSignal(name):Connect(scheduleRefresh)
		player:GetAttributeChangedSignal(name):Connect(refreshBadge)
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshBadge) -- la pastille peut apparaître dès la fin du tutoriel
	refreshBadge()

	-- Compte à rebours : une fois par seconde, seulement pendant que la fenêtre est ouverte.
	task.spawn(function()
		while true do
			task.wait(1)
			if dim.Visible then
				renderCountdown()
			end
		end
	end)
end

return QuestUI
