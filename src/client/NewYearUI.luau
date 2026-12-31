--!strict

-- Event du Nouvel An (Config/NewYear) : fenêtre « La Route de Minuit » (5 paliers, ouverte par le bouton « Cadeaux » de GiftsUI), bandeau du
-- compte à rebours et grand « Bonne année » à minuit. AFFICHAGE : les points et les paliers viennent des attributs du serveur (NewYearPoints,
-- NewYearClaimed) ; le client n'envoie que NewYearClaim. Les heures viennent d'EventClock (heure du serveur).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local Guide = require(script.Parent.Guide)
local ModelView = require(script.Parent.ModelView)
local NewYearFilm = require(script.Parent.NewYearFilm)
local NewYearShow = require(script.Parent.NewYearShow)
local ScreenFlow = require(script.Parent.ScreenFlow)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = BaseUI.Colors
local new = BaseUI.new
local T = ClassicUI.Theme

local NewYearUI = {}

local player = Players.LocalPlayer

local TILE_W, TILE_H, GAP = 118, 158, 8
local WIDTH = 690
local HEIGHT = 362
local ROW = #NewYear.Tiers * TILE_W + (#NewYear.Tiers - 1) * GAP
local TILES_TOP = 108
local GREETING_SECONDS = 9
local LAST_SECONDS = 10

local PART_ICON: { [string]: string } = { fragments = "gem", crate = "chest", coins = "coin", luck = "flask" }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function claimable(now: number): number?
	return NewYearRules.claimable(
		{ points = number("NewYearPoints"), claimed = number("NewYearClaimed"), step = 0 },
		now
	)
end

