--!strict

-- ÉCHANGE direct, côté joueur (refait le 2026-12-29). N'affiche que l'état envoyé par le serveur (TradeState) et n'envoie que des intentions.
-- 1. Près d'un autre joueur, un bouton « Échanger » dans le monde (dessiné par DigPromptUI) : aucun bouton de plus à l'écran.
-- 2. L'invitation reçue est un bandeau de la pile du haut, avec son compte à rebours.
-- 3. La fenêtre : mes reliques à gauche, les deux offres à droite. Reliques contre reliques, sans pièces ; les identiques sont regroupées (« x5 »).
-- Interrupteur : Settings.Features.trade (coupé = rien n'est créé).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local ConveyorView = require(script.Parent.ConveyorView)
local DigKit = require(script.Parent.DigKit)
local ModelView = require(script.Parent.ModelView)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local Format = require(ReplicatedStorage.Shared.Format)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)
local TradeRules = require(ReplicatedStorage.Shared.TradeRules)

local C = BaseUI.Colors
local new = BaseUI.new

local CELL = Vector2.new(70, 68)
local GAP = 6
local LEFT_WIDTH = 322 -- 4 cases de large
local RIGHT_WIDTH = 398 -- 5 cases de large
local BODY_HEIGHT = 322
local PROMPT_SECONDS = 0.3 -- rythme de mise à jour des boutons « Échanger »

local TradeUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

type Entry = TradeRules.Listed

local function incomeOf(entry: { itemId: string, mutationId: string? }): number
	local description = ConveyorView.describe({ itemId = entry.itemId, mutationId = entry.mutationId })
	return if description ~= nil then description.income else 0
end

-- GRILLES -----------------------------------------------------------------------------------------------------------------------

type Grid = { frame: Frame, title: TextLabel, total: TextLabel, confirmed: (boolean) -> (), set: ({ Entry }) -> () }

-- Un cadre avec un titre, le revenu total et une liste de petites cases qui défile. Les cases restent en place d'une mise à jour à l'autre :
-- reconstruire les aperçus 3D à chaque appui ferait clignoter la liste et perdre la position.
local function makeGrid(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	onTap: (stack: TradeRules.Stack) -> ()
): Grid
	local frame = new("Frame", {
		Name = name,
		Position = position,
		Size = size,
		BackgroundColor3 = C.PARCH_DARK,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	local stroke = new("UIStroke", { Color = C.GOLD, Thickness = 2.5 }, frame)
	local function header(props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = Enum.Font.FredokaOne
		props.TextSize = 19
		return new("TextLabel", props, frame)
	end
	local title = header({
		Name = "Heading",
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -150, 0, 24),
		TextColor3 = C.SEPIA,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	local total = header({
		Name = "Total",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 4),
		Size = UDim2.fromOffset(94, 24),
		TextColor3 = C.TEXT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})
	local check = BaseUI.icon(frame, "check", {
		Name = "Ready",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -104, 0, 16),
		Size = UDim2.fromOffset(30, 30),
		Visible = false,
	})
	local list = new("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(4, 30),
		Size = UDim2.new(1, -6, 1, -34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.GOLD,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, frame)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 4),
	}, list)
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(CELL.X, CELL.Y),
		CellPadding = UDim2.fromOffset(GAP, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)

	type Cell = { button: TextButton, count: TextLabel, stack: TradeRules.Stack }
	local cells: { [string]: Cell } = {}

	local function build(stack: TradeRules.Stack): Cell
		local description = ConveyorView.describe({ itemId = stack.itemId, mutationId = stack.mutationId })
		local color = if description ~= nil then description.color else C.MUTED
		local shown = BaseUI.readable(color)
		local button = new("TextButton", {
			Name = "Relic",
			BackgroundColor3 = Color3.new(1, 1, 1),
			AutoButtonColor = false,
			Text = "",
		}, list)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, button)
		new("UIGradient", {
			Color = ColorSequence.new(color:Lerp(C.OUTLINE, 0.25), color:Lerp(C.OUTLINE, 0.72)),
			Rotation = 90,
		}, button)
		new("UIStroke", {
			Color = shown,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, button)
		local preview = ModelView.preview(button, stack.itemId, shown, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(50, 50),
		}, function() end)
		if preview == nil then
			BaseUI.gem(button, 30, UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0), shown)
		end
		DigKit.text(button, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -1),
			Size = UDim2.new(1, -4, 0, 18),
			TextSize = 16,
			Text = text("ui.perSecondPlus", Format.number(if description ~= nil then description.income else 0)),
			ZIndex = 3,
		}, 2)
		local count = DigKit.text(button, {
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 1),
			Size = UDim2.fromOffset(40, 20),
			TextSize = 19,
			TextColor3 = DigKit.GOLD,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			ZIndex = 3,
		}, 2.5)
		local cell: Cell = { button = button, count = count, stack = stack }
		button.Activated:Connect(function()
			BaseUI.playClick()
			onTap(cell.stack)
		end)
		return cell
	end

	return {
		frame = frame,
		title = title,
		total = total,
		-- Offre confirmée : cadre vert et coche.
		confirmed = function(on: boolean)
			check.Visible = on
			stroke.Color = if on then C.FOREST else C.GOLD
			stroke.Thickness = if on then 4 else 2.5
		end,
		set = function(entries: { Entry })
			local stacks = TradeRules.stacks(entries)
			table.sort(stacks, function(a, b)
				local left, right = incomeOf(a), incomeOf(b)
				if left ~= right then
					return left > right
				end
				return a.key < b.key
			end)
			local kept: { [string]: boolean } = {}
			local income = 0
			for index, stack in stacks do
				kept[stack.key] = true
				income += incomeOf(stack) * #stack.ids
				local cell = cells[stack.key]
				if cell == nil then
					cell = build(stack)
					cells[stack.key] = cell
				end
				cell.stack = stack
				cell.button.LayoutOrder = index
				cell.count.Text = if #stack.ids > 1 then "x" .. #stack.ids else ""
			end
			for key, cell in cells do
				if not kept[key] then
					cell.button:Destroy()
					cells[key] = nil
				end
			end
			total.Text = if #stacks > 0 then text("ui.perSecondPlus", Format.number(income)) else ""
		end,
	}
