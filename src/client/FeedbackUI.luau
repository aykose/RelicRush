--!strict

-- Retour et célébration (analyse du 2026-11-14 : le jeu n'avait qu'un son et aucun retour à l'achat). Ce module ne fait QUE de l'affichage et du son, à partir de messages du serveur
-- (RelicBought, RebirthDone, Milestone, Notify) et d'attributs du joueur ; il n'envoie rien (sauf l'ouverture locale de la boutique) et ne décide de rien.
--   * retour d'achat : son selon la rareté, nom, revenu gagné, « Première Rare ! », « Nouveau au Catalogue ! », mutation ;
--   * paliers de revenu (10, 100, 1 000 pièces/s...), set du Catalogue complété ;
--   * écran de célébration du Rebirth ;
--   * sons des messages du serveur (Config/Sounds.ByNotify) ;
--   * objectif court sous les pièces (prochaine rareté, ou Rebirth) ;
--   * bouton « Pack de pièces » proposé quand un achat est refusé faute de pièces.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local RebirthGains = require(script.Parent.RebirthGains)
local ConveyorView = require(script.Parent.ConveyorView)
local PitWingUI = require(script.Parent.PitWingUI)
local RebirthUI = require(script.Parent.RebirthUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local C = BaseUI.Colors
local new = BaseUI.new

local RARE_ORDER = 3 -- à partir de cette rareté (Rare), le retour d'achat est plus fort
local EPIC_ORDER = 5 -- à partir de cette rareté (Légendaire), fanfare

local FeedbackUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function tutorialDone(): boolean
	local step = player:GetAttribute("TutorialStep")
	return type(step) == "number" and step > #Tutorial.Steps
end

local function inExpedition(): boolean
	return player:GetAttribute("ExpeditionState") == "inExpedition"
end

function FeedbackUI.start()
	local gui = new("ScreenGui", {
		Name = "FeedbackGui",
		ResetOnSpawn = false,
		DisplayOrder = 12,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Message de retour (achat, palier, set) : une seule plaque réutilisée, qui apparaît en « pop » sous les messages du haut, puis s'efface. Un nouveau message remplace l'ancien.
	local pop = new("Frame", {
		Name = "Pop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(300, 62),
		BackgroundColor3 = C.OUTLINE,
		BackgroundTransparency = 0.12,
		Visible = false,
	}, gui)
	ScreenFlow.stack(pop, 5) -- pile du haut : sous la bulle du tutoriel et les bandeaux, jamais par-dessus
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, pop)
	local popStroke =
		new("UIStroke", { Color = C.GOLD_LIGHT, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pop)
	local popScale = new("UIScale", { Scale = 1 }, pop)
	local popTitle = new("TextLabel", {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.3,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, pop)
	local popSub = new("TextLabel", {
		Position = UDim2.fromOffset(8, 34),
		Size = UDim2.new(1, -16, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 15,
		TextColor3 = C.GOLD_LIGHT,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, pop)
	local popToken = 0
	local function showPop(title: string, sub: string, color: Color3)
		popToken += 1
		local token = popToken
		ScreenFlow.show("feedback", function(done)
			if token ~= popToken then
				done() -- un message plus récent a pris la place
				return
			end
			popTitle.Text = title
			popTitle.TextColor3 = BaseUI.readable(color)
			popSub.Text = sub
			popStroke.Color = color
			pop.Visible = true
			popScale.Scale = 0.6
			pop.BackgroundTransparency = 0.12
			popTitle.TextTransparency = 0
			popSub.TextTransparency = 0
			TweenService
				:Create(popScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
			task.delay(Settings.UI.buyPopSeconds, function()
				local fade = TweenInfo.new(0.35)
				TweenService:Create(pop, fade, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(popTitle, fade, { TextTransparency = 1 }):Play()
				TweenService:Create(popSub, fade, { TextTransparency = 1 }):Play()
				task.delay(0.4, function()
					pop.Visible = false
					done()
				end)
			end)
		end, { priority = ScreenFlow.Priority.feedback, maxWait = 4, replace = true })
	end

	-- Retour d'achat.
	Remotes.get(Remotes.Names.RelicBought).OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.itemId) ~= "string" then
			return
		end
		local mutationId = if type(payload.mutationId) == "string" then payload.mutationId else nil
		local description = ConveyorView.describe({ itemId = payload.itemId, mutationId = mutationId })
		local rarity = RelicInfo.getItemRarity(payload.itemId)
		if description == nil or rarity == nil then
			return
		end
		local extras: { string } = {}
		if RelicInfo.isVariant(payload.itemId) then
			table.insert(extras, text("secret.variant"))
		end
		if mutationId ~= nil then
			local mutation = RelicInfo.getMutation(mutationId)
			if mutation ~= nil then
				table.insert(extras, text("ui.bought.mutation", text(mutation.nameKey), mutation.multiplier))
			end
		end
		if payload.newRarity == true then
			table.insert(extras, text("ui.bought.firstRarity", text(rarity.nameKey)))
		end
		if payload.newCodex == true then
			table.insert(extras, text("ui.bought.newCodex"))
		end
		local sub = text("ui.perSecondPlus", Format.number(description.income))
		if #extras > 0 then
			sub = sub .. "  ·  " .. table.concat(extras, "  ·  ")
		end
		showPop(description.name, sub, description.color)
		local strong = mutationId ~= nil or payload.newRarity == true
		BaseUI.play(
			if rarity.order >= EPIC_ORDER then "epic" elseif rarity.order >= RARE_ORDER or strong then "rare" else "buy"
		)
	end)

	-- Set du Catalogue complété.
	Remotes.get(Remotes.Names.Milestone).OnClientEvent:Connect(function(kind: any, a: any, b: any)
		if kind == "codexSet" and type(a) == "string" and type(b) == "number" then
			local wingName = a
			for _, wing in Wings.List do
				if wing.id == a then
					wingName = text(wing.nameKey)
				end
			end
			showPop(
				text("ui.milestone.codexTitle"),
				text("ui.milestone.codexSub", wingName, math.floor(b * 100 + 0.5)),
				C.GOLD_LIGHT
			)
			BaseUI.play("milestone")
		end
	end)

	-- Paliers de revenu : seulement vers le HAUT et seulement après l'arrivée (le premier relevé fixe la référence, rien n'est fêté pour ce qu'on avait déjà).
	local maxIncome: number? = nil
	local function checkIncome()
		local income = player:GetAttribute("IncomePerSecond")
		if type(income) ~= "number" then
			return
		end
		if maxIncome == nil then
			maxIncome = income
			return
		end
		local previous = maxIncome :: number
		if income <= previous then
			return
		end
		maxIncome = income
		local crossed: number? = nil
		for _, milestone in Settings.UI.incomeMilestones do
			if previous < milestone and income >= milestone then
				crossed = milestone
			end
		end
		if crossed ~= nil and tutorialDone() then
			showPop(
				text("ui.milestone.incomeTitle"),
				text("ui.milestone.incomeSub", Format.number(crossed)),
				C.GOLD_LIGHT
			)
			BaseUI.play("milestone")
		end
	end
	player:GetAttributeChangedSignal("IncomePerSecond"):Connect(checkIncome)
	task.delay(4, checkIncome) -- le premier relevé après l'arrivée sert de référence

	-- Sons des messages du serveur.
	local notifyRemote = Remotes.get(Remotes.Names.Notify)

	-- Célébration du Rebirth.
	local celebration: ScreenGui? = nil
	Remotes.get(Remotes.Names.RebirthDone).OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.level) ~= "number" then
			return
		end
		if celebration ~= nil then
			celebration:Destroy()
		end
		local modalGui, card = BaseUI.modal("RebirthCelebrationGui", player:WaitForChild("PlayerGui"), {
			width = 380,
			height = 380,
			accent = C.GOLD,
			accentLight = C.GOLD_LIGHT,
			title = text("ui.rebirthDone.title", payload.level),
		}, 0.1)
		celebration = modalGui
		-- Les mêmes cases que dans la fenêtre du Rebirth : ce qu'on vient de gagner, sans phrase.
		local grid = new("Frame", {
			Position = UDim2.fromOffset(24, 74),
			Size = UDim2.fromOffset(332, 200),
			BackgroundTransparency = 1,
		}, card)
		RebirthGains.draw(grid, RebirthGains.list(payload.level), 3, 332, 200)
		local gift = RebirthRules.giftAt(payload.level)
		new("TextLabel", {
			Position = UDim2.fromOffset(20, 278),
			Size = UDim2.new(1, -40, 0, 24),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 17,
			TextColor3 = C.TEXT,
			Text = text("ui.rebirthDone.workshop"),
			Visible = gift ~= nil and gift.gangues ~= nil,
		}, card)
		local bar = BaseUI.buttonBar(card, 48)
		BaseUI.button(bar, text("ui.rebirthDone.ok"), true, 1, 1).Activated:Connect(function()
			modalGui:Destroy()
			if celebration == modalGui then
				celebration = nil
			end
		end)
		BaseUI.play("rebirth")
	end)

	notifyRemote.OnClientEvent:Connect(function(key: any)
		if type(key) ~= "string" then
			return
		end
		local soundName = (Sounds.ByNotify :: { [string]: string })[key]
		if soundName == nil and string.sub(key, 1, 4) == "err." then
			soundName = Sounds.ErrorSound
		end
		if soundName ~= nil then
			BaseUI.play(soundName)
		end
	end)

	-- Objectif court, sous les pièces : la prochaine rareté jamais obtenue, sinon le Rebirth. Calculé une fois par seconde à partir d'attributs ; vide pendant le tutoriel et en expédition.
	local goal = new("TextLabel", {
		Name = "Goal",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 61),
		Size = UDim2.fromOffset(238, 24), -- laisse la bulle du haut au centre exact sur téléphone
		BackgroundColor3 = C.OUTLINE,
		BackgroundTransparency = 0.3,
		Font = Enum.Font.FredokaOne,
		TextSize = 12,
		TextColor3 = C.GOLD_LIGHT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, goal)
	BaseUI.hugRight(gui, function(x)
		goal.Position = UDim2.new(1, x, 0, 61) -- juste sous les pièces
	end)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, goal)
	local offerShown = false -- « + Pièces » prend la place de l'objectif
	local function refreshGoal()
		if offerShown then
			goal.Visible = false
			return
		end
		local coinsValue = player:GetAttribute("Coins")
		-- Un seul objectif à la fois : cette ligne attend la fin de ceux du début (GoalUI, 2026-12-31).
		local goalStep = player:GetAttribute("GoalStep")
		local starting = type(goalStep) ~= "number" or goalStep <= #Goals.List
		if starting or inExpedition() or not tutorialDone() or type(coinsValue) ~= "number" then
			goal.Visible = false
			return
		end
		local coins = coinsValue :: number
		local rebirths = tonumber(player:GetAttribute("Rebirths")) or 0
		local threshold = RebirthRules.threshold(rebirths)
		local highest = 0
		local codexText = player:GetAttribute("Codex")
		if type(codexText) == "string" then
			for itemId in CodexRules.decode(codexText) do
				local rarity = RelicInfo.getItemRarity(itemId)
				if rarity ~= nil and rarity.order > highest and not RelicInfo.isUnique(itemId) then
					highest = rarity.order
				end
			end
		end
		local message: string
		local target: Relics.Rarity? = nil
		for _, rarity in Relics.Rarities do
			if rarity.order == highest + 1 and rarity.order <= EPIC_ORDER then
				target = rarity
			end
		end
		-- Bug du 2026-12-22 : « Rebirth disponible » s'affichait avec les pièces seulement, alors qu'une relique exigée manquait.
		local evaluation = RebirthRules.evaluate(RebirthUI.readAllRecords(), rebirths)
		local relicsReady = coins >= threshold and evaluation.ok
		local otherWing = RebirthRules.wingToChoose(evaluation, PitWingUI.current(), rebirths)
		if otherWing ~= nil then
			message = text("ui.goal.wing", PitWingUI.wingName(otherWing))
		elseif coins >= threshold and relicsReady then
			message = text("ui.goal.rebirthReady")
		elseif coins >= threshold then
			message = text("ui.goal.rebirthRelics")
		elseif target ~= nil then
			message = if coins >= target.price
				then text("ui.goal.rarityReady", text(target.nameKey))
				else text("ui.goal.rarity", text(target.nameKey), Format.number(target.price - coins))
		else
			message = text("ui.goal.rebirth", Format.number(threshold - coins))
		end
		goal.Text = message
		goal.Visible = true
	end
	for _, name in { "Coins", "Codex", "Rebirths", "TutorialStep", "ExpeditionState", "GoalStep" } do
		player:GetAttributeChangedSignal(name):Connect(refreshGoal)
	end
	PitWingUI.changed:Connect(refreshGoal)
	refreshGoal()

	-- Achat refusé faute de pièces : un raccourci vers les packs de pièces, au moment où le joueur en a envie (jamais pendant le tutoriel ni en expédition, au plus une fois par 2 minutes).
	local offer = new("TextButton", {
		Name = "CoinOffer",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(136, 28), -- juste sous les pièces (à la place de l'objectif), jamais au milieu de l'écran
		ZIndex = 5,
		Font = Enum.Font.FredokaOne,
		TextSize = 18,
		Text = text("ui.offer.coins"),
		Visible = false,
	}, gui)
	BaseUI.skinButton(offer, "vert")
	BaseUI.buttonIcon(offer, "coin", 22, -48)
	BaseUI.insetText(offer, 24)
	BaseUI.aura(offer, true)
	BaseUI.hugRight(gui, function(x)
		offer.Position = UDim2.new(1, x, 0, 57)
	end)
	offer:GetPropertyChangedSignal("Visible"):Connect(function()
		offerShown = offer.Visible
		refreshGoal()
	end)
	local lastOffer = -math.huge
	local offerToken = 0
	offer.Activated:Connect(function()
		offer.Visible = false
		BaseUI.openPanel("shop")
	end)
	notifyRemote.OnClientEvent:Connect(function(key: any)
		if key ~= "err.notEnoughCoins" or not tutorialDone() or inExpedition() then
			return
		end
		if os.clock() - lastOffer < Settings.UI.coinOfferEvery then
			return
		end
		lastOffer = os.clock()
		offerToken += 1
		local token = offerToken
		offer.Text = text("ui.offer.coins")
		offer.Visible = true
		task.delay(Settings.UI.coinOfferSeconds, function()
			if token == offerToken then
				offer.Visible = false
			end
		end)
	end)
end

return FeedbackUI
