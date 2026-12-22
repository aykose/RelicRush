--!strict

-- Récompense de connexion (thème musée cartoon, d'après le PDF « UI Musée Roblox ») : six tuiles colorées (jours 1 à 6) et une grande tuile pour le jour 7. Chaque tuile = le numéro du jour,
-- une ICÔNE, la quantité en quelques mots, puis un bouton d'état : « Réclamer » (vert, touchable), « Fait » (jaune), compte à rebours (gris), cadenas (gris). Tout est AFFICHAGE : le jour du
-- cycle (DailyNext) et le dernier jour réclamé (DailyLastDay) viennent d'attributs écrits par le serveur ; le client n'envoie que DailyClaim (sans paramètre) et le serveur vérifie tout.
-- Le client lit l'heure du SERVEUR (GetServerTimeNow) pour l'affichage seulement. La fenêtre s'ouvre toute seule une fois par session quand une récompense attend (le tutoriel fini) ;
-- un petit bouton « cadeau » reste visible tant qu'elle n'est pas réclamée.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new

local DailyUI = {}

local player = Players.LocalPlayer

local WIDTH = 660
local GRID_TOP = 20 -- marge au-dessus des tuiles, égale à celle du dessous
local HEIGHT = 34 + GRID_TOP + 130 * 2 + 8 + 34 -- sous le bandeau (34) + marge + deux rangées + marge basse (place du bandeau « Bon retour ») ; la grille est centrée en largeur
local GAP = 8
local SMALL_W = 136
local TALL_W = 156
local ROW_H = 130
local GRID_LEFT = (WIDTH - (3 * SMALL_W + 2 * GAP + GAP + TALL_W)) / 2 -- grille exactement centrée

-- Couleur d'une tuile et icône selon le type de récompense.
local KIND_STYLE: { [string]: { color: Color3, icon: string } } = {
	coins = { color = C.YELLOW, icon = "coin" },
	luck = { color = C.PURPLE, icon = "flask" },
	fragments = { color = C.BLUE, icon = "gem" },
	crate = { color = C.BORDEAUX, icon = "chest" },
}

local T = ClassicUI.Theme
local NORMAL_COLOR = T.card -- fond de tous les jours ordinaires (bleu lapis rayé)
local SPECIAL_COLOR = T.special -- fond des jours mis en valeur (2 et 7) : velours violet, filet d'or, rayons, étincelles
local SHINE_SECONDS = 2.4 -- durée d'un passage du reflet sur un jour spécial

-- Caisse « Aile au choix » : icône et couleur à part (le joueur doit la distinguer de la caisse basique sur la même tuile).
local CHOICE_CRATE_STYLE = { color = C.PURPLE, icon = "chest_choice" }

local function styleFor(part: DailyReward.Part): { color: Color3, icon: string }?
	if part.kind == "crate" and part.crateId == "choice" then
		return CHOICE_CRATE_STYLE
	end
	return KIND_STYLE[part.kind]
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

-- Quantité en quelques signes (l'icône dit de quoi il s'agit).
local function amountText(part: DailyReward.Part): string
	if part.kind == "coins" or part.kind == "luck" then
		return text("daily.short.minutes", part.minutes or 0)
	elseif part.kind == "fragments" then
		return "+" .. tostring(part.count or 0)
	elseif part.kind == "crate" and part.crateId == "choice" then
		return text("daily.short.choice")
	end
	return "x" .. tostring(part.count or 1)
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

	-- Bouton « Cadeau du jour » : visible quand une récompense attend et que la fenêtre est fermée. Ce n'est pas un bouton de menu du HUD
	-- (il ne se cache pas en mode plaques). 2026-12-21 (capture du propriétaire) : l'ancien carré de 52 px, icône seule, ne suivait pas
	-- la pile de gauche et sa pastille mangeait le coin de l'icône. Il est maintenant construit comme « Inviter » (InviteUI) : même
	-- largeur, icône à gauche, texte ; la pastille est à cheval sur le coin haut droit, loin de l'icône.
	local giftHolder = new("Frame", {
		Name = "DailyHolder",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -198),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	-- Échelle « petit écran » sur le cadre porteur (le kit met déjà un UIScale sur le bouton pour l'effet d'appui).
	local giftScale = new("UIScale", {}, giftHolder)
	local function fitGift()
		local scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		giftScale.Scale = scale
		-- au-dessus d'« Inviter » : deux boutons de 44 + 8 d'écart, à l'échelle
		giftHolder.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom() - 104 * scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGift)
	BaseUI.onPreferredInputChanged(fitGift)
	fitGift()
	local giftButton = new("TextButton", {
		Name = "DailyButton",
		Size = UDim2.fromScale(1, 1),
		TextSize = 16,
		TextWrapped = true,
		Text = text("daily.button"),
	}, giftHolder)
	BaseUI.skinButton(giftButton, "vert")
	BaseUI.buttonIcon(giftButton, "gift", 26, -75 + 22)
	BaseUI.insetText(giftButton, 36)
	local dot = new("Frame", {
		Name = "Pastille",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C.BORDEAUX_LIGHT,
		ZIndex = 20,
	}, giftHolder)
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
	local _, content, closeButton = ClassicUI.window(dim, {
		width = WIDTH,
		height = HEIGHT,
		title = text("daily.caption"),
		icon = "gift",
	})

	-- Sept tuiles : 3 x 2 petites à gauche (jours 1 à 6), une grande à droite (jour 7).
	local tiles: { Frame } = {}
	for day = 1, DailyReward.cycleLength do
		local isLast = day == DailyReward.cycleLength
		local column = if isLast then 3 else (day - 1) % 3
		local row = if isLast then 0 else (day - 1) // 3
		local tile = new("Frame", {
			Position = UDim2.fromOffset(GRID_LEFT + column * (SMALL_W + GAP), GRID_TOP + row * (ROW_H + GAP)),
			ClipsDescendants = true, -- le reflet des jours spéciaux ne déborde pas des coins
			Size = UDim2.fromOffset(if isLast then TALL_W else SMALL_W, if isLast then ROW_H * 2 + GAP else ROW_H),
			BackgroundColor3 = C.WHITE,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, tile)
		tiles[day] = tile
	end

	-- Bandeau « Bon retour » (dans la marge basse de la fenêtre), visible tant qu'il reste des récompenses boostées.
	local comebackLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -32, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = C.GOLD_LIGHT,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.3,
		Visible = false,
	}, content)

	local function claim()
		if available() then
			Remotes.get(Remotes.Names.DailyClaim):FireServer()
		end
	end

	-- Reconstruit le contenu des tuiles (7 tuiles seulement ; appelé quand l'état change).
	local function renderTiles()
		local nextDay = number("DailyNext", 1)
		local canClaim = available()
		local pendingBoost = number("DailyBoost", 0)
		comebackLabel.Visible = pendingBoost > 0
		comebackLabel.Text = text("daily.comeback", pendingBoost, DailyReward.Comeback.multiplier)
		-- Jours déjà faits : ceux avant `nextDay`, ou tout le cycle si le jour 7 vient d'être réclamé aujourd'hui.
		local doneCount = nextDay - 1
		if not canClaim and nextDay == 1 and number("DailyLastDay", 0) > 0 then
			doneCount = DailyReward.cycleLength
		end
		for day, tile in tiles do
			for _, child in tile:GetChildren() do
				if not child:IsA("UICorner") then
					child:Destroy()
				end
			end
			local reward = DailyRules.rewardAt(day)
			local done = day <= doneCount
			-- « Bon retour » : les `boost` prochaines récompenses (à partir du jour à réclamer, en repartant au jour 1 après le 7) sont multipliées ; affichage seulement, le serveur décide.
			local boosted = not done and ((day - nextDay) % DailyReward.cycleLength) < number("DailyBoost", 0)
			if boosted then
				reward = DailyRules.rewardFor(day, DailyReward.Comeback.multiplier)
			end
			local isToday = canClaim and day == nextDay
			local isNext = not canClaim and day == nextDay and not done
			-- Fond : lapis rayé (jours ordinaires) ou velours violet à filet d'or, rayons et étincelles (jours 2 et 7) ; éteint une fois le jour fait.
			local special = DailyReward.highlightDays[day] == true
			local base = if special then SPECIAL_COLOR else NORMAL_COLOR
			local top = if special then T.specialLight else T.cardLight
			if done then
				base = base:Lerp(C.DISABLED, 0.55)
				top = top:Lerp(C.DISABLED, 0.55)
			end
			new("UIGradient", { Color = ColorSequence.new(top, base), Rotation = 90 }, tile)
			ClassicUI.pattern(
				tile,
				if special then "diamond" else "stripe",
				C.WHITE,
				if special then 0.86 else 0.92,
				if special then 28 else 36
			)
			if special and not done then
				BaseUI.brass(tile, 3, C.GOLD_LIGHT)
			else
				BaseUI.brass(tile, if isToday then 2.5 else 1.5)
			end
			local tall = day == DailyReward.cycleLength
			-- Surbrillance des jours spéciaux : une bande claire en diagonale qui balaie la tuile en boucle (arrêtée une fois le jour fait).
			if special and not done then
				local shine = new("Frame", {
					Name = "Shine",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(-0.4, 0.5),
					Size = UDim2.fromScale(0.35, 1.8),
					Rotation = 20,
					BackgroundColor3 = C.WHITE,
					BackgroundTransparency = 0.8,
					BorderSizePixel = 0,
					ZIndex = 3,
				}, tile)
				TweenService:Create(
					shine,
					TweenInfo.new(SHINE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.8),
					{ Position = UDim2.fromScale(1.4, 0.5) }
				):Play()
			end
			-- Plaque du jour (centrée en haut) : or pour les jours spéciaux, bleu nuit sinon.
			local plaque = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 5),
				Size = UDim2.new(if tall then 0.62 else 0.66, 0, 0, if tall then 26 else 20),
				BackgroundColor3 = if special and not done then T.frame else T.body,
				ZIndex = 5,
			}, tile)
			new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, plaque)
			new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plaque)
			new("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = ClassicUI.FontHeavy,
				TextSize = if tall then 16 else 13,
				TextColor3 = if special and not done then Color3.fromRGB(46, 28, 6) else C.WHITE,
				Text = string.upper(text("daily.day", day)),
				ZIndex = 6,
			}, plaque)
			if special and not done then
				ClassicUI.rays(
					tile,
					UDim2.fromScale(0.5, if tall then 0.4 else 0.47),
					if tall then 170 else 70,
					C.GOLD_LIGHT,
					0.82
				)
				ClassicUI.sparkle(tile, UDim2.fromOffset(14, if tall then 52 else 44), if tall then 22 else 16, 0)
				ClassicUI.sparkle(tile, UDim2.new(1, -14, 0, if tall then 96 else 54), if tall then 18 else 13, 0.5)
			end
			-- Un élément : icône centrée. Deux éléments ou plus : côte à côte sur une tuile étroite, empilés sur la grande tuile du jour 7.
			if reward ~= nil then
				local count = #reward.parts
				for index, part in reward.parts do
					local partStyle = styleFor(part)
					if partStyle ~= nil then
						local iconSize, centerX, iconY, textY, textW
						if count == 1 then
							iconSize = if tall then 84 else 48
							centerX = 0.5
							iconY = if tall then 50 else 28
							textY = if tall then 148 else 76
							textW = 1
						elseif tall then
							-- Empilés : la zone entre l'en-tête (32) et le bouton (44) est partagée entre les éléments.
							local zone = (ROW_H * 2 + GAP - 32 - 44) / count
							iconSize = math.min(70, zone - 26)
							centerX = 0.5
							iconY = 32 + (index - 1) * zone
							textY = iconY + iconSize + 2
							textW = 1
						else
							iconSize = 38
							centerX = (index - 0.5) / count
							iconY = 32
							textY = 74
							textW = 1 / count
						end
						BaseUI.icon(tile, partStyle.icon, {
							AnchorPoint = Vector2.new(0.5, 0),
							Position = UDim2.new(centerX, 0, 0, iconY),
							Size = UDim2.fromOffset(iconSize, iconSize),
							ImageTransparency = if done then 0.35 else 0,
						})
						BaseUI.fit(
							new("TextLabel", {
								AnchorPoint = Vector2.new(0.5, 0),
								Position = UDim2.new(centerX, 0, 0, textY),
								Size = UDim2.new(textW, -6, 0, if tall then 24 else 18),
								BackgroundTransparency = 1,
								Font = Enum.Font.GothamBold,
								TextSize = if tall then 20 else 15,
								TextColor3 = if special then C.WHITE else C.INK,
								TextStrokeColor3 = C.OUTLINE,
								TextStrokeTransparency = if special then 0.2 else 1,
								Text = amountText(part),
							}, tile),
							9
						)
					end
				end
			end
			if boosted then
				local chip = new("TextLabel", {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -4, 0, 4),
					Size = UDim2.fromOffset(30, 18),
					BackgroundColor3 = C.GOLD,
					Font = Enum.Font.GothamBlack,
					TextSize = 12,
					TextColor3 = C.INK,
					Text = "x" .. DailyReward.Comeback.multiplier,
					ZIndex = 4,
				}, tile)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, chip)
			end
			-- Bouton d'état en bas de la tuile.
			local status = new("TextButton", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -6),
				Size = UDim2.new(1, -14, 0, if tall then 36 else 30),
				TextSize = if tall then 18 else 15,
				Text = "",
			}, tile)
			if isToday then
				status.Text = text("daily.claim")
				BaseUI.skinButton(status, "vert")
				status.Activated:Connect(claim)
			elseif done then
				status.Text = text("daily.claimed")
				BaseUI.skinButton(status, "laiton")
				status.Active = false
			elseif isNext then
				status.Text = untilText(DailyRules.secondsToNextDay(serverNow()))
				BaseUI.skinButton(status, "bois")
				status.Active = false
			else
				BaseUI.skinButton(status, "bois")
				BaseUI.buttonIcon(status, "lock", if tall then 26 else 22)
				status.Active = false
			end
		end
	end

	local function refreshGift()
		-- Pas pendant le tutoriel : un nouveau joueur n'a qu'une chose à faire à la fois.
		-- Caché sous toute fenêtre ouverte : son écran est au-dessus des fenêtres (vu au simulateur iPhone, 2026-12-21 : il couvrait les Cadeaux de jeu).
		giftHolder.Visible = available()
			and not dim.Visible
			and not BaseUI.anyPanelOpen()
			and number("TutorialStep", 1) > #Tutorial.Steps
	end

	local function refresh()
		renderTiles()
		refreshGift()
	end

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

	for _, name in { "DailyNext", "DailyLastDay", "DailyBoost" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshGift) -- le cadeau apparaît dès la fin du tutoriel

	-- Ouverture automatique : une seule fois par session, quand une récompense attend et que le tutoriel est terminé (ou sauté).
	-- Elle se déclenche tout de suite à la fin du tutoriel (après un court délai, le temps du message de fin), et la boucle ci-dessous
	-- sert de filet (récompense qui devient disponible plus tard). Le compte à rebours et le passage de minuit sont suivis
	-- toutes les 30 s pendant que la fenêtre est ouverte ; le bouton cadeau se met à jour toutes les 20 s.
	local autoOpened = false
	local function tryAutoOpen()
		-- Jamais par-dessus une autre fenêtre ouverte (capture du propriétaire, 2026-12-20 : le cadeau couvrait la page Améliorations) :
		-- on réessaie quand elle se ferme (BaseUI.panelsChanged).
		if
			not autoOpened
			and not dim.Visible
			and not BaseUI.anyPanelOpen()
			and available()
			and number("TutorialStep", 1) > #Tutorial.Steps
		then
			autoOpened = true
			ScreenFlow.show("daily", function(done)
				if not dim.Visible and not BaseUI.anyPanelOpen() then
					open()
				end
				ScreenFlow.untilHidden(dim, done)
			end, { priority = ScreenFlow.Priority.welcome, cover = true })
		end
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
		task.delay(2, tryAutoOpen)
	end)
	BaseUI.panelsChanged:Connect(function()
		refreshGift()
		if not autoOpened and not BaseUI.anyPanelOpen() then
			task.delay(1, tryAutoOpen)
		end
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			if dim.Visible then
				ticks += 1
				if ticks % 30 == 0 then
					renderTiles()
				end
			else
				tryAutoOpen()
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