end

-- BOUTON DU MONDE ---------------------------------------------------------------------------------------------------------------

local function rootOf(other: Player): BasePart?
	local character = other.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function available(other: Player): boolean
	return other:GetAttribute("TradeReady") == true
		and other:GetAttribute("Trading") ~= true
		and other:GetAttribute("ExpeditionState") ~= "inExpedition"
end

local function startPrompts(request: RemoteEvent, isBusy: () -> boolean)
	local prompts: { [Player]: ProximityPrompt } = {}
	local function promptFor(other: Player, root: BasePart): ProximityPrompt
		local prompt = prompts[other]
		if prompt ~= nil and prompt:IsDescendantOf(root) then
			return prompt
		end
		local point = Instance.new("Attachment")
		point.Name = "TradePoint"
		point.Position = Vector3.new(0, 0.5, 0) -- à hauteur du torse : Roblox cache une invite dont le point sort de l'écran
		point.Parent = root
		local created = Instance.new("ProximityPrompt")
		created.Name = "TradePrompt"
		created.Style = Enum.ProximityPromptStyle.Custom
		created.ActionText = text("trade.button")
		created.ObjectText = other.DisplayName
		created.KeyboardKeyCode = Enum.KeyCode.T
		created.GamepadKeyCode = Controls.Prompt.trade
		created.MaxActivationDistance = Social2.Trade.range
		created.RequiresLineOfSight = false
		created.Enabled = false
		created:SetAttribute("TradeWith", other.UserId)
		created.Parent = point
		created.Triggered:Connect(function()
			BaseUI.playClick()
			request:FireServer(other.UserId)
		end)
		prompts[other] = created
		return created
	end
	Players.PlayerRemoving:Connect(function(other)
		prompts[other] = nil
	end)
	task.spawn(function()
		while true do
			local mine = rootOf(player)
			-- Pendant la Nuit des Voleurs on court après les voleurs : pas de bouton d'échange sous le doigt.
			local allowed = mine ~= nil
				and available(player)
				and BaseUI.tutorialDone()
				and not isBusy()
				and not BaseUI.anyPanelOpen()
				and not (Settings.Features.heistNight and HeistRules.isActive(Workspace:GetServerTimeNow()))
				and TradeRules.inZone(mine.Position.X, mine.Position.Z)
			for _, other in Players:GetPlayers() do
				local root = rootOf(other)
				if other ~= player and root ~= nil then
					promptFor(other, root).Enabled = allowed
						and available(other)
						and TradeRules.inZone(root.Position.X, root.Position.Z)
				end
			end
			task.wait(PROMPT_SECONDS)
		end
	end)
end

-- INVITATION --------------------------------------------------------------------------------------------------------------------

type Invite = { show: (name: string, seconds: number) -> (), hide: () -> () }

