--!strict

-- Pass de Saison (thème musée) : palier atteint, barre d'XP, piste de 60 paliers en deux rangées (gratuite en haut, premium en bas), réclamation d'un palier d'un toucher. Tout est AFFICHAGE :
-- l'XP, la possession du premium et les paliers réclamés viennent d'attributs écrits par le serveur ; le client n'envoie que SeasonClaim (piste + palier) et ShopBuy (« season »), et le
-- serveur vérifie tout. Les 60 colonnes sont construites ensemble, mais seulement quand le palier atteint, le premium ou les paliers réclamés changent. Conception 620 x 372, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PriceCache = require(script.Parent.PriceCache)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)

local C = BaseUI.Colors
local new = BaseUI.new

local SeasonUI = {}

local player = Players.LocalPlayer

local CELL_WIDTH = 248 -- largeur d'une cellule de récompense (une ligne = un palier : gratuit à gauche, premium à droite)
local CELL_GAP = 8
local ROW_HEIGHT = 54
local ROW_PITCH = ROW_HEIGHT + 8

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Durée lisible : « 41 j » ou « 5 h ».
local function duration(seconds: number): string
	seconds = math.max(0, seconds)
	if seconds >= 86400 then
		return text("season.days", math.floor(seconds / 86400))
	end
	return text("season.hours", math.max(1, math.ceil(seconds / 3600)))
end

local function rewardText(reward: Season.Reward): string
	if reward.kind == "coins" then
		return text("daily.short.minutes", reward.minutes or 0)
	elseif reward.kind == "crate" then
		return "x" .. tostring(reward.count or 0)
	end
	return text(reward.nameKey or "season.reward.unknown")
end

