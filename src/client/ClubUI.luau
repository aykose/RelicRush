--!strict

-- Fenêtre des CLUBS (2027-01-01), ouverte par le bouton « Club » (l'ancien « Amis », InviteUI : pas un bouton de plus). Trois pages :
-- sans Club (en créer un, ou en rejoindre un), création, et son Club (bannière, coffres de la semaine, membres, invitations).
-- AFFICHAGE et intentions (ClubAction) : le serveur décide de tout (ClubService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local ClubBanner = require(script.Parent.ClubBanner)
local LocaleFont = require(script.Parent.LocaleFont)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

local C = BaseUI.Colors
local new = BaseUI.new
local Config = Social2.Clubs

local ClubUI = {}

local player = Players.LocalPlayer

local LEFT_W, RIGHT_X, RIGHT_W, PAGE_H = 226, 256, 434, 332
local NIGHT = Color3.fromRGB(36, 48, 104) -- carte de la bannière

local inviteFriends: () -> () = function() end
local claimableChanged = Instance.new("BindableEvent")
ClubUI.claimableChanged = claimableChanged.Event -- (nombre de coffres à prendre) : pastille du bouton

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function act(...: any)
	Remotes.get(Remotes.Names.ClubAction):FireServer(...)
end

local function label(parent: Instance, at: UDim2, size: UDim2, height: number, color: Color3, value: string): TextLabel
	local result = new("TextLabel", {
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = height,
		TextColor3 = color,
		Text = value,
		ZIndex = 6,
	}, parent)
	LocaleFont.playerText(result)
	return BaseUI.fit(result, 11)
end

local function button(
	parent: Instance,
	at: UDim2,
	size: Vector2,
	kind: string,
	value: string,
	action: () -> ()
): TextButton
	local result = new("TextButton", {
		Position = at,
		Size = UDim2.fromOffset(size.X, size.Y),
		TextSize = 19,
		Text = value,
		ZIndex = 6,
	}, parent)
	BaseUI.skinButton(result, kind)
	result.Activated:Connect(action)
	return result
end

-- Action qu'on regretterait : le premier toucher demande « Sûr ? », le second agit.
local function sureButton(parent: Instance, at: UDim2, size: Vector2, value: string, action: () -> ())
	local armed = false
	local result: TextButton
	result = button(parent, at, size, "velours", value, function()
		if armed then
			action()
			return
		end
		armed = true
		result.Text = text("club.sure")
		task.delay(3, function()
			armed = false
			if result.Parent ~= nil then
				result.Text = value
			end
		end)
	end)
	result.TextSize = 15
end

local function scroller(parent: Instance, y: number, height: number): ScrollingFrame
	local list = new("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(8, y),
		Size = UDim2.new(1, -16, 0, height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.BRASS,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
	}, parent)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return list
end

local function row(list: Instance, order: number, height: number): Frame
	local result = new("Frame", {
		Size = UDim2.new(1, -10, 0, height),
		BackgroundColor3 = C.PARCH_DARK,
		BackgroundTransparency = 0.25,
		LayoutOrder = order,
		ZIndex = 5,
	}, list)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, result)
	return result
end

local function leftText(target: TextLabel): TextLabel
	target.TextXAlignment = Enum.TextXAlignment.Left
	return target
end

local names: { [number]: string } = {}
local function showName(target: TextLabel, userId: number)
	local present = Players:GetPlayerByUserId(userId)
	if present ~= nil then
		names[userId] = present.DisplayName
	end
	target.Text = names[userId] or "..."
	if names[userId] == nil then
		task.spawn(function()
			local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
			if ok then
				names[userId] = name
				target.Text = name
			end
		end)
	end
end

local function portrait(parent: Instance, userId: number)
	local image = new("ImageLabel", {
		Position = UDim2.fromOffset(5, 4),
		Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = C.WOOD_LIGHT,
		Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`,
		ZIndex = 6,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, image)
	new("UIStroke", { Color = C.BRASS, Thickness = 2 }, image)
end

-- Barre des trois coffres : ils sont à distance égale, la barre avance entre deux.
local function chests(parent: Instance, club: any)
	local count = #Config.Tiers
	local rail = new("Frame", {
		Position = UDim2.fromOffset(22, 84),
		Size = UDim2.new(1, -82, 0, 18),
		BackgroundColor3 = C.PARCH_DARK,
		ZIndex = 5,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rail)
	new("UIStroke", { Color = C.BRASS, Thickness = 2 }, rail)
	local filled, before = 0, 0
	for _, tier in Config.Tiers do
		filled += math.clamp((club.blocks - before) / (tier.blocks - before), 0, 1) / count
		before = tier.blocks
	end
	local fill = new("Frame", {
		Size = UDim2.fromScale(filled, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = filled > 0.01,
		ZIndex = 5,
	}, rail)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	new("UIGradient", { Color = ClassicUI.Theme.plate, Rotation = 90 }, fill)
	local ready: { [number]: boolean } = {}
	for _, claim in club.claimable do
		ready[claim.tier] = true
	end
	for index, tier in Config.Tiers do
		local taken = index <= club.claimed
		local reached = club.blocks >= tier.blocks
		local size = 44 + index * 6
		local chest = BaseUI.icon(rail, "chest", {
			Name = "Chest" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(index / count, 0, 0.5, -4),
			Size = UDim2.fromOffset(size, size),
			ImageTransparency = if taken then 0.45 else 0,
			ImageColor3 = if reached then Color3.new(1, 1, 1) else Color3.fromRGB(150, 130, 140),
			ZIndex = 7,
		})
		if taken then
			BaseUI.icon(chest, "check", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.6, 0.6),
				ZIndex = 8,
			})
		elseif ready[index] then
			ClassicUI.sparkle(chest, UDim2.fromScale(0.9, 0.12), 22)
			ClassicUI.sparkle(chest, UDim2.fromScale(0.08, 0.7), 15, 0.5)
		end
		local goal = label(
			rail,
			UDim2.new(index / count, -40, 1, 15),
			UDim2.fromOffset(80, 18),
			15,
			if reached then C.FOREST else C.TEXT,
			Format.number(tier.blocks)
		)
		goal.ZIndex = 7
		-- Ce qu'il y a dedans, au-dessus du coffre.
		local inside = new("Frame", {
			Name = "Inside" .. index,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(index / count, 0, 0, -28),
			Size = UDim2.fromOffset(90, 20),
			BackgroundTransparency = 1,
			ZIndex = 7,
		}, rail)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}, inside)
		for order, part in tier.parts do
			BaseUI.icon(inside, if part.kind == "crate" then "chest" else "gem", {
				Size = UDim2.fromOffset(20, 20),
				LayoutOrder = order * 2,
				ZIndex = 7,
			})
			new("TextLabel", {
				Size = UDim2.fromOffset(0, 20),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 15,
				TextColor3 = C.GOLD_LIGHT,
				Text = `x{part.count or 1}`,
				LayoutOrder = order * 2 + 1,
				ZIndex = 7,
			}, inside)
		end
	end
end

function ClubUI.openInvite(friends: () -> ())
	inviteFriends = friends
	BaseUI.openPanel("club")
end

local function buildInvite(): (GuiObject, (string, string, string, string, number) -> ())
	local gui = new("ScreenGui", {
		Name = "ClubInviteGui",
		ResetOnSpawn = false,
		DisplayOrder = 18,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, close =
		ClassicUI.window(dim, { width = 400, height = 326, title = text("club.title"), icon = "friends" })
	local page: Frame? = nil
	local function hide()
		dim.Visible = false
	end
	close.Activated:Connect(hide)
	return dim,
		function(id, name, tag, from, seconds)
			if page ~= nil then
				page:Destroy()
			end
			local current =
				new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 }, content)
			page = current
			label(current, UDim2.fromOffset(20, 6), UDim2.new(1, -40, 0, 24), 19, C.TEXT, text("club.invited", from))
			ClubBanner.draw(current, name, tag, UDim2.new(0.5, 0, 0, 46), 82)
			label(current, UDim2.fromOffset(20, 194), UDim2.new(1, -40, 0, 28), 24, C.GOLD_LIGHT, name)
			button(current, UDim2.new(0.5, -166, 0, 228), Vector2.new(160, 46), "laiton", text("guide.later"), hide)
			button(current, UDim2.new(0.5, 6, 0, 228), Vector2.new(160, 46), "vert", text("club.join"), function()
				act("join", id)
				hide()
			end)
			task.delay(seconds, function()
				if page == current then
					hide()
				end
			end)
		end
end

function ClubUI.start()
	if not Settings.Features.clubs then
		return
	end
	local gui = new("ScreenGui", {
		Name = "ClubGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, close =
		ClassicUI.window(dim, { width = 720, height = 396, title = text("club.title"), icon = "friends" })

	local club: any = nil
	local open: { any }? = nil -- Clubs ouverts ; nil = pas encore reçus
	local creating = false
	local inviting = false
	local page: Frame? = nil
	local render: () -> ()

	local function cards(): (Frame, Frame)
		local current = new(
			"Frame",
			{ Name = "Page", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 },
			content
		)
		page = current
		local left = ClassicUI.card(current, NIGHT, true)
		left.Name = "Left"
		left.Position = UDim2.fromOffset(16, 8)
		left.Size = UDim2.fromOffset(LEFT_W, PAGE_H)
		local right = ClassicUI.card(current, ClassicUI.Theme.card)
		right.Name = "Right"
		right.Position = UDim2.fromOffset(RIGHT_X, 8)
		right.Size = UDim2.fromOffset(RIGHT_W, PAGE_H)
		return left, right
	end

	local function home()
		local left, right = cards()
		ClubBanner.draw(left, player.DisplayName, "?", UDim2.new(0.5, 0, 0, 30), 104)
		label(left, UDim2.fromOffset(12, 226), UDim2.new(1, -24, 0, 24), 18, C.TEXT, text("club.pitch"))
		button(left, UDim2.new(0.5, -96, 0, 264), Vector2.new(192, 52), "vert", text("club.create"), function()
			creating = true
			render()
		end)
		label(right, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 26), 21, C.GOLD_LIGHT, text("club.openList"))
		local clubs = open
		if clubs == nil or #clubs == 0 then
			BaseUI.icon(right, "friends", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -24),
				Size = UDim2.fromOffset(96, 96),
				ImageTransparency = 0.3,
				ZIndex = 6,
			})
			label(
				right,
				UDim2.new(0, 20, 0.5, 36),
				UDim2.new(1, -40, 0, 26),
				19,
				C.TEXT,
				if clubs == nil then "..." else text("club.empty")
			)
			return
		end
		local list = scroller(right, 42, PAGE_H - 52)
		for index, entry in clubs do
			local line = row(list, index, 62)
			ClubBanner.draw(line, entry.name, entry.tag, UDim2.fromOffset(30, 8), 28)
			leftText(label(line, UDim2.fromOffset(62, 8), UDim2.new(1, -196, 0, 25), 20, C.GOLD_LIGHT, entry.name))
			leftText(
				label(
					line,
					UDim2.fromOffset(62, 34),
					UDim2.new(1, -196, 0, 20),
					15,
					C.SEPIA,
					text("club.members", entry.members, Config.maxMembers)
				)
			)
			button(line, UDim2.new(1, -126, 0, 9), Vector2.new(118, 44), "vert", text("club.join"), function()
				act("join", entry.id)
			end)
		end
	end

	local function create()
		local left, right = cards()
		local isOpen = true
		local banner: Frame? = nil
		local function field(y: number, caption: string, width: number, limit: number): TextBox
			leftText(label(right, UDim2.fromOffset(26, y), UDim2.fromOffset(width, 20), 16, C.SEPIA, caption))
			local box = new("TextBox", {
				Position = UDim2.fromOffset(24, y + 23),
				Size = UDim2.fromOffset(width, 46),
				BackgroundColor3 = C.PARCH_DARK,
				Font = Enum.Font.FredokaOne,
				TextSize = 23,
				TextColor3 = C.GOLD_LIGHT,
				ClearTextOnFocus = false,
				Text = "",
				ZIndex = 6,
			}, right)
			new("UICorner", { CornerRadius = UDim.new(0, 12) }, box)
			new("UIStroke", { Color = C.BRASS, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
			box:GetPropertyChangedSignal("Text"):Connect(function()
				local cut = utf8.offset(box.Text, limit + 1) -- en caractères : une lettre russe compte pour une
				if cut ~= nil and cut <= #box.Text then
					box.Text = string.sub(box.Text, 1, cut - 1)
				end
			end)
			return box
		end
		label(right, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 26), 21, C.GOLD_LIGHT, text("club.create"))
		local name = field(44, text("club.name"), 272, Config.nameMax)
		name.Name = "NameBox"
		local tag = field(44, text("club.tag"), 96, Config.tagLength)
		tag.Name = "TagBox"
		tag.Position = UDim2.fromOffset(312, 67)
		for _, child in right:GetChildren() do
			if child:IsA("TextLabel") and child.Text == text("club.tag") then
				child.Position = UDim2.fromOffset(314, 44)
			end
		end
		local function preview()
			if banner ~= nil then
				banner:Destroy()
			end
			local shownTag = if tag.Text ~= "" then Locale.upper(tag.Text) else "?"
			banner = ClubBanner.draw(left, name.Text, shownTag, UDim2.new(0.5, 0, 0, 40), 128)
		end
		local shown = label(left, UDim2.fromOffset(12, 284), UDim2.new(1, -24, 0, 30), 24, C.GOLD_LIGHT, "...")
		name:GetPropertyChangedSignal("Text"):Connect(function()
			shown.Text = if name.Text ~= "" then name.Text else "..."
			LocaleFont.playerText(shown)
			preview()
		end)
		tag:GetPropertyChangedSignal("Text"):Connect(preview)
		preview()
		-- Ouvert ou sur invitation : deux boutons, le choix est allumé. Le chef peut changer d'avis ensuite.
		local choices: { [boolean]: TextButton } = {}
		local function choose(value: boolean)
			isOpen = value
			BaseUI.skinButton(choices[true], if value then "vert" else "laiton")
			BaseUI.skinButton(choices[false], if value then "laiton" else "vert")
		end
		choices[true] = button(
			right,
			UDim2.fromOffset(24, 138),
			Vector2.new(188, 46),
			"vert",
			text("club.isOpen"),
			function()
				choose(true)
			end
		)
		choices[false] = button(
			right,
			UDim2.fromOffset(222, 138),
			Vector2.new(188, 46),
			"laiton",
			text("club.isClosed"),
			function()
				choose(false)
			end
		)
		label(right, UDim2.fromOffset(16, 194), UDim2.new(1, -32, 0, 22), 15, C.SEPIA, text("club.nameForever"))
		button(right, UDim2.fromOffset(24, 260), Vector2.new(130, 54), "laiton", text("club.back"), function()
			creating = false
			render()
		end)
		local pay = button(
			right,
			UDim2.fromOffset(166, 260),
			Vector2.new(244, 54),
			"vert",
			Format.number(Config.createPrice),
			function()
				act("create", name.Text, tag.Text, isOpen)
			end
		)
		pay.Name = "Create"
		pay.TextSize = 24
		BaseUI.buttonIcon(pay, "coin", 34, -62)
	end

	local function mine()
		local data = club
		local left, right = cards()
		local owner = data.owner == player.UserId
		ClubBanner.draw(left, data.name, data.tag, UDim2.new(0.5, 0, 0, 24), 104)
		label(left, UDim2.fromOffset(10, 212), UDim2.new(1, -20, 0, 30), 25, C.GOLD_LIGHT, data.name)
		local state = text(if data.open then "club.isOpen" else "club.isClosed")
		if owner then
			button(
				left,
				UDim2.new(0.5, -92, 0, 246),
				Vector2.new(184, 40),
				if data.open then "vert" else "laiton",
				state,
				function()
					act("setOpen", not data.open)
				end
			)
		else
			label(left, UDim2.fromOffset(10, 252), UDim2.new(1, -20, 0, 22), 17, C.SEPIA, state)
		end
		sureButton(left, UDim2.new(0.5, -60, 0, 292), Vector2.new(120, 32), text("club.leave"), function()
			act("leave")
		end)

		-- Coffres de la semaine.
		local seconds = math.max(0, data.endsAt - Workspace:GetServerTimeNow())
		leftText(
			label(
				right,
				UDim2.fromOffset(18, 8),
				UDim2.fromOffset(280, 26),
				21,
				C.GOLD_LIGHT,
				text("club.week", Format.number(data.blocks))
			)
		)
		local left2 = label(
			right,
			UDim2.fromOffset(300, 10),
			UDim2.fromOffset(116, 22),
			16,
			C.SEPIA,
			text("club.timeLeft", seconds // 86400, seconds % 86400 // 3600)
		)
		left2.TextXAlignment = Enum.TextXAlignment.Right
		chests(right, data)
		local own = 0
		for _, member in data.members do
			if member.userId == player.UserId then
				own = member.blocks
			end
		end
		if #data.claimable > 0 then
			local claim = button(
				right,
				UDim2.new(0.5, -120, 0, 138),
				Vector2.new(240, 44),
				"vert",
				text("club.claim"),
				function()
					act("claim")
				end
			)
			claim.Name = "Claim"
			BaseUI.aura(claim, true)
		else
			label(
				right,
				UDim2.fromOffset(16, 148),
				UDim2.new(1, -32, 0, 22),
				16,
				C.TEXT,
				if own < Config.minOwnBlocks
					then text("club.rule", own, Config.minOwnBlocks)
					else text("club.luck", math.round(Config.nearbyLuckBonus * 100))
			)
		end

		-- Membres, ou joueurs du serveur à inviter.
		local count = text("club.members", #data.members, Config.maxMembers)
		leftText(
			label(
				right,
				UDim2.fromOffset(18, 192),
				UDim2.fromOffset(150, 24),
				18,
				C.GOLD_LIGHT,
				if inviting then text("club.invite") else count
			)
		)
		button(right, UDim2.fromOffset(172, 186), Vector2.new(122, 36), "bleu", text("club.friends"), function()
			inviteFriends()
		end).TextSize =
			16
		button(
			right,
			UDim2.fromOffset(300, 186),
			Vector2.new(122, 36),
			if inviting then "laiton" else "vert",
			text(if inviting then "club.back" else "club.invite"),
			function()
				inviting = not inviting
				render()
			end
		).TextSize =
			16
		local list = scroller(right, 228, PAGE_H - 236)
		if inviting then
			local shown = 0
			for _, other in Players:GetPlayers() do
				if other ~= player and other:GetAttribute("ClubId") == nil then
					shown += 1
					local line = row(list, shown, 42)
					portrait(line, other.UserId)
					leftText(
						label(line, UDim2.fromOffset(50, 9), UDim2.new(1, -170, 0, 24), 18, C.TEXT, other.DisplayName)
					)
					button(line, UDim2.new(1, -112, 0, 3), Vector2.new(106, 36), "vert", text("club.invite"), function()
						act("invite", other.UserId)
					end).TextSize =
						16
				end
			end
			if shown == 0 then
				label(
					row(list, 1, 42),
					UDim2.fromOffset(8, 9),
					UDim2.new(1, -16, 0, 24),
					17,
					C.TEXT,
					text("club.nobody")
				)
			end
			return
		end
		table.sort(data.members, function(a, b)
			return if a.blocks ~= b.blocks then a.blocks > b.blocks else a.joined < b.joined
		end)
		for index, member in data.members do
			local line = row(list, index, 42)
			portrait(line, member.userId)
			local x = 50
			if member.userId == data.owner then
				BaseUI.icon(
					line,
					"crown",
					{ Position = UDim2.fromOffset(46, 7), Size = UDim2.fromOffset(28, 28), ZIndex = 6 }
				)
				x = 80
			end
			local kickable = owner and member.userId ~= player.UserId
			showName(
				leftText(label(line, UDim2.fromOffset(x, 9), UDim2.new(1, -x - 170, 0, 24), 18, C.TEXT, "")),
				member.userId
			)
			BaseUI.icon(
				line,
				"pick",
				{ Position = UDim2.new(1, -160, 0, 9), Size = UDim2.fromOffset(24, 24), ZIndex = 6 }
			)
			leftText(
				label(
					line,
					UDim2.new(1, -132, 0, 9),
					UDim2.fromOffset(60, 24),
					17,
					C.GOLD_LIGHT,
					Format.number(member.blocks)
				)
			)
			if kickable then
				sureButton(line, UDim2.new(1, -66, 0, 5), Vector2.new(60, 32), "X", function()
					act("kick", member.userId)
				end)
			end
		end
	end

	function render()
		local scroll: ScrollingFrame? = if page ~= nil then page:FindFirstChild("List", true) :: any else nil
		local offset = if scroll ~= nil then scroll.CanvasPosition else Vector2.zero
		if page ~= nil then
			page:Destroy()
			page = nil
		end
		if club ~= nil then
			mine()
		elseif creating then
			create()
		else
			home()
		end
		local list = if page ~= nil then (page :: Frame):FindFirstChild("List", true) else nil
		if list ~= nil and list:IsA("ScrollingFrame") then
			list.CanvasPosition = offset -- une mise à jour ne fait pas remonter la liste
		end
	end

	Remotes.get(Remotes.Names.ClubState).OnClientEvent:Connect(function(value: any)
		local had = club ~= nil
		club = value
		if club ~= nil then
			creating = false
		elseif had then
			inviting, open = false, nil
			if dim.Visible then
				act("list")
			end
		end
		claimableChanged:Fire(if club ~= nil then #club.claimable else 0)
		if dim.Visible and not (creating and not had) then -- jamais pendant qu'il écrit le nom
			render()
		end
	end)
	Remotes.get(Remotes.Names.ClubList).OnClientEvent:Connect(function(value: any)
		open = value
		if dim.Visible and club == nil and not creating then
			render()
		end
	end)

	close.Activated:Connect(function()
		dim.Visible = false
	end)
	local proxy = new("TextButton", { Name = "ClubHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("club", dim, proxy, function()
		creating, inviting = false, false
		if club == nil then
			act("list")
		end
		render()
		dim.Visible = true
	end)

	local inviteDim, arrange = buildInvite()
	Remotes.get(Remotes.Names.ClubInvite).OnClientEvent
		:Connect(function(id: any, name: any, tag: any, from: any, seconds: any)
			local ends = os.clock() + seconds
			ScreenFlow.show("clubInvite", function(done)
				local left = ends - os.clock()
				if left < 3 or club ~= nil then
					done() -- trop tard, ou déjà dans un Club
					return
				end
				arrange(id, name, tag, from, left)
				inviteDim.Visible = true
				ScreenFlow.untilHidden(inviteDim, done)
			end, { cover = true })
		end)
end

return ClubUI
