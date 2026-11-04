--!strict

-- Pass de Saison (thème musée) : palier atteint, barre d'XP, piste de 60 paliers en deux rangées (gratuite en haut, premium en bas), réclamation d'un palier d'un toucher. Tout est AFFICHAGE :
-- l'XP, la possession du premium et les paliers réclamés viennent d'attributs écrits par le serveur ; le client n'envoie que SeasonClaim (piste + palier) et ShopBuy (« season »), et le
-- serveur vérifie tout. La piste ne crée que les colonnes visibles (±1) : jamais 60 colonnes d'un coup. Conception 620 x 372, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)

local C = BaseUI.Colors
local new = BaseUI.new

local SeasonUI = {}

local player = Players.LocalPlayer

local COLUMN_WIDTH = 104
local COLUMN_GAP = 8
local PITCH = COLUMN_WIDTH + COLUMN_GAP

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
		return text("season.reward.coins", reward.minutes or 0)
	elseif reward.kind == "tickets" then
		return text("season.reward.tickets", reward.count or 0)
	elseif reward.kind == "crate" then
		return text("season.reward.crate", reward.count or 0)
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
	RunService.Heartbeat:Connect(function()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end)

	-- Bouton du HUD : colonne droite, sous le filet (loin du saut).
	local openButton = new("TextButton", {
		Name = "SeasonButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 58),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		Text = text("ui.season"),
	}, gui)
	BaseUI.skinButton(openButton, "bronze")

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(14, 9, 6),
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.57), -- un peu plus bas : laisse libres les boutons Roblox en haut à gauche
		Size = UDim2.fromOffset(620, 372),
		BackgroundColor3 = C.WOOD,
	}, dim)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	new("UIStroke", { Color = C.BRASS, Thickness = 3 }, panel)
	local inner = new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 13) }, inner)
	new("UIStroke", { Color = C.BRASS_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	local fitScale = new("UIScale", {}, panel)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.96 / 620, size.Y * 0.8 / 372), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or C.CREAM
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- En-tête.
	label(panel, {
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(250, 16),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("season.caption"),
	})
	label(panel, {
		Position = UDim2.fromOffset(24, 30),
		Size = UDim2.fromOffset(300, 38),
		Font = Enum.Font.Merriweather,
		TextSize = 30,
		Text = text(Season.Current.nameKey),
	})
	local timeLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(548, 18),
		Size = UDim2.fromOffset(250, 36),
		TextSize = 13,
		TextColor3 = C.MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local closeButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(36, 36),
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		Text = "X",
	}, panel)
	BaseUI.skinButton(closeButton, "velours")

	-- Palier, barre d'XP, bouton premium.
	local tierLabel = label(panel, {
		Position = UDim2.fromOffset(24, 74),
		Size = UDim2.fromOffset(160, 30),
		Font = Enum.Font.Merriweather,
		TextSize = 24,
		TextColor3 = C.BRASS_LIGHT,
	})
	local xpLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(330, 80),
		Size = UDim2.fromOffset(140, 18),
		TextSize = 13,
		TextColor3 = C.MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = new("Frame", {
		Position = UDim2.fromOffset(24, 108),
		Size = UDim2.fromOffset(306, 12),
		BackgroundColor3 = Color3.fromRGB(22, 15, 11),
		BorderSizePixel = 0,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, track)
	new("UIStroke", { Color = C.BRASS_DARK, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, track)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.BRASS,
		BorderSizePixel = 0,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)
	local premiumButton = new("TextButton", {
		Position = UDim2.fromOffset(350, 70),
		Size = UDim2.fromOffset(246, 50),
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextWrapped = true,
	}, panel)
	BaseUI.skinButton(premiumButton, "laiton")
	premiumButton.Activated:Connect(function()
		if player:GetAttribute("SeasonPremium") ~= true and Season.Current.premiumGamePassId > 0 then
			Remotes.get(Remotes.Names.ShopBuy):FireServer("season", "premium")
		end
	end)

	-- Piste : étiquettes de rangée à gauche, colonnes défilantes à droite.
	label(panel, {
		Position = UDim2.fromOffset(24, 164),
		Size = UDim2.fromOffset(64, 22),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("season.free"),
	})
	label(panel, {
		Position = UDim2.fromOffset(24, 244),
		Size = UDim2.fromOffset(64, 22),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("season.premium"),
	})
	local scroller = new("ScrollingFrame", {
		Position = UDim2.fromOffset(90, 132),
		Size = UDim2.fromOffset(510, 224),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.BRASS,
		CanvasSize = UDim2.fromOffset(Season.tierCount * PITCH + 8, 0),
	}, panel)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) },
		scroller
	)

	local columns: { [number]: Frame } = {}

	local function reached(): number
		return SeasonRules.tierFor(number("SeasonXP"))
	end

	-- Une cellule de récompense : « Réclamer » (vert, touchable), « Fait » (éteint), ou verrouillée.
	local function cell(parent: Instance, trackName: string, tier: number, y: number)
		local reward = SeasonRules.rewardAt(trackName, tier)
		local frame = new("Frame", {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(COLUMN_WIDTH, 84),
			BackgroundColor3 = Color3.fromRGB(30, 22, 17),
		}, parent)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
		if reward == nil then
			BaseUI.brass(frame, 1, C.LOCKED)
			return
		end
		local claimedSet = SeasonRules.decodeClaimed(
			player:GetAttribute(if trackName == "premium" then "SeasonClaimedPremium" else "SeasonClaimedFree")
		)
		local isClaimed = claimedSet[tier] == true
		local premiumLocked = trackName == "premium" and player:GetAttribute("SeasonPremium") ~= true
		local reachedTier = tier <= reached()
		local claimable = reachedTier and not isClaimed and not premiumLocked
		frame.BackgroundColor3 = if claimable
			then C.GREEN
			elseif isClaimed then Color3.fromRGB(46, 36, 29)
			else Color3.fromRGB(58, 43, 33)
		BaseUI.brass(frame, if claimable then 2 else 1.5, if claimable then C.BRASS else C.BRASS_DARK)
		label(frame, {
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 0, 48),
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = if isClaimed or not reachedTier or premiumLocked then C.MUTED else C.CREAM,
			Text = rewardText(reward),
		})
		label(frame, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -5),
			Size = UDim2.new(1, -8, 0, 22),
			Font = Enum.Font.GothamBlack,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = if claimable then C.CREAM else C.MUTED,
			Text = if isClaimed
				then text("season.claimed")
				elseif claimable then text("season.claim")
				elseif premiumLocked then text("season.lockedPremium")
				else text("season.lockedTier"),
		})
		if claimable then
			local hit = new("TextButton", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
			}, frame)
			hit.Activated:Connect(function()
				Remotes.get(Remotes.Names.SeasonClaim):FireServer(trackName, tier)
			end)
		end
	end

	local function buildColumn(tier: number)
		local column = new("Frame", {
			Position = UDim2.fromOffset((tier - 1) * PITCH, 0),
			Size = UDim2.fromOffset(COLUMN_WIDTH, 220),
			BackgroundTransparency = 1,
		}, scroller)
		label(column, {
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, 0, 0, 26),
			Font = Enum.Font.Merriweather,
			TextSize = 18,
			TextColor3 = if tier <= reached() then C.BRASS_LIGHT else C.MUTED,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = tostring(tier),
		})
		cell(column, "free", tier, 30)
		cell(column, "premium", tier, 120)
		columns[tier] = column
	end

	-- Ne garde que les colonnes visibles (±1) : on reconstruit celles dont l'état a changé.
	local function renderTrack(force: boolean)
		local first = math.max(1, math.floor(scroller.CanvasPosition.X / PITCH))
		local last = math.min(
			Season.tierCount,
			-- Largeur visible au moins 520 : pendant l'ouverture ou un redimensionnement l'écran peut mesurer 0 un instant, et la piste resterait vide.
			math.ceil(
				(
					scroller.CanvasPosition.X
					+ math.max(scroller.AbsoluteWindowSize.X / math.max(fitScale.Scale, 0.01), 520)
				) / PITCH
			) + 1
		)
		if force then
			for tier, column in columns do
				column:Destroy()
				columns[tier] = nil
			end
		end
		for tier, column in columns do
			if tier < first - 1 or tier > last + 1 then
				column:Destroy()
				columns[tier] = nil
			end
		end
		for tier = first, last do
			if columns[tier] == nil then
				buildColumn(tier)
			end
		end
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
			then text("season.endsIn", duration(SeasonRules.endsAt() - now))
			elseif phase == "grace" then text("season.grace", duration(SeasonRules.graceEndsAt() - now))
			elseif phase == "upcoming" then text("season.upcoming")
			else text("season.over")
		if player:GetAttribute("SeasonPremium") == true then
			premiumButton.Text = text("season.premiumActive")
			BaseUI.skinButton(premiumButton, "bois")
		elseif Season.Current.premiumGamePassId > 0 then
			premiumButton.Text = text("season.unlock", Season.Current.premiumPriceRobux)
			BaseUI.skinButton(premiumButton, "laiton")
		else
			premiumButton.Text = text("shop.soon")
			BaseUI.skinButton(premiumButton, "bois")
		end
		renderTrack(true)
	end

	scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if dim.Visible then
			renderTrack(false)
		end
	end)
	-- Filet de sécurité : tant que la fenêtre est ouverte, on compare la position à chaque image (le défilement tactile ou à l'inertie ne signale pas toujours chaque pas) et on
	-- complète la piste dès qu'elle change. Coût négligeable : une comparaison par image.
	local lastRenderedX = -1
	RunService.Heartbeat:Connect(function()
		if dim.Visible then
			local x = math.floor(scroller.CanvasPosition.X / (PITCH / 2))
			if x ~= lastRenderedX then
				lastRenderedX = x
				renderTrack(false)
			end
		else
			lastRenderedX = -1
		end
	end)
	-- Écran redimensionné (rotation du téléphone, émulateur) : on complète la piste visible.
	scroller:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
		if dim.Visible then
			renderTrack(false)
		end
	end)
	for _, name in { "SeasonXP", "SeasonPremium", "SeasonClaimedFree", "SeasonClaimedPremium" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible then
				refresh()
			end
		end)
	end
	local function open()
		dim.Visible = true
		-- Ouvre la piste sur le palier en cours (le prochain à réclamer ou à atteindre).
		local target = math.clamp(SeasonRules.tierFor(number("SeasonXP")), 1, Season.tierCount)
		scroller.CanvasPosition = Vector2.new(math.max(0, (target - 2) * PITCH), 0)
		refresh()
		task.defer(function() -- une fois la mise en page faite (la taille réelle n'est connue qu'à l'image suivante)
			if dim.Visible then
				renderTrack(false)
			end
		end)
	end
	BaseUI.bindPanel("season", dim, openButton, open)
	openButton.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
end

return SeasonUI
