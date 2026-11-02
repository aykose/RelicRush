--!strict

-- Interface d'achat, mobile d'abord : HUD des pièces, carte de la relique visée, gros bouton « Acheter » en bas au
-- centre (loin du bouton de saut mobile), touche E sur PC. Le client n'envoie que BuyRelic(id de la relique AFFICHÉE) ;
-- le serveur revalide tout (portée, fonds, vitrine libre). Les attributs Coins / IncomePerSecond viennent du serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ConveyorView = require(script.Parent.ConveyorView)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local TARGET_REFRESH = 0.1 -- secondes entre deux recalculs de la cible
local TARGET_LOCK = 0.3 -- la carte ne change pas de cible avant ce délai
local TARGET_STICKY = 1.5 -- studs : on garde la cible actuelle tant qu'une autre n'est pas nettement plus proche
local PRESS_DEBOUNCE = 0.25 -- secondes entre deux demandes d'achat (le serveur limite aussi)
local TOAST_SECONDS = 2.5

local BaseUI = require(script.Parent.BaseUI)

local COLOR_PANEL = Color3.fromRGB(40, 29, 23)
local COLOR_BUY = Color3.fromRGB(36, 104, 78)
local COLOR_BUY_POOR = Color3.fromRGB(86, 72, 62)
local COLOR_TEXT = Color3.fromRGB(243, 234, 214)
local COLOR_INCOME = Color3.fromRGB(128, 206, 156) -- revenu : vert clair lisible sur noyer
local COLOR_MUTED = Color3.fromRGB(190, 176, 150)

local BuyUI = {}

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

