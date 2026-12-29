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
local HOTBAR_HEIGHT = 72 -- px : barre d'inventaire de Roblox (cases de 60)

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local ReplaceUI = require(script.Parent.ReplaceUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local COLOR_PANEL = BaseUI.Colors.BORDEAUX -- plaque des pièces, message temporaire
local COLOR_BUY_POOR = BaseUI.Colors.DISABLED
local COLOR_TEXT = BaseUI.Colors.TEXT -- texte du cartel (fond nuit)
local COLOR_TEXT_LIGHT = BaseUI.Colors.TEXT -- texte sur fond nuit
local COLOR_INCOME = BaseUI.Colors.FOREST
local COLOR_MUTED = BaseUI.Colors.SEPIA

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
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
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
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(170, 62),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, gui)
	rounded(hud, 31)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(125, 34, 51), Color3.fromRGB(70, 15, 26)),
		Rotation = 90,
	}, hud)
	new("UIStroke", {
		Color = BaseUI.Colors.BRASS,
		Thickness = 3.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, hud)
	new("UIStroke", {
		Color = BaseUI.Colors.OUTLINE,
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, hud)
	new("UIScale", { Scale = 0.78 }, hud) -- compact (petit téléphone)
	local hudX = -12
	BaseUI.hugRight(gui, function(x)
		hudX = x
		hud.Position = UDim2.new(1, x, 0, 8)
	end)
	-- Grosse pièce qui dépasse du panneau.
	BaseUI.icon(hud, "coin", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 22, 0.5, 0),
		Size = UDim2.fromOffset(76, 76),
	})
	local function hudLabel(y: number, height: number, size: number, color: Color3): TextLabel
		local label = new("TextLabel", {
			Position = UDim2.fromOffset(62, y),
			Size = UDim2.new(1, -78, 0, height),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, hud)
		new("UIStroke", { Color = BaseUI.Colors.OUTLINE, Thickness = 2 }, label)
		return label
	end
	local coinsLabel = hudLabel(5, 32, 30, COLOR_TEXT_LIGHT)
	local incomeLabel = hudLabel(35, 20, 19, Color3.fromRGB(158, 224, 150))

	-- Pas assez de pièces : le panneau des pièces tremble, là où l'œil doit aller.
	local shaking = false
	local function shakeCoins()
		if shaking then
			return
		end
		shaking = true
		for _, offset in { -9, 8, -6, 4, 0 } do
			TweenService:Create(hud, TweenInfo.new(0.06), { Position = UDim2.new(1, hudX + offset, 0, 8) }):Play()
			task.wait(0.06)
		end
		shaking = false
	end

	-- Carte de la relique visée = CARTEL de vitrine : nom en serif, rareté entre filets, puis deux colonnes PRIX / REVENU ; si on ne peut pas payer, une barre de progression.
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -66),
		Size = UDim2.fromOffset(320, 120),
		BackgroundColor3 = BaseUI.Colors.PARCH,
		BackgroundTransparency = 0,
		Visible = false,
	}, gui)
	rounded(card, 14)
	new("UIScale", { Scale = 0.72 }, card)
	local cardStroke = new(
		"UIStroke",
		{ Color = BaseUI.Colors.OUTLINE, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		card
	)
	BaseUI.icon(card, "coin", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.25, 0, 0, 66),
		Size = UDim2.fromOffset(20, 20),
	})
	BaseUI.icon(card, "arrow_up", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.75, 0, 0, 66),
		Size = UDim2.fromOffset(20, 20),
	})
	local function cardLabel(y: number, height: number, font: Enum.Font, size: number, xScale: number, wScale: number)
		return BaseUI.fit(new("TextLabel", {
			Position = UDim2.new(xScale, if xScale == 0 then 12 else 0, 0, y),
			Size = UDim2.new(wScale, if xScale == 0 and wScale == 1 then -24 else 0, 0, height),
			BackgroundTransparency = 1,
			Font = font,
			TextSize = size,
			TextColor3 = COLOR_TEXT,
		}, card))
	end
	local nameLabel = cardLabel(6, 30, Enum.Font.FredokaOne, 22, 0, 1)
	local rarityLabel = cardLabel(36, 20, Enum.Font.FredokaOne, 14, 0, 1)
	new("Frame", {
		Position = UDim2.fromOffset(14, 62),
		Size = UDim2.new(1, -28, 0, 2),
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, card)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(2, 40),
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, card)
	local priceCaption = cardLabel(68, 16, Enum.Font.FredokaOne, 10, 0, 0.5)
	priceCaption.TextColor3 = COLOR_MUTED
	local priceLabel = cardLabel(84, 30, Enum.Font.FredokaOne, 24, 0, 0.5)
	priceLabel.TextColor3 = COLOR_TEXT
	local incomeCaption = cardLabel(68, 16, Enum.Font.FredokaOne, 10, 0.5, 0.5)
	incomeCaption.TextColor3 = COLOR_MUTED
	local cardIncomeLabel = cardLabel(84, 30, Enum.Font.FredokaOne, 24, 0.5, 0.5)
	cardIncomeLabel.TextColor3 = COLOR_INCOME
	priceCaption.Text = "" -- les icônes (pièce, flèche) remplacent les mots « Prix » et « Revenu »
	incomeCaption.Text = ""
	for _, centered in { priceCaption, priceLabel, incomeCaption, cardIncomeLabel } do
		centered.TextXAlignment = Enum.TextXAlignment.Center
	end
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Center
	local progressTrack = new("Frame", {
		Position = UDim2.fromOffset(14, 112),
		Size = UDim2.new(1, -28, 0, 10),
		BackgroundColor3 = BaseUI.Colors.PARCH_DARK,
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
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(220, 56),
		BackgroundColor3 = COLOR_BUY_POOR,
		AutoButtonColor = true,
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		TextColor3 = COLOR_TEXT_LIGHT,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = text("ui.buy"),
		Visible = false, -- montré par setTarget, devant une relique
	}, gui)
	new("UIScale", { Scale = 0.62 }, button)
	BaseUI.skinButton(button, "bois")
	-- Message temporaire (erreurs d'achat, bienvenue hors ligne), en haut au centre. Il vit dans son PROPRE écran, tout au-dessus des fenêtres (DisplayOrder 500) : une erreur
	-- (« pas assez de Fragments »...) ne doit jamais être cachée par une fenêtre ouverte.
	local toastGui = new("ScreenGui", {
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Name = "ToastGui",
		ResetOnSpawn = false,
		DisplayOrder = 500,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	-- En bas au centre, au-dessus du bouton Acheter (capture du propriétaire, 2026-12-20 : en haut, sous la bulle du tutoriel, « Trop loin »
	-- tombait sur le personnage, qui est au centre de l'écran). Une ligne, compact.
	local toast = new("TextLabel", {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -62),
		Size = UDim2.new(0.5, 0, 0, 34),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 1,
		TextTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = COLOR_TEXT_LIGHT,
		TextWrapped = true,
		Visible = false,
	}, toastGui)
	rounded(toast, 17)
	new("UISizeConstraint", { MinSize = Vector2.new(240, 34), MaxSize = Vector2.new(420, 34) }, toast)
	new("UITextSizeConstraint", { MaxTextSize = 16 }, toast)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, toast)
	-- Place du message : en expédition sous la flèche de guidage (le bas porte les boutons de combat) ; sinon au-dessus du bouton Acheter,
	-- ou SUR la ligne du bouton quand la carte de la relique visée est affichée (jamais plus haut : le personnage est au centre).
	local lift = 0
	local function placeToast()
		local inRun = player:GetAttribute("ExpeditionState") == "inExpedition"
		-- Une fenêtre qui s'ouvre seule (explication de la Fouille, relique révélée...) passe un moment à la fois : le message ne se pose pas dessus.
		toastGui.Enabled = not ScreenFlow.isBusy()
		local overWindow = BaseUI.anyPanelOpen() -- fenêtre ouverte : tout en haut, jamais sur ses boutons (ils sont en bas)
		toast.AnchorPoint = Vector2.new(0.5, if inRun or overWindow then 0 else 1)
		toast.Size = UDim2.new(if overWindow then 0.3 else 0.5, 0, 0, 34)
		toast.Position = if inRun
			then UDim2.new(0.5, 0, 0, 118)
			elseif overWindow then UDim2.new(0.5, 0, 0, 4)
			elseif card.Visible then UDim2.new(0.5, 0, 1, -14 - lift)
			else UDim2.new(0.5, 0, 1, -80) -- au-dessus de la barre d'inventaire de Roblox
	end
	-- Barre d'inventaire de Roblox : sur un grand écran la carte et le bouton se posent au-dessus ; sur téléphone il n'y a pas la place, la barre
	-- s'efface tant que la carte est là (attribut local lu par HotbarUI).
	local function placeCard()
		lift = if gui.AbsoluteSize.Y >= 600 then HOTBAR_HEIGHT else 0
		card.Position = UDim2.new(0.5, 0, 1, -66 - lift)
		button.Position = UDim2.new(0.5, 0, 1, -16 - lift)
		player:SetAttribute("BuyCardShown", card.Visible and lift == 0)
		placeToast()
	end
	card:GetPropertyChangedSignal("Visible"):Connect(placeCard)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)
	placeCard()
	ScreenFlow.changed:Connect(placeToast)
	BaseUI.panelsChanged:Connect(placeToast)
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(placeToast)
	placeToast()
	local toastToken = 0
	-- background : couleur du bandeau. Cornaline (par défaut) pour les erreurs et alertes ; les bonnes nouvelles passent un fond nuit.
	local function showToast(message: string, color: Color3?, background: Color3?)
		toastToken += 1
		local token = toastToken
		toast.Text = message
		toast.TextColor3 = color or COLOR_TEXT_LIGHT
		toast.BackgroundColor3 = background or Color3.fromRGB(190, 44, 52)
		toast.BackgroundTransparency = 0.05
		toast.TextTransparency = 0
		toast.Visible = true -- caché entre deux messages : un message effacé ne prend pas de place dans la pile du haut
		task.delay(TOAST_SECONDS, function()
			if token == toastToken then
				local fade =
					TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
				fade.Completed:Once(function()
					if token == toastToken then
						toast.Visible = false
					end
				end)
				fade:Play()
			end
		end)
	end

	-- HUD et solde : mis à jour quand les attributs serveur changent.
	local function coins(): number
		local value = player:GetAttribute("Coins")
		return if type(value) == "number" then value else 0
	end
	local function refreshHud()
		coinsLabel.Text = Format.number(coins())
		local income = player:GetAttribute("IncomePerSecond")
		incomeLabel.Text = "+" .. text("ui.perSecond", Format.number(if type(income) == "number" then income else 0))
	end

	-- Ciblage : la relique à portée la plus proche, avec hystérésis pour que la carte ne saute pas.
	local target: ConveyorView.ViewRelic? = nil
	local targetLockedAt = 0
	local targetPrice = 0

	local buttonSkin = ""
	local function refreshButtonColor()
		local affordable = target ~= nil and coins() >= targetPrice
		local skin = if affordable then "vert" else "bois"
		if buttonSkin ~= skin then -- skinButton recrée le contour et le reflet : seulement au changement
			buttonSkin = skin
			BaseUI.skinButton(button, skin)
		end
		if target ~= nil and not affordable and targetPrice > 0 then
			button.Text = text("ui.buy") -- ce qui manque : la barre, et la bulle rouge si on appuie quand même
			button.TextSize = 34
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

	-- « Il manque 629 » : bulle rouge posée sur le haut de la carte de la relique.
	local missing = new("TextLabel", {
		Name = "Missing",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(200, 34),
		BackgroundColor3 = Color3.fromRGB(190, 44, 52),
		Font = Enum.Font.FredokaOne,
		TextSize = 19,
		TextColor3 = COLOR_TEXT_LIGHT,
		Visible = false,
		ZIndex = 6,
	}, gui)
	rounded(missing, 17)
	new("UIStroke", {
		Color = BaseUI.Colors.OUTLINE,
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, missing)
	local missingToken = 0
	local function showMissing()
		missingToken += 1
		local token = missingToken
		missing.Text = text("ui.missing", Format.number(math.max(0, targetPrice - coins())))
		missing.Position = UDim2.new(0.5, 0, 1, -66 - lift - card.AbsoluteSize.Y - 2)
		missing.Visible = true
		missing.Size = UDim2.fromOffset(170, 28)
		TweenService:Create(
			missing,
			TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(200, 34) }
		):Play()
		task.delay(TOAST_SECONDS, function()
			if token == missingToken then
				missing.Visible = false
			end
		end)
	end

	local inExpedition = false
	local function setTarget(relic: ConveyorView.ViewRelic?)
		target = relic
		targetLockedAt = os.clock()
		-- Ménage du HUD (2026-12-20) : « Acheter » n'apparaît que devant une relique du tapis, plus en permanence.
		button.Visible = relic ~= nil and not inExpedition
		if relic == nil then
			card.Visible = false
			missing.Visible = false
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
		rarityLabel.Text = "·  "
			.. description.rarityName
			.. (if ConveyorView.isOwned(relic.itemId) then "  ·  " .. text("relic.owned") else "")
			.. "  ·"
		rarityLabel.TextColor3 = BaseUI.readable(description.color)
		cardStroke.Color = BaseUI.Colors.OUTLINE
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
		ReplaceUI.noteBuy(relic) -- si le musée est plein, la réponse du serveur ouvre le choix de la relique à remplacer
		Remotes.get(Remotes.Names.BuyRelic):FireServer(relic.id)
	end

	button.Activated:Connect(tryBuy)
	Gamepad.button("Buy", button, Controls.Pad.buy, tryBuy, "left", 60)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.E then
			tryBuy()
		end
	end)

	-- Les nombres envoyés avec la clé ({0}, {1} : prime, fourchette de prix...) sont transmis au texte.
	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any, ...: any)
		if key == "err.museumFull" and ReplaceUI.isOpening() then
			return -- le choix de la relique à remplacer s'ouvre : pas de message d'erreur en plus
		end
		if
			player:GetAttribute("ExpeditionEnding") == true
			and type(key) == "string"
			and string.sub(key, 1, 3) == "ok."
		then
			return -- fin de Fouille : les cartes disent déjà tout
		end
		if type(key) == "string" and string.sub(key, 1, 4) ~= "run." then -- les événements d'expédition (« run. ») ont leur propre bandeau (RunBannerUI)
			-- Une erreur (« err. ») reste sur la cornaline ; tout le reste (succès, annonces) sur fond nuit avec un texte or.
			if key == "err.notEnoughCoins" then
				task.spawn(shakeCoins)
				if button.Visible then
					showMissing() -- devant une relique : la somme qui manque, juste au-dessus du bouton
				else
					showToast(text(key, ...))
				end
			elseif string.sub(key, 1, 4) == "err." then
				showToast(text(key, ...))
			else
				showToast(text(key, ...), BaseUI.Colors.GOLD_LIGHT, BaseUI.Colors.PARCH_LIGHT)
			end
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
			BaseUI.play("epic") -- Divine ou Secrète sur le tapis
			showToast(text("ui.announce", description.rarityName, description.name), BaseUI.readable(description.color))
		end
	end)

	player:GetAttributeChangedSignal("Coins"):Connect(function()
		refreshHud()
		refreshButtonColor()
	end)
	player:GetAttributeChangedSignal("IncomePerSecond"):Connect(refreshHud)
	player:GetAttributeChangedSignal("OfflineEarned"):Connect(function()
		local earned = player:GetAttribute("OfflineEarned")
		if type(earned) == "number" and earned > 0 and earned < Settings.UI.welcomeBackMinCoins then -- au-dessus du seuil : écran « Bon retour » (WelcomeBackUI)
			showToast(text("ui.offlineEarned", Format.number(earned)))
		end
	end)
	refreshHud()

	-- Pendant une expédition : ni achat au tapis ni pièces (inutiles en expédition, et elles chevauchaient les boutons Roblox) ; les messages passent sous la flèche de guidage.
	-- Les propriétés ne sont réécrites qu'au CHANGEMENT d'état (signal d'attribut), pas à chaque image.
	local function applyExpedition()
		inExpedition = player:GetAttribute("ExpeditionState") == "inExpedition"
		button.Visible = target ~= nil and not inExpedition
		-- En expédition : sous la flèche de guidage (le bas porte les boutons de combat).
		placeToast()
		hud.Visible = not inExpedition
		if inExpedition then
			card.Visible = false
		end
	end
	applyExpedition()
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(applyExpedition)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		if inExpedition then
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
