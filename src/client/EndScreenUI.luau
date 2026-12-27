--!strict

-- Écran de fin d'une Fouille (maquette validée le 2026-12-27) : des cartes à retourner, une par récompense. Le joueur est BLOQUÉ ici (il ne bouge plus, aucun
-- bouton pour passer) : il touche ses cartes, et l'écran se ferme tout seul après la dernière (demande du propriétaire). Le client n'invente rien : il montre ce que
-- RewardService envoie par RewardSummary, récompenses déjà versées. Défaite : ton encourageant, vie restante du boss et cartes fermées de ce que la victoire donne.
-- Il est encore DANS la Fouille, là où elle s'est finie (attribut ExpeditionEnding) : après la dernière carte, l'écran passe au noir, le client demande la sortie
-- (ExpeditionExit) et ne se lève qu'une fois le joueur revenu dans son musée.
-- Le joueur ne doit JAMAIS rester coincé : une erreur, ou aucune carte à toucher, referme aussi l'écran.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local EndCards = require(ReplicatedStorage.Shared.EndCards)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local new = BaseUI.new

local CARD = Vector2.new(166, 240)
local CARD_GAP = 28
local CARD_TOP = 116
local RADIUS = UDim.new(0, 22) -- les mêmes coins partout : devant, derrière, dans les deux Fouilles
local CARD_BORDER = 8
local TOUCH_DELAY = 0.8 -- s : on ne retourne pas une carte par accident en martelant Pouvoir
local FLIP_HALF = 0.14
local READ_SECONDS = 2.2 -- après la dernière carte
local BLACK_SECONDS = 0.35 -- passage au noir avant la sortie, puis retour de l'image
local EXIT_WAIT = 4 -- s : retour au musée au plus tard, sinon on rend la main quand même
local NO_SCREEN_SECONDS = 6 -- Fouille finie mais aucun résumé reçu : on demande la sortie
local EMPTY_SECONDS = 3.5 -- rien à toucher : le message, puis on ferme
local GOLD = Color3.fromRGB(232, 182, 76)
local GOLD_LIGHT = Color3.fromRGB(255, 224, 138)

local EndScreenUI = {}

local player = Players.LocalPlayer
local bossLeft = 1 -- dernière part de vie du boss vue pendant la Fouille (1 = pas encore combattu)

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

-- Immobilise le personnage (ici seulement, à l'affichage) et coupe les invites du monde. Rend la fonction qui libère.
local function hold(): () -> ()
	local held: BasePart? = nil
	local function grab(character: Model?)
		local root = if character ~= nil then character:WaitForChild("HumanoidRootPart", 5) else nil
		if root ~= nil and root:IsA("BasePart") then
			held = root
			root.Anchored = true
		end
	end
	local released = false
	local connection = player.CharacterAdded:Connect(function(character)
		grab(character)
		if released and held ~= nil then
			held.Anchored = false
		end
	end)
	task.spawn(function()
		grab(player.Character)
		if released and held ~= nil then
			held.Anchored = false
		end
	end)
	ProximityPromptService.Enabled = false
	return function()
		if released then
			return
		end
		released = true
		connection:Disconnect()
		ProximityPromptService.Enabled = true
		if held ~= nil then
			held.Anchored = false
		end
	end
end

local function face(parent: Instance, name: string, border: Color3): Frame
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -CARD_BORDER, 1, -CARD_BORDER),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
	}, parent)
	new("UICorner", { CornerRadius = RADIUS }, frame)
	new("UIStroke", { Color = border, Thickness = CARD_BORDER }, frame)
	return frame
end