function BuyUI.start()
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = new("ScreenGui", {
		Name = "RelicRushHUD",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)

	-- DÉCOUPAGE DE L'ÉCRAN (mobile en paysage d'abord) : en haut à gauche, les boutons Roblox (menu, chat) jusqu'à x = 210 ; juste à leur droite, les pièces ;
	-- colonne gauche sous eux : Maison puis Alarme ; colonne droite en haut : Rebirth (puis le filet pendant un vol) ; bas centre : carte de relique et bouton d'achat ;
	-- messages au centre sous la rangée du haut. Rien ne doit recouvrir la zone du saut (bas droite) ni celle du joystick (bas gauche).
	-- HUD : pièces et revenu.
	local hud = new("Frame", {
		Name = "Hud",
		Position = UDim2.fromOffset(214, 8),
		Size = UDim2.fromOffset(214, 70),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.1,
	}, gui)
	rounded(hud, 12)
	BaseUI.brass(hud)
	local hudCaption = new("TextLabel", {
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = BaseUI.Colors.MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, hud)
	local coinsLabel = new("TextLabel", {
		Position = UDim2.fromOffset(14, 18),
		Size = UDim2.new(1, -28, 0, 32),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 28,
		TextColor3 = BaseUI.Colors.BRASS_LIGHT,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, hud)
	local incomeLabel = new("TextLabel", {
		Position = UDim2.fromOffset(14, 48),
		Size = UDim2.new(1, -28, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = COLOR_INCOME,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, hud)

	-- Carte de la relique visée = CARTEL de vitrine : nom en serif, rareté entre filets, puis deux colonnes PRIX / REVENU ; si on ne peut pas payer, une barre de progression.
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -118),
		Size = UDim2.fromOffset(320, 120),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.05,
		Visible = false,
	}, gui)
	rounded(card, 14)
	local cardStroke = new("UIStroke", { Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	local function cardLabel(y: number, height: number, font: Enum.Font, size: number, xScale: number, wScale: number)
		return new("TextLabel", {
			Position = UDim2.new(xScale, if xScale == 0 then 12 else 0, 0, y),
			Size = UDim2.new(wScale, if xScale == 0 and wScale == 1 then -24 else 0, 0, height),
			BackgroundTransparency = 1,
			Font = font,
			TextSize = size,
			TextColor3 = COLOR_TEXT,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, card)
	end
	local nameLabel = cardLabel(6, 30, Enum.Font.Merriweather, 22, 0, 1)
	local rarityLabel = cardLabel(36, 20, Enum.Font.GothamBold, 17, 0, 1)
	new("Frame", {
		Position = UDim2.fromOffset(14, 62),
		Size = UDim2.new(1, -28, 0, 2),
		BackgroundColor3 = BaseUI.Colors.BRASS_DARK,
		BorderSizePixel = 0,
	}, card)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(2, 40),
		BackgroundColor3 = BaseUI.Colors.BRASS_DARK,
		BorderSizePixel = 0,
	}, card)
	local priceCaption = cardLabel(68, 16, Enum.Font.GothamBold, 13, 0, 0.5)
	priceCaption.TextColor3 = COLOR_MUTED
	local priceLabel = cardLabel(84, 30, Enum.Font.GothamBlack, 26, 0, 0.5)
	priceLabel.TextColor3 = BaseUI.Colors.BRASS_LIGHT
	local incomeCaption = cardLabel(68, 16, Enum.Font.GothamBold, 13, 0.5, 0.5)
	incomeCaption.TextColor3 = COLOR_MUTED
	local cardIncomeLabel = cardLabel(84, 30, Enum.Font.GothamBlack, 26, 0.5, 0.5)
	cardIncomeLabel.TextColor3 = COLOR_INCOME
	priceCaption.Text = text("ui.priceLabel")
	incomeCaption.Text = text("ui.incomeLabel")
	for _, centered in { priceCaption, priceLabel, incomeCaption, cardIncomeLabel } do
		centered.TextXAlignment = Enum.TextXAlignment.Center
	end
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Center
	local progressTrack = new("Frame", {
		Position = UDim2.fromOffset(14, 112),
		Size = UDim2.new(1, -28, 0, 10),
		BackgroundColor3 = Color3.fromRGB(22, 15, 11),
		BorderSizePixel = 0,
		Visible = false,
	}, card)
	rounded(progressTrack, 5)
	local progressFill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, progressTrack)
	rounded(progressFill, 5)

	-- Gros bouton d'achat, bas centre : cible tactile ample. Sur PC, une touche « E » crème à droite.
	local button = new("TextButton", {
		Name = "BuyButton",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(300, 88),
		BackgroundColor3 = COLOR_BUY_POOR,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBlack,
		TextSize = 34,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.buy"),
	}, gui)
	rounded(button, 18)
	BaseUI.brass(button, 3, BaseUI.Colors.BRASS)
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then -- l'indication de touche n'a de sens que sans écran tactile
		local keycap = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = BaseUI.Colors.CREAM,
		}, button)
		rounded(keycap, 7)
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextSize = 24,
			TextColor3 = BaseUI.Colors.INK,
			Text = "E",
		}, keycap)
	end

	-- Bouton « Maison » : colonne gauche, sous les boutons Roblox, au-dessus du joystick et loin du saut.
	local homeButton = new("TextButton", {
		Name = "HomeButton",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(12, 64), -- colonne gauche, sous les boutons Roblox
		Size = UDim2.fromOffset(150, 46),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBlack,
		TextSize = 22,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.home"),
	}, gui)
	rounded(homeButton, 14)
	BaseUI.brass(homeButton)

	-- Message temporaire (erreurs d'achat, bienvenue hors ligne), en haut au centre.
	local toast = new("TextLabel", {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 140),
		Size = UDim2.new(1, -472, 0, 56), -- laisse libres les colonnes de côté et les boutons de combat
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 1,
		TextTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
	}, gui)
	rounded(toast, 12)
	new("UISizeConstraint", { MaxSize = Vector2.new(440, 56) }, toast)
	local toastToken = 0
	local function showToast(message: string, color: Color3?)
		toastToken += 1
		local token = toastToken
		toast.Text = message
		toast.TextColor3 = color or COLOR_TEXT
		toast.BackgroundTransparency = 0.2
		toast.TextTransparency = 0
		task.delay(TOAST_SECONDS, function()
			if token == toastToken then
				TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
					:Play()
			end
		end)
	end

	-- HUD et solde : mis à jour quand les attributs serveur changent.
	local function coins(): number
		local value = player:GetAttribute("Coins")
		return if type(value) == "number" then value else 0
	end
	local function refreshHud()
		hudCaption.Text = text("ui.coins")
		coinsLabel.Text = Format.number(coins())
		local income = player:GetAttribute("IncomePerSecond")
		incomeLabel.Text = "+" .. text("ui.perSecond", Format.number(if type(income) == "number" then income else 0))
	end

	-- Ciblage : la relique à portée la plus proche, avec hystérésis pour que la carte ne saute pas.
	local target: ConveyorView.ViewRelic? = nil
	local targetLockedAt = 0
	local targetPrice = 0

	local function refreshButtonColor()
		local affordable = target ~= nil and coins() >= targetPrice
		button.BackgroundColor3 = if affordable then COLOR_BUY else COLOR_BUY_POOR
		if target ~= nil and not affordable and targetPrice > 0 then
			button.Text = text("ui.missing", Format.number(targetPrice - coins()))
			button.TextSize = 26
			progressTrack.Visible = true
			progressFill.Size = UDim2.fromScale(math.clamp(coins() / targetPrice, 0, 1), 1)
			card.Size = UDim2.fromOffset(320, 134)
		else
			button.Text = text("ui.buy")
			button.TextSize = 34
			progressTrack.Visible = false
			card.Size = UDim2.fromOffset(320, 120)
		end
	end

	local function setTarget(relic: ConveyorView.ViewRelic?)
		target = relic
		targetLockedAt = os.clock()
		if relic == nil then
			card.Visible = false
			targetPrice = 0
			refreshButtonColor()
			return
		end
		local description = ConveyorView.describe(relic)
		if description == nil then
			target = nil
			card.Visible = false
			return
		end
		targetPrice = description.price
		nameLabel.Text = description.name
		rarityLabel.Text = "·  " .. description.rarityName .. "  ·"
		rarityLabel.TextColor3 = description.color
		cardStroke.Color = description.color
		priceLabel.Text = Format.number(description.price)
		cardIncomeLabel.Text = text("ui.perSecond", Format.number(description.income))
		card.Visible = true
		refreshButtonColor()
	end

	local function updateTarget()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			if target ~= nil then
				setTarget(nil)
			end
			return
		end
		local now = workspace:GetServerTimeNow()
		local best: ConveyorView.ViewRelic? = nil
		local bestDistance = math.huge
		local currentDistance = math.huge
		for _, relic in ConveyorView.getRelics() do
			local distance = (ConveyorView.getWorldPosition(relic, now) - root.Position).Magnitude
			if distance <= Settings.Conveyor.buyRange then
				if distance < bestDistance then
					best, bestDistance = relic, distance
				end
				if target ~= nil and relic.id == target.id then
					currentDistance = distance
				end
			end
		end

		-- La cible actuelle reste tant qu'elle est à portée et qu'une autre n'est pas nettement plus proche.
		if target ~= nil and currentDistance < math.huge then
			local locked = os.clock() - targetLockedAt < TARGET_LOCK
			if locked or currentDistance <= bestDistance + TARGET_STICKY then
				return
			end
		end
		if best ~= nil and target ~= nil and best.id == target.id then
			return
		end
		setTarget(best)
	end

	local lastPress = -math.huge
	local function tryBuy()
		local relic = target
		if relic == nil then
			return
		end
		local clock = os.clock()
		if clock - lastPress < PRESS_DEBOUNCE then
			return
		end
		lastPress = clock
		Remotes.get(Remotes.Names.BuyRelic):FireServer(relic.id)
	end

	button.Activated:Connect(tryBuy)
	local lastHome = -math.huge
	homeButton.Activated:Connect(function()
		local clock = os.clock()
		if clock - lastHome < Settings.Museum.homeCooldown then
			return
		end
		lastHome = clock
		Remotes.get(Remotes.Names.GoHome):FireServer()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.E then
			tryBuy()
		end
	end)

	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any)
		if type(key) == "string" and string.sub(key, 1, 4) ~= "run." then -- les événements d'expédition (« run. ») ont leur propre bandeau (RunBannerUI)
			showToast(text(key))
		end
	end)

	-- Annonce serveur : une relique Divine ou Secrète vient d'apparaître sur le tapis.
	Remotes.get(Remotes.Names.Announce).OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.itemId) ~= "string" then
			return
		end
		local description = ConveyorView.describe({
			itemId = payload.itemId,
			mutationId = if type(payload.mutationId) == "string" then payload.mutationId else nil,
		})
		if description ~= nil then
			showToast(text("ui.announce", description.rarityName, description.name), description.color)
		end
	end)

	player:GetAttributeChangedSignal("Coins"):Connect(function()
		refreshHud()
		refreshButtonColor()
	end)
	player:GetAttributeChangedSignal("IncomePerSecond"):Connect(refreshHud)
	player:GetAttributeChangedSignal("OfflineEarned"):Connect(function()
		local earned = player:GetAttribute("OfflineEarned")
		if type(earned) == "number" and earned > 0 then
			showToast(text("ui.offlineEarned", Format.number(earned)))
		end
	end)
	refreshHud()

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		-- Pendant une expédition : ni achat au tapis ni « Maison » (refusé par le serveur) ni pièces (inutiles en expédition, et elles chevauchaient les boutons Roblox), pour libérer l'écran.
		local inExpedition = player:GetAttribute("ExpeditionState") == "inExpedition"
		button.Visible = not inExpedition
		-- Les messages passent sous la flèche de guidage pendant une expédition.
		toast.Position = UDim2.new(0.5, 0, 0, if inExpedition then 118 else 140)
		homeButton.Visible = not inExpedition
		hud.Visible = not inExpedition
		if inExpedition then
			card.Visible = false
			return
		end
		elapsed += dt
		if elapsed >= TARGET_REFRESH then
			elapsed = 0
			updateTarget()
		end
	end)
end

return BuyUI