function SeasonUI.start()
	local gui = new("ScreenGui", {
		Name = "SeasonGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Bouton du HUD : colonne droite, sous le filet (loin du saut).
	local openButton = new("TextButton", {
		Name = "SeasonButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 58),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.FredokaOne,
		TextSize = 18,
		Text = text("ui.season"),
	}, gui)
	BaseUI.skinButton(openButton, "bronze")

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel, content, closeButton = BaseUI.window(dim, {
		width = 620,
		height = 372,
		title = text("season.caption"),
		icon = "crown",
		color = C.PURPLE,
	})

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.Font = props.Font or Enum.Font.FredokaOne
		props.TextColor3 = props.TextColor3 or C.TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Temps restant : petit texte blanc à droite du bandeau.
	local timeLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 0),
		Size = UDim2.fromOffset(80, 50),
		TextSize = 17,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Palier, barre d'XP (le chiffre dans la barre), bouton premium.
	BaseUI.icon(content, "star", { Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(40, 40) })
	local tierLabel = label(content, {
		Position = UDim2.fromOffset(58, 6),
		Size = UDim2.fromOffset(104, 40),
		TextSize = 22,
		TextColor3 = C.TEXT,
	})
	local track = new("Frame", {
		Position = UDim2.fromOffset(164, 14),
		Size = UDim2.fromOffset(200, 24),
		BackgroundColor3 = C.OUTLINE,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, content)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, track)
	BaseUI.brass(track, 1.5)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.FOREST,
		BorderSizePixel = 0,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, fill)
	local xpLabel = label(track, {
		Size = UDim2.fromScale(1, 1),
		TextSize = 14,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local premiumButton = new("TextButton", {
		Position = UDim2.fromOffset(378, 6),
		Size = UDim2.fromOffset(226, 40),
		TextSize = 15,
		TextWrapped = true,
	}, content)
	BaseUI.skinButton(premiumButton, "laiton")
	premiumButton.Activated:Connect(function()
		if player:GetAttribute("SeasonPremium") ~= true and Season.Current.premiumGamePassId > 0 then
			Remotes.get(Remotes.Names.ShopBuy):FireServer("season", "premium")
		end
	end)

	-- Piste VERTICALE (pas de défilement sur le côté) : une ligne par palier, avec la récompense gratuite à gauche (cadeau) et la récompense premium à droite (couronne).
	local TRACK_X = 56 -- début des cellules, après le numéro du palier
	BaseUI.icon(content, "gift", { Position = UDim2.fromOffset(TRACK_X + 8, 50), Size = UDim2.fromOffset(24, 24) })
	label(content, {
		Position = UDim2.fromOffset(TRACK_X + 38, 50),
		Size = UDim2.fromOffset(120, 24),
		TextSize = 15,
		TextColor3 = C.SEPIA,
		Text = text("season.trackFree"),
	})
	BaseUI.icon(
		content,
		"crown",
		{ Position = UDim2.fromOffset(TRACK_X + CELL_WIDTH + CELL_GAP + 8, 50), Size = UDim2.fromOffset(24, 24) }
	)
	label(content, {
		Position = UDim2.fromOffset(TRACK_X + CELL_WIDTH + CELL_GAP + 38, 50),
		Size = UDim2.fromOffset(120, 24),
		TextSize = 15,
		TextColor3 = C.SEPIA,
		Text = text("season.trackPremium"),
	})
	local scroller = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 76),
		Size = UDim2.fromOffset(574, 234),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.OUTLINE,
		CanvasSize = UDim2.fromOffset(0, Season.tierCount * ROW_PITCH + 8),
	}, content)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) },
		scroller
	)

	local columns: { [number]: Frame } = {}

	local function reached(): number
		return SeasonRules.tierFor(number("SeasonXP"))
	end

	-- Une cellule de récompense (une ligne) : icône + quantité à gauche, puis « Réclamer » (vert, touchable), « Fait » (jaune) ou un cadenas à droite.
	local REWARD_ICON = { coins = "coin", crate = "chest", cosmetic = "crown" }
	local function cell(parent: Instance, trackName: string, tier: number, x: number)
		local reward = SeasonRules.rewardAt(trackName, tier)
		local frame = new("Frame", {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(CELL_WIDTH, ROW_HEIGHT),
			BackgroundColor3 = C.WHITE,
		}, parent)
		new("UICorner", { CornerRadius = UDim.new(0, 9) }, frame)
		if reward == nil then
			frame.BackgroundColor3 = C.PARCH_DARK
			BaseUI.brass(frame, 1)
			return
		end
		local claimedSet = SeasonRules.decodeClaimed(
			player:GetAttribute(if trackName == "premium" then "SeasonClaimedPremium" else "SeasonClaimedFree")
		)
		local isClaimed = claimedSet[tier] == true
		local premiumLocked = trackName == "premium" and player:GetAttribute("SeasonPremium") ~= true
		local reachedTier = tier <= reached()
		local claimable = reachedTier and not isClaimed and not premiumLocked
		local base = if trackName == "premium" then C.PURPLE else C.BLUE
		if isClaimed then
			base = base:Lerp(C.DISABLED, 0.55)
		end
		new(
			"UIGradient",
			{ Color = ColorSequence.new(base:Lerp(C.WHITE, 0.08), base:Lerp(C.OUTLINE, 0.4)), Rotation = 90 },
			frame
		)
		BaseUI.brass(frame, if claimable then 2.5 else 1.5)
		BaseUI.icon(frame, REWARD_ICON[reward.kind] or "star", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(36, 36),
			ImageTransparency = if isClaimed then 0.35 else 0,
		})
		local rewardLabel = label(frame, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 52, 0.5, 0),
			Size = UDim2.new(1, -52 - 102, 0, 36), -- deux lignes : « Titre : Grand Conservateur » reste lisible sur un petit téléphone
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TEXT,
			Text = rewardText(reward),
		})
		new("UITextSizeConstraint", { MaxTextSize = 16 }, rewardLabel)
		local status = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(88, 34),
			TextSize = 13,
			Text = "",
		}, frame)
		if claimable then
			status.Text = text("season.claim")
			BaseUI.skinButton(status, "vert")
			status.Activated:Connect(function()
				Remotes.get(Remotes.Names.SeasonClaim):FireServer(trackName, tier)
			end)
		elseif isClaimed then
			status.Text = text("season.claimed")
			BaseUI.skinButton(status, "laiton")
			status.Active = false
		else
			BaseUI.skinButton(status, "bois")
			BaseUI.buttonIcon(status, "lock", 20)
			status.Active = false
		end
	end

	local function buildRow(tier: number)
		local row = new("Frame", {
			Position = UDim2.fromOffset(0, (tier - 1) * ROW_PITCH),
			Size = UDim2.fromOffset(CELL_WIDTH * 2 + CELL_GAP + TRACK_X, ROW_HEIGHT),
			BackgroundTransparency = 1,
		}, scroller)
		label(row, {
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(TRACK_X - 6, ROW_HEIGHT),
			TextSize = 20,
			TextColor3 = if tier <= reached() then C.BORDEAUX else C.SEPIA,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = tostring(tier),
		})
		cell(row, "free", tier, TRACK_X)
		cell(row, "premium", tier, TRACK_X + CELL_WIDTH + CELL_GAP)
		columns[tier] = row
	end

	-- Les 60 paliers sont TOUS construits (une fois par changement d'état), sans virtualisation : la version qui ne gardait que les lignes visibles perdait des paliers pendant le défilement
	-- tactile (ils disparaissaient un par un sans être recréés). Coût : ~850 éléments d'interface, créés seulement quand la fenêtre est ouverte et que l'état change.
	local trackBuilt = false
	local trackSignature = ""
	local function renderTrack(force: boolean)
		if trackBuilt and not force then
			return
		end
		for tier, column in columns do
			column:Destroy()
			columns[tier] = nil
		end
		for tier = 1, Season.tierCount do
			buildRow(tier)
		end
		trackBuilt = true
	end

	local function refresh()
		local xp = number("SeasonXP")
		local tier = SeasonRules.tierFor(xp)
		local nextTier = math.min(Season.tierCount, tier + 1)
		tierLabel.Text = text("season.tier", tier)
		local inTier = if tier >= Season.tierCount then Season.xpPerTier else xp % Season.xpPerTier
		xpLabel.Text = text("season.xp", inTier, Season.xpPerTier)
		fill.Size = UDim2.fromScale(math.clamp(inTier / Season.xpPerTier, 0, 1), 1)
		_ = nextTier
		local now = workspace:GetServerTimeNow()
		local phase = SeasonRules.phase(now)
		timeLabel.Text = if phase == "active"
			then duration(SeasonRules.endsAt() - now)
			elseif phase == "grace" then text("season.grace", duration(SeasonRules.graceEndsAt() - now))
			elseif phase == "upcoming" then text("season.upcoming")
			else text("season.over")
		if player:GetAttribute("SeasonPremium") == true then
			premiumButton.Text = text("season.premiumActive")
			BaseUI.skinButton(premiumButton, "bois")
		elseif Season.Current.premiumGamePassId > 0 then
			premiumButton.Text = text(
				"season.unlock",
				PriceCache.get("pass", Season.Current.premiumGamePassId) or Season.Current.premiumPriceRobux
			)
			BaseUI.skinButton(premiumButton, "laiton")
		else
			premiumButton.Text = text("shop.soon")
			BaseUI.skinButton(premiumButton, "bois")
		end
		local signature = table.concat({
			tostring(tier),
			tostring(player:GetAttribute("SeasonPremium")),
			tostring(player:GetAttribute("SeasonClaimedFree")),
			tostring(player:GetAttribute("SeasonClaimedPremium")),
		}, "|")
		if signature ~= trackSignature then
			trackSignature = signature
			renderTrack(true)
		end
	end

	for _, name in { "SeasonXP", "SeasonPremium", "SeasonClaimedFree", "SeasonClaimedPremium" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible then
				refresh()
			end
		end)
	end
	-- Prix réel du premium (prix régional possible) lu chez Roblox en arrière-plan ; le prix de la config reste le repli.
	PriceCache.request("pass", Season.Current.premiumGamePassId, function()
		if dim.Visible then
			refresh()
		end
	end)
	local function open()
		dim.Visible = true
		-- Ouvre la piste sur le palier en cours (le prochain à réclamer ou à atteindre).
		local target = math.clamp(SeasonRules.tierFor(number("SeasonXP")), 1, Season.tierCount)
		scroller.CanvasPosition = Vector2.new(0, math.max(0, (target - 2) * ROW_PITCH))
		refresh()
	end
	BaseUI.bindPanel("season", dim, openButton, open)
	openButton.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
end

return SeasonUI