-- Une carte : dos rayé aux couleurs de la Fouille, face colorée selon la récompense. Rend le bouton et la fonction qui la retourne.
local function makeCard(
	parent: Instance,
	index: number,
	card: EndCards.Card,
	summary: EndCards.Summary
): (TextButton, () -> ())
	local look = DigKit.look()
	local button = new("TextButton", {
		Name = "Card" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	}, parent)
	-- La carte tourne en se resserrant sur sa largeur : tout son contenu est en proportion.
	local turn = new("Frame", {
		Name = "Turn",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, button)

	local back = face(turn, "Back", if card.locked then Color3.fromRGB(110, 100, 92) else GOLD)
	back.BackgroundColor3 = if card.locked then Color3.fromRGB(62, 54, 54) else look.cardBack
	local stripes = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_stripe"),
		ImageColor3 = if card.locked then Color3.fromRGB(38, 32, 32) else look.cardStripe,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(110, 110),
	}, back)
	new("UICorner", { CornerRadius = RADIUS }, stripes)
	BaseUI.icon(back, if card.locked then "lock" else look.relic, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if card.locked then 0.42 else 0.5),
		Size = UDim2.fromScale(0.62, 0.62),
		ZIndex = 3,
	})

	local icon, big, small = "gem", "+" .. card.amount, text("end.fragments")
	if card.kind == "relic" then
		local dig = DigRules.get(DigKit.digId())
		local item = if dig ~= nil and dig.reward ~= nil then RelicInfo.getItem(dig.reward.item) else nil
		icon = look.relic
		big = if summary.relic == "reserve" then text("end.card.reserve") else "×1"
		small = if item ~= nil then text(item.nameKey) else ""
	elseif card.kind == "gangue" then
		icon, big, small = "gangue", "×" .. card.amount, text("end.card.gangue")
	elseif card.kind == "crate" then
		icon, big, small = "chest", "×" .. card.amount, text("end.card.crate")
	elseif summary.converted > 0 then
		small = text("end.card.converted", summary.converted)
	end
	local function caption(holder: Instance, value: string, y: number, height: number, maxSize: number)
		local label = DigKit.text(holder, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.9, height),
			TextScaled = true,
			TextWrapped = true,
			Text = value,
			ZIndex = 4,
		})
		new("UITextSizeConstraint", { MaxTextSize = maxSize }, label)
	end
	if card.locked then
		caption(back, small, 0.72, 0.2, 20)
		return button, function() end
	end

	local front = face(turn, "Front", GOLD_LIGHT)
	front.Visible = false
	local colors = DigLooks.CardFronts[card.kind] or DigLooks.CardFronts.fragments
	new("UIGradient", { Color = ColorSequence.new(colors[1], colors[2]), Rotation = 90 }, front)
	BaseUI.icon(front, icon, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.04),
		Size = UDim2.fromScale(0.84, 0.54),
		ZIndex = 3,
	})
	caption(front, big, 0.58, 0.17, 36)
	caption(front, small, 0.76, 0.19, 20)

	return button,
		function()
			local close = TweenService:Create(
				turn,
				TweenInfo.new(FLIP_HALF, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
				{ Size = UDim2.fromScale(0, 1) }
			)
			close.Completed:Once(function()
				back.Visible = false
				front.Visible = true
				TweenService:Create(
					turn,
					TweenInfo.new(FLIP_HALF * 2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Size = UDim2.fromScale(1, 1) }
				):Play()
			end)
			close:Play()
		end
end

-- Construit l'écran ; `finish` le referme et libère le joueur (une seule fois).
local function build(gui: ScreenGui, summary: EndCards.Summary, finish: () -> ())
	local look = DigKit.look()
	local cards = EndCards.build(summary)
	local left = EndCards.toFlip(cards)

	-- Nommé « Dim » : la manette navigue tout de suite entre les cartes (Gamepad). Pas de croix « Close » : B ne ferme rien.
	local dim = new("TextButton", {
		Name = "Dim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 400, 1, 400),
		BackgroundColor3 = Color3.fromRGB(15, 4, 4),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	}, gui)
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.28 }):Play()
	local cover = new("Frame", {
		Name = "Cover",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -400, 1, -400),
		BackgroundTransparency = 1,
	}, dim)
	local stage = DigKit.stage(gui, cover)
	-- Toujours au milieu de l'écran, même sur un écran plus haut que large.
	local board = new("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1000, 490),
		BackgroundTransparency = 1,
	}, stage)

	local _, titleStroke = DigKit.text(board, {
		Name = "Title",
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(1, 0, 0, 74),
		TextSize = 66,
		TextColor3 = Color3.fromRGB(255, 216, 96),
		Text = text(if summary.victory then "end.victory" else "end.lost"),
	}, 5)
	titleStroke.Color = look.outline
	local hint = DigKit.text(board, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -40),
		Size = UDim2.new(1, 0, 0, 36),
		TextSize = 28,
		Text = text(if left == 0 then "end.nothing" elseif left == 1 then "end.tapOne" else "end.tap"),
	})

	local center = 500
	if not summary.victory then
		-- « Presque ! » : le boss et ce qu'il lui restait de vie.
		center = 640
		BaseUI.icon(board, look.boss, { Position = UDim2.fromOffset(60, 124), Size = UDim2.fromOffset(220, 220) })
		local bar = DigKit.bar(board, {
			Name = "BossLeft",
			Position = UDim2.fromOffset(70, 362),
			Size = UDim2.fromOffset(200, 30),
		}, DigKit.PURPLE)
		bar.set(bossLeft)
		DigKit.text(bar.frame, {
			Size = UDim2.fromScale(1, 1),
			TextSize = 19,
			ZIndex = 3,
			Text = text("end.bossLeft", math.max(1, math.ceil(bossLeft * 100))),
		})
	end

	local first = center - (#cards - 1) * (CARD.X + CARD_GAP) / 2
	local touchable = false
	for index, card in cards do
		local button, flip = makeCard(board, index, card, summary)
		local target = UDim2.fromOffset(first + (index - 1) * (CARD.X + CARD_GAP), CARD_TOP + CARD.Y / 2)
		button.Position = target + UDim2.fromOffset(0, 420)
		TweenService:Create(
			button,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.1 * index),
			{ Position = target }
		):Play()
		if card.locked then
			continue
		end
		BaseUI.juice(button)
		local wiggle = TweenService:Create(
			button,
			TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, TOUCH_DELAY),
			{ Rotation = if index % 2 == 0 then 2.5 else -2.5 }
		)
		wiggle:Play()
		local turned = false
		button.Activated:Connect(function()
			if turned or not touchable then
				return
			end
			turned = true
			button.Selectable = false -- la manette passe à la carte suivante
			wiggle:Cancel()
			button.Rotation = 0
			flip()
			BaseUI.play("reward")
			left -= 1
			if left == 0 then
				hint.Visible = false
				task.delay(READ_SECONDS, finish)
			end
		end)
		task.delay(TOUCH_DELAY, function()
			touchable = true
			button.Selectable = not turned
		end)
	end
	if left == 0 then
		task.delay(EMPTY_SECONDS, finish)
	end
	BaseUI.play(if summary.victory then "victory" else "defeat")