-- « 9 j 4 h », « 4 h 12 min » ou « 12 min ».
local function leftText(seconds: number): string
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes >= 1440 then
		return text("newYear.days", minutes // 1440, minutes % 1440 // 60)
	elseif minutes >= 60 then
		return text("daily.hours", minutes // 60, minutes % 60)
	end
	return text("daily.minutes", minutes)
end

local function rewardsOf(tier: NewYear.Tier): { { icon: string, label: string } }
	local list = {}
	for _, part in tier.parts do
		local icon = if part.crateId == "choice" then "chest_choice" else PART_ICON[part.kind] or "gift"
		table.insert(list, { icon = icon, label = "x" .. tostring(part.count or 1) })
	end
	if tier.dynamite ~= nil then
		table.insert(list, { icon = "bolt", label = "x" .. tostring(tier.dynamite) })
	end
	return list
end

local seen = false -- fenêtre ouverte au moins une fois pendant cette visite

-- État pour le bouton « Cadeaux » (GiftsUI), nil hors de l'event. Après la fin : seulement s'il reste un palier à prendre.
function NewYearUI.status(): { ready: boolean, detail: string, call: boolean? }?
	local now = EventClock.now()
	local ready = claimable(now) ~= nil
	if not ready and not NewYearRules.isOn(now) then
		return nil
	end
	local points = number("NewYearPoints")
	local nextTier = NewYear.Tiers[math.min(NewYearRules.reached(points) + 1, #NewYear.Tiers)]
	return {
		ready = ready,
		detail = if ready then text("gifts.ready") else string.format("%d / %d", points, nextTier.points),
		call = not seen,
	}
end

-- « L'event est lancé ! » : un message à fermer, une seule fois par joueur, après le film (ou à l'arrivée). Un débutant l'a quand son bouton
-- « Cadeaux » apparaît : c'est là que sont les récompenses.
local function announce(gui: ScreenGui)
	local dim = new("TextButton", {
		Name = "Launch",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = ClassicUI.window(dim, {
		width = 540,
		height = 346,
		title = text("newYear.launch.title"),
		icon = "clock",
	})
	for index, row in
		{
			{ "star", text("newYear.launch.luck", tostring(NewYear.luckMultiplier)) },
			{ "coin", text("newYear.launch.income", math.floor((NewYear.incomeMultiplier - 1) * 100 + 0.5)) },
			{ "gift", text("newYear.launch.gifts", #NewYear.Tiers) },
			{ "clock", text("newYear.launch.clock") },
		}
	do
		local y = 34 + (index - 1) * 48
		BaseUI.icon(content, row[1], {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(34, y),
			Size = UDim2.fromOffset(42, 42),
		})
		BaseUI.fit(
			new("TextLabel", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(88, y),
				Size = UDim2.new(1, -112, 0, 44),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 19,
				TextColor3 = C.TEXT,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = row[2],
			}, content),
			13
		)
	end
	local ok = new("TextButton", {
		Name = "Ok",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(240, 54),
		TextSize = 24,
		Text = text("tutorial.start"),
	}, content)
	BaseUI.skinButton(ok, "vert")
	local function close()
		dim.Visible = false
	end
	ok.Activated:Connect(close)
	closeButton.Activated:Connect(close)

	task.spawn(function()
		while true do
			task.wait(1)
			local raw = player:GetAttribute("TutorialSeen")
			if type(raw) == "string" and table.find(string.split(raw, ","), NewYear.id) ~= nil then
				return
			end
			if
				type(raw) == "string"
				and NewYearRules.isOn(EventClock.now())
				and Guide.shown("g_gifts")
				and player:GetAttribute("Film") == nil
				and player:GetAttribute("ExpeditionState") == nil
				and not BaseUI.anyPanelOpen()
			then
				ScreenFlow.show("newYear", function(done)
					dim.Visible = true
					ScreenFlow.untilHidden(dim, function()
						Remotes.get(Remotes.Names.TutorialHintSeen):FireServer(NewYear.id)
						done()
					end)
				end, { priority = ScreenFlow.Priority.welcome, cover = true })
				return
			end
		end
	end)
end

function NewYearUI.start()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", {
		Name = "NewYearGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	BaseUI.hideInExpedition(gui)
	announce(gui)
	-- FENÊTRE ---------------------------------------------------------------------------------------------------------------------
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
		title = text("newYear.title"),
		icon = "clock",
	})
	local function line(y: number, size: number, color: Color3): TextLabel
		return BaseUI.fit(
			new("TextLabel", {
				Position = UDim2.new(0.5, -ROW / 2, 0, y),
				Size = UDim2.fromOffset(ROW, size + 6),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = size,
				TextColor3 = color,
			}, content),
			11
		)
	end
	local boosts = line(12, 18, T.frame)
	local howTo = line(38, 17, C.TEXT)

	local rail = new("Frame", {
		Position = UDim2.new(0.5, -ROW / 2, 0, 70),
		Size = UDim2.fromOffset(ROW, 26),
		BackgroundColor3 = C.PARCH_DARK,
	}, content)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rail)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, rail)
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.BRASS }, rail)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	local barLabel = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 17,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		ZIndex = 3,
	}, rail)

	local footer = line(TILES_TOP + TILE_H + 8, 16, C.INK_SOFT)
	-- « Revoir le film » : pour ceux qui ont raté minuit.
	local replay = new("TextButton", {
		Name = "Replay",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(0.5, ROW / 2, 0, 14),
		Size = UDim2.fromOffset(150, 44),
		TextSize = 17,
		Text = text("film.replay"),
		Visible = false,
		ZIndex = 5,
	}, content)
	BaseUI.skinButton(replay, "laiton")
	replay.Activated:Connect(function()
		dim.Visible = false
		NewYearFilm.replay()
	end)

	type Tile = { button: TextButton, state: string }
	local tiles: { Tile } = {}
	for index, tier in NewYear.Tiers do
		local final = tier.relic ~= nil
		local tile = ClassicUI.card(content, if final then Color3.fromRGB(112, 62, 176) else T.card, final)
		tile.Position = UDim2.new(0.5, (index - 1) * (TILE_W + GAP) - ROW / 2, 0, TILES_TOP)
		tile.Size = UDim2.fromOffset(TILE_W, TILE_H)
		new("TextLabel", {
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 17,
			TextColor3 = C.SEPIA,
			Text = text("newYear.points", tostring(tier.points)),
			ZIndex = 5,
		}, tile)
		if tier.relic ~= nil then
			local item = RelicInfo.getItem(tier.relic)
			local rarity = RelicInfo.getItemRarity(tier.relic)
			local icon = BaseUI.icon(tile, "clock", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 28),
				Size = UDim2.fromOffset(52, 52),
				ZIndex = 5,
			})
			if rarity ~= nil then
				ModelView.preview(tile, tier.relic, rarity.color, {
					Name = "Model",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 24),
					Size = UDim2.fromOffset(72, 62),
					ZIndex = 5,
				}, function()
					icon:Destroy()
				end)
			end
			for row, value in { if item ~= nil then text(item.nameKey) else "", text("newYear.clockBonus") } do
				BaseUI.fit(
					new("TextLabel", {
						Position = UDim2.fromOffset(4, 84 + (row - 1) * 16),
						Size = UDim2.new(1, -8, 0, 17),
						BackgroundTransparency = 1,
						Font = Enum.Font.FredokaOne,
						TextSize = 15,
						TextColor3 = if row == 1 then C.WHITE else C.SEPIA,
						Text = value,
						ZIndex = 5,
					}, tile),
					9
				)
			end
		else
			local rewards = rewardsOf(tier)
			for i, reward in rewards do
				local x = (i - 0.5) / #rewards
				BaseUI.icon(tile, reward.icon, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(x, 0, 0, 34),
					Size = UDim2.fromOffset(50, 50),
					ZIndex = 5,
				})
				new("TextLabel", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(x, 0, 0, 88),
					Size = UDim2.new(1 / #rewards, 0, 0, 22),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 19,
					TextColor3 = C.TEXT,
					Text = reward.label,
					ZIndex = 5,
				}, tile)
			end
		end
		local button = new("TextButton", {
			Name = `Tier{index}`,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -12, 0, 34),
			TextSize = 17,
			Text = "",
			ZIndex = 5,
		}, tile)
		tiles[index] = { button = button, state = "" }
		button.Activated:Connect(function()
			if tiles[index].state == "claim" then
				Remotes.get(Remotes.Names.NewYearClaim):FireServer()
				if tier.relic ~= nil then
					dim.Visible = false -- place à la carte de la relique
				end
			end
		end)
	end

	local function refreshWindow()
		local now = EventClock.now()
		local points, claimed = number("NewYearPoints"), number("NewYearClaimed")
		local ready = claimable(now)
		local on = NewYearRules.isOn(now)
		boosts.Text = if on
			then text(
				"newYear.boosts",
				math.floor((NewYear.incomeMultiplier - 1) * 100 + 0.5),
				tostring(NewYear.luckMultiplier),
				math.floor(NewYear.friendBonusPerFriend * 100 + 0.5)
			)
			else text("newYear.over")
		howTo.Text = text("newYear.howTo")
		-- Les deux lignes du haut laissent la place au bouton.
		local film = NewYearRules.filmSeen(now)
		replay.Visible = film
		for _, label in { boosts, howTo } do
			label.Size = UDim2.fromOffset(if film then ROW - 160 else ROW, label.Size.Y.Offset)
		end
		footer.Text = if on
			then text("newYear.endsIn", leftText(NewYear.endsAt - now))
			else text("newYear.graceIn", leftText(NewYear.endsAt + NewYear.graceSeconds - now))
		-- La barre avance d'un palier à l'autre à la même vitesse : le premier palier reste visible.
		local reached = NewYearRules.reached(points)
		local from = if reached > 0 then NewYear.Tiers[reached].points else 0
		local nextTier = NewYear.Tiers[reached + 1]
		local part = if nextTier ~= nil then (points - from) / (nextTier.points - from) else 0
		TweenService:Create(fill, TweenInfo.new(0.35), {
			Size = UDim2.fromScale(math.clamp((reached + part) / #NewYear.Tiers, 0.04, 1), 1),
		}):Play()
		barLabel.Text = if nextTier ~= nil
			then text("newYear.bar", tostring(points), tostring(nextTier.points))
			else text("newYear.done")
		for index, tile in tiles do
			local state = if index <= claimed then "done" elseif index == ready then "claim" else "locked"
			if state ~= tile.state then -- jamais reconstruit pendant un clic
				tile.state = state
				local old = tile.button:FindFirstChild("ButtonIcon") or tile.button:FindFirstChildOfClass("ImageLabel")
				if old ~= nil then
					old:Destroy()
				end
				tile.button.Active = state == "claim"
				tile.button.Text = if state == "claim"
					then text("playgift.claim")
					elseif state == "done" then text("playgift.done")
					else ""
				BaseUI.skinButton(
					tile.button,
					if state == "claim" then "vert" elseif state == "done" then "laiton" else "bois"
				)
				if state == "locked" then
					BaseUI.buttonIcon(tile.button, "lock", 22)
				end
			end
		end
	end

	local function open()
		dim.Visible = true
		seen = true
		refreshWindow()
	end
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local proxy = new("TextButton", { Name = "NewYearHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("newYear", dim, proxy, open)
	for _, name in { "NewYearPoints", "NewYearClaimed" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible then
				refreshWindow()
			end
		end)
	end

	-- COMPTE À REBOURS ET MINUIT --------------------------------------------------------------------------------------------------
	local skyGui = new("ScreenGui", {
		Name = "NewYearCountdownGui",
		ResetOnSpawn = false,
		DisplayOrder = 7,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	BaseUI.hideInExpedition(skyGui)
	local banner = new("Frame", {
		Name = "Countdown",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(220, 36),
		BackgroundColor3 = C.WHITE,
		Visible = false,
	}, skyGui)
	ScreenFlow.stack(banner, 2)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, banner)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(150, 90, 230), Color3.fromRGB(84, 42, 150)),
		Rotation = 90,
	}, banner)
	BaseUI.brass(banner, 2)
	BaseUI.icon(banner, "clock", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
	})
	local function bannerText(position: UDim2, size: UDim2, textSize: number, color: Color3, key: string): TextLabel
		return BaseUI.fit(
			new("TextLabel", {
				Position = position,
				Size = size,
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = textSize,
				TextColor3 = color,
				TextStrokeColor3 = C.OUTLINE,
				TextStrokeTransparency = 0.2,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = if key ~= "" then text(key) else "",
			}, banner),
			10
		)
	end
	bannerText(UDim2.fromOffset(40, 5), UDim2.new(1, -104, 0, 26), 17, C.SEPIA, "newYear.countdown")
	local timer = bannerText(UDim2.new(1, -60, 0, 5), UDim2.fromOffset(52, 26), 19, C.WHITE, "")

	-- Les gros chiffres passent par-dessus une fenêtre ouverte : personne ne rate minuit.
	local bigGui = new("ScreenGui", {
		Name = "NewYearBigGui",
		ResetOnSpawn = false,
		DisplayOrder = 480,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	BaseUI.hideInExpedition(bigGui)
	local big = new("TextLabel", {
		Name = "Big",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.8, 0.3),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = T.frame,
		Visible = false,
	}, bigGui)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 5 }, big)
	new("UITextSizeConstraint", { MaxTextSize = 110 }, big)
	local pop = new("UIScale", { Scale = 1 }, big)
	local shownBig = ""
	local function showBig(value: string)
		if NewYearShow.inHall() and not BaseUI.anyPanelOpen() then
			value = "" -- le panneau géant au-dessus du Gouffre suffit
		end
		if value == shownBig then
			return
		end
		shownBig = value
		big.Text = value
		big.Visible = value ~= ""
		if value ~= "" then
			pop.Scale = 0.5
			TweenService
				:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
		end
	end

	local greeted, ticked = 0, 0
	local function midnight(now: number)
		local at = NewYearRules.nextShow(now, NewYear.countdownSeconds)
		local tutorialDone = BaseUI.tutorialDone()
		banner.Visible = at ~= nil and tutorialDone
		if at ~= nil then
			greeted = 0
			local left = math.max(0, math.ceil(at - now))
			timer.Text = string.format("%d:%02d", left // 60, left % 60)
			if left <= LAST_SECONDS and left >= 1 then
				if ticked ~= left then
					ticked = left
					BaseUI.play("tick")
				end
				NewYearShow.setSign(tostring(left), 40, true)
				showBig(tostring(left))
				return
			end
			NewYearShow.setSign(timer.Text, 22, false)
			showBig("")
			return
		end
		local show = NewYearRules.showAt(now)
		NewYearShow.setSign(
			if player:GetAttribute("Film") == "hall" or (show ~= nil and now - show < NewYear.finaleSeconds)
				then text("newYear.sign")
				else "",
			17,
			true
		)
		if show ~= nil and now - show < GREETING_SECONDS then
			if greeted ~= show then
				greeted = show
				BaseUI.play("cheer")
			end
			showBig(text("newYear.greeting"))
		else
			showBig("")
		end
	end

	task.spawn(function()
		local lastSecond = 0
		while gui.Parent ~= nil do
			local now = EventClock.now()
			midnight(now)
			if math.floor(now) ~= lastSecond then
				lastSecond = math.floor(now)
				if dim.Visible and lastSecond % 30 == 0 then
					refreshWindow()
				end
			end
			task.wait(0.2)
		end
	end)
end

return NewYearUI