local function makeInvite(respond: RemoteEvent): Invite
	local gui = new("ScreenGui", {
		Name = "TradeInviteGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local frame = new("Frame", {
		Name = "Invite",
		Size = UDim2.fromOffset(426, 78),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
	}, gui)
	ScreenFlow.stack(frame, 5.5)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.PARCH_LIGHT, C.PARCH) }, frame)
	new("UIStroke", { Color = C.GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	local scale = new("UIScale", {}, frame)
	local function fit()
		scale.Scale = BaseUI.hudScale(gui)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	BaseUI.icon(frame, "friends", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 40, 0.5, 0),
		Size = UDim2.fromOffset(68, 68),
	})
	local title = DigKit.text(frame, {
		Name = "Heading",
		Position = UDim2.fromOffset(78, 10),
		Size = UDim2.fromOffset(126, 30),
		TextSize = 24,
		TextColor3 = DigKit.GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, 2)
	BaseUI.fit(title, 13)
	local detail = DigKit.text(frame, {
		Name = "Detail",
		Position = UDim2.fromOffset(78, 41),
		Size = UDim2.fromOffset(126, 24),
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, 2)
	BaseUI.fit(detail, 12)
	local token = 0
	local function hide()
		token += 1
		frame.Visible = false
	end
	local function answer(name: string, label: string, kind: string, x: number, width: number, accept: boolean)
		local button = new("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, x, 0.5, 0),
			Size = UDim2.fromOffset(width, 62),
			TextSize = 19,
			Text = label,
		}, frame)
		BaseUI.skinButton(button, kind)
		button.Activated:Connect(function()
			BaseUI.playClick()
			hide()
			respond:FireServer(accept)
		end)
	end
	answer("Accept", text("trade.accept"), "vert", -112, 104, true)
	answer("Decline", text("trade.decline"), "velours", -10, 96, false)
	return {
		hide = hide,
		show = function(name: string, seconds: number)
			token += 1
			local mine = token
			local untilTime = Workspace:GetServerTimeNow() + seconds
			title.Text = name
			frame.Visible = true
			BaseUI.play("open")
			task.spawn(function()
				while mine == token do
					local left = math.ceil(untilTime - Workspace:GetServerTimeNow())
					if left <= 0 then
						hide()
						return
					end
					detail.Text = text("trade.incoming", left)
					task.wait(0.25)
				end
			end)
		end,
	}
end

-- FENÊTRE -----------------------------------------------------------------------------------------------------------------------

function TradeUI.start()
	if not Settings.Features.trade then
		return
	end
	local offerRemote = Remotes.get(Remotes.Names.TradeOffer)
	local confirmRemote = Remotes.get(Remotes.Names.TradeConfirm)
	local cancelRemote = Remotes.get(Remotes.Names.TradeCancel)
	local invite = makeInvite(Remotes.get(Remotes.Names.TradeRespond))

	local gui = new("ScreenGui", {
		Name = "TradeGui",
		ResetOnSpawn = false,
		DisplayOrder = 20, -- au-dessus d'une fenêtre restée ouverte
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	dim:SetAttribute("GamepadKeepOpen", true) -- manette : B va sur la croix, qui annule l'échange
	local _, content, close = ClassicUI.window(dim, {
		width = LEFT_WIDTH + RIGHT_WIDTH + 48,
		height = 442,
		title = text("trade.title"),
		icon = "friends",
	})
	local body = new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		BackgroundTransparency = 1,
	}, content)

	local state: any = nil
	local offered: { string } = {} -- mon offre, mise à jour tout de suite ; l'état du serveur la remplace à son arrivée
	local info: TextLabel
	local infoToken = 0
	local render: () -> ()

	-- Le nom de la relique touchée remplace un moment la phrase d'aide (les cases sont trop petites pour l'écrire).
	local function say(message: string?)
		infoToken += 1
		local mine = infoToken
		info.Text = message or text("trade.hint")
		info.TextColor3 = if message ~= nil then C.TEXT else C.INK_SOFT
		if message ~= nil then
			task.delay(3, function()
				if mine == infoToken then
					say(nil)
				end
			end)
		end
	end
	local function sayName(stack: TradeRules.Stack)
		local description = ConveyorView.describe({ itemId = stack.itemId, mutationId = stack.mutationId })
		if description ~= nil then
			say(description.name .. " · " .. description.rarityName)
		end
	end
	local function send()
		offerRemote:FireServer(offered)
		render()
	end

	local inventory = makeGrid(
		body,
		"Inventory",
		UDim2.fromOffset(0, 0),
		UDim2.fromOffset(LEFT_WIDTH, BODY_HEIGHT),
		function(stack)
			if #offered >= Social2.Trade.maxRelicsPerSide then
				say(text("trade.full", Social2.Trade.maxRelicsPerSide))
				return
			end
			if RebirthRules.isRequiredItem(stack.itemId, tonumber(player:GetAttribute("Rebirths")) or 0) then
				say(text("err.trade.protected")) -- permis (choix du propriétaire), mais on prévient
			else
				sayName(stack)
			end
			table.insert(offered, stack.ids[1])
			send()
		end
	)
	local half = (BODY_HEIGHT - 8) / 2
	local theirs =
		makeGrid(body, "Theirs", UDim2.new(1, -RIGHT_WIDTH, 0, 0), UDim2.fromOffset(RIGHT_WIDTH, half), sayName)
	local mine = makeGrid(
		body,
		"Mine",
		UDim2.new(1, -RIGHT_WIDTH, 0, half + 8),
		UDim2.fromOffset(RIGHT_WIDTH, half),
		function(stack)
			sayName(stack)
			local index = table.find(offered, stack.ids[#stack.ids])
			if index ~= nil then
				table.remove(offered, index)
				send()
			end
		end
	)
	inventory.title.Text = text("ui.myRelics")
	mine.title.Text = text("trade.mine")
	BaseUI.fit(theirs.title, 12)

	info = new("TextLabel", {
		Name = "Info",
		Position = UDim2.fromOffset(2, BODY_HEIGHT + 10),
		Size = UDim2.fromOffset(LEFT_WIDTH - 4, 58),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 18,
		TextWrapped = true,
		Text = "",
	}, body)
	say(nil)
	local function action(name: string, x: number, width: number): TextButton
		return new("TextButton", {
			Name = name,
			Position = UDim2.new(1, x, 0, BODY_HEIGHT + 10),
			Size = UDim2.fromOffset(width, 60),
			TextSize = 21,
			TextWrapped = true,
			Text = "",
		}, body)
	end
	local cancel = action("Cancel", -RIGHT_WIDTH, 132)
	cancel.Text = text("trade.cancel")
	BaseUI.skinButton(cancel, "velours")
	local confirm = action("Confirm", -RIGHT_WIDTH + 142, RIGHT_WIDTH - 142)
	local confirmKind = ""
	local function setConfirm(kind: string, label: string)
		if confirm.Text ~= label then
			confirm.Text = label
		end
		if confirmKind ~= kind then -- skinButton recrée les couches du bouton : seulement si la sorte change
			confirmKind = kind
			BaseUI.skinButton(confirm, kind)
		end
	end

	local function refreshConfirm()
		if state == nil then
			return
		end
		local left = math.ceil((tonumber(state.readyAt) or 0) - Workspace:GetServerTimeNow())
		if #offered == 0 and #state.theirs == 0 then
			setConfirm("bois", text("trade.nothing"))
		elseif state.confirmed.me then
			setConfirm("bois", text("trade.waiting", state.partner))
		elseif left > 0 then
			setConfirm("bois", text("trade.wait", left))
		elseif #state.theirs == 0 then
			setConfirm("orange", text("trade.gift")) -- je donne et ne reçois rien : l'arnaque la plus courante
		else
			setConfirm("vert", text("trade.confirm"))
		end
	end

	render = function()
		if state == nil then
			return
		end
		local isOffered: { [string]: boolean } = {}
		for _, id in offered do
			isOffered[id] = true
		end
		local kept: { Entry }, given: { Entry } = {}, {}
		for _, entry in state.myRelics do
			table.insert(if isOffered[entry.id] then given else kept, entry)
		end
		inventory.set(kept)
		inventory.total.Text = "" -- le revenu ne compte que dans les offres
		mine.set(given)
		theirs.set(state.theirs)
		theirs.title.Text = text("trade.theirs", state.partner)
		mine.confirmed(state.confirmed.me)
		theirs.confirmed(state.confirmed.them)
		refreshConfirm()
	end

	cancel.Activated:Connect(function()
		BaseUI.playClick()
		cancelRemote:FireServer()
	end)
	close.Activated:Connect(function()
		BaseUI.playClick()
		cancelRemote:FireServer()
	end)
	confirm.Activated:Connect(function()
		if confirmKind == "bois" then
			return
		end
		BaseUI.playClick()
		confirmRemote:FireServer()
	end)

	-- Bouton FANTÔME pour BaseUI (comme MarketUI) : les autres écrans savent qu'une fenêtre est ouverte.
	local proxy = new("TextButton", { Name = "TradeHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("trade", dim, proxy)

	Remotes.get(Remotes.Names.TradeIncoming).OnClientEvent:Connect(function(name: any, _userId: any, seconds: any)
		if type(name) == "string" and type(seconds) == "number" then
			invite.show(name, seconds)
		end
	end)
	Remotes.get(Remotes.Names.TradeState).OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			state = nil -- échange fermé (fait, refusé ou annulé : le message vient par Notify)
			dim.Visible = false
			return
		end
		invite.hide()
		local opening = state == nil
		state = payload
		offered = {}
		for _, entry in payload.mine do
			table.insert(offered, entry.id)
		end
		if opening then
			say(if #payload.myRelics == 0 then text("trade.none") else nil)
		end
		render()
		dim.Visible = true
	end)
	task.spawn(function()
		while true do
			if dim.Visible then
				refreshConfirm()
			end
			task.wait(0.1)
		end
	end)

	startPrompts(Remotes.get(Remotes.Names.TradeRequest), function(): boolean
		return state ~= nil
	end)
end

return TradeUI