end

function EndScreenUI.show(payload: any)
	local summary = EndCards.read(payload)
	if summary == nil then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local previous = playerGui:FindFirstChild("EndScreenGui")
	if previous ~= nil then
		previous:Destroy()
	end
	local gui = new("ScreenGui", {
		Name = "EndScreenGui",
		ResetOnSpawn = false,
		DisplayOrder = 40, -- au-dessus de toutes les fenêtres : rien d'autre à toucher
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false,
	}, playerGui)
	local unblock = ScreenFlow.block()
	local release = hold()
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		release()
		unblock()
		gui:Destroy()
	end
	gui.Destroying:Once(finish)
	-- Sortie : noir, retour au musée demandé au serveur, puis l'image revient sur le musée.
	local leaving = false
	local function leave()
		if leaving or finished then
			return
		end
		leaving = true
		local black = new("Frame", {
			Name = "Black",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 400, 1, 400),
			BackgroundColor3 = Color3.fromRGB(8, 2, 2),
			BackgroundTransparency = 1,
			ZIndex = 50,
		}, gui)
		TweenService:Create(black, TweenInfo.new(BLACK_SECONDS), { BackgroundTransparency = 0 }):Play()
		task.wait(BLACK_SECONDS)
		local dim = gui:FindFirstChild("Dim")
		if dim ~= nil then
			dim:Destroy()
		end
		release() -- avant la téléportation : un personnage ancré ici ne suivrait pas
		Remotes.get(Remotes.Names.ExpeditionExit):FireServer()
		local limit = os.clock() + EXIT_WAIT
		while player:GetAttribute("ExpeditionEnding") == true and os.clock() < limit do
			task.wait()
		end
		task.wait(0.25) -- la caméra rejoint le personnage
		TweenService:Create(black, TweenInfo.new(BLACK_SECONDS), { BackgroundTransparency = 1 }):Play()
		task.wait(BLACK_SECONDS)
		finish()
	end
	-- Le serveur l'a déjà ramené (trop longtemps sans toucher ses cartes) : on ferme.
	local connection = player:GetAttributeChangedSignal("ExpeditionEnding"):Connect(function()
		if player:GetAttribute("ExpeditionEnding") ~= true and not leaving then
			finish()
		end
	end)
	gui.Destroying:Once(function()
		connection:Disconnect()
	end)
	local ok, err = pcall(build, gui, summary, leave)
	if not ok then
		warn(`[EndScreenUI] {err}`)
		task.spawn(leave)
	end
end

function EndScreenUI.start()
	Remotes.get(Remotes.Names.RewardSummary).OnClientEvent:Connect(EndScreenUI.show)
	player:GetAttributeChangedSignal("ExpeditionEnding"):Connect(function()
		if player:GetAttribute("ExpeditionEnding") ~= true then
			return
		end
		task.wait(NO_SCREEN_SECONDS)
		if
			player:GetAttribute("ExpeditionEnding") == true
			and player.PlayerGui:FindFirstChild("EndScreenGui") == nil
		then
			Remotes.get(Remotes.Names.ExpeditionExit):FireServer()
		end
	end)
	player:GetAttributeChangedSignal("ExpeditionBossHealth"):Connect(function()
		local value = player:GetAttribute("ExpeditionBossHealth")
		if type(value) == "number" then
			bossLeft = math.clamp(value, 0, 1)
		end
	end)
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(function()
		if player:GetAttribute("ExpeditionState") == "inExpedition" then
			bossLeft = 1 -- nouvelle Fouille
		end
	end)
end

return EndScreenUI
