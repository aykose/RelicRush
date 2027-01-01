--!strict

-- Présentation des boutons (Config/Guide) : un voile sombre, le VRAI bouton éclairé, une phrase. Le toucher fait son action normale.
-- Ce module dit aussi quels boutons sont affichés : un débutant n'a que ceux qu'on lui a présentés (`Guide.shown`, `Guide.changed`).
-- Affichage seulement ; le serveur retient ce qui a été vu (TutorialHintSeen).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GuideConfig = require(ReplicatedStorage.Shared.Config.Guide)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)
local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local C = BaseUI.Colors
local new = BaseUI.new
local player = Players.LocalPlayer

local Guide = {}

local changedEvent = Instance.new("BindableEvent")
Guide.changed = changedEvent.Event -- un bouton apparaît

local BUBBLE = Vector2.new(250, 84)
local PAD = 7 -- px autour du bouton éclairé
local EDGE = 80 -- px : le voile dépasse de l'écran, aucun bord clair
local VEIL = 0.35 -- transparence du voile

local buttons: { [string]: GuiObject } = {}
local lit: { [string]: boolean } = {} -- déjà affiché pendant cette partie : un bouton ne disparaît plus
local touched: { [string]: boolean } = {} -- présenté pendant cette partie (le serveur répond un peu après)
local mine: any = nil
local giftReady = false
local cardAt = -math.huge -- dernière fois qu'une carte était ouverte
local toolsSince: number? = nil -- depuis quand la pioche peut être améliorée
local CARD_GAP = 1.5 -- s : deux cartes de reliques peuvent se suivre

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

function Guide.insideMuseum(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local museums = Workspace:FindFirstChild("Museums")
	if museums == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	for _, museum in museums:GetChildren() do
		local floor = museum:FindFirstChild("Floor")
		if museum:GetAttribute("OwnerUserId") == player.UserId and floor ~= nil and floor:IsA("BasePart") then
			local offset = floor.CFrame:PointToObjectSpace(root.Position)
			return math.abs(offset.X) <= floor.Size.X / 2 and math.abs(offset.Z) <= floor.Size.Z / 2 and offset.Y >= -14
		end
	end
	return false
end

local function count(state: string): number
	local total = 0
	for _, gangue in if mine ~= nil then mine.gangues or {} else {} do
		if gangue.state == state then
			total += 1
		end
	end
	return total
end

local function canBuyPickaxe(): boolean
	if mine == nil or type(mine.pickaxe) ~= "number" or type(mine.site) ~= "string" then
		return false
	end
	local site = PitRules.getSite(mine.site)
	local price = if site ~= nil then ToolRules.nextPickaxePrice(mine.pickaxe, site, number("Rebirths")) else nil
	return price ~= nil and number("Coins") >= price
end

local function context(): GuideRules.Context
	local seen = table.clone(touched)
	local raw = player:GetAttribute("TutorialSeen")
	for id in string.gmatch(if type(raw) == "string" then raw else "", "[^,]+") do
		seen[id] = true
	end
	return {
		tutorialDone = BaseUI.tutorialDone(),
		goal = number("GoalStep"),
		rebirths = number("Rebirths"),
		seen = seen,
		bag = count("bag"),
		working = count("queued") + count("restoring") + count("ready"),
		cards = os.clock() - cardAt < CARD_GAP,
		toolsWait = if toolsSince ~= nil then os.clock() - toolsSince else 0,
		atHome = Guide.insideMuseum(),
		canBuyPickaxe = canBuyPickaxe(),
		giftReady = giftReady,
	}
end

-- Le bouton `id` (Config/Guide : List ou Later) doit-il être à l'écran ?
function Guide.shown(id: string): boolean
	return lit[id] == true
end

-- Le vrai bouton à éclairer.
function Guide.register(id: string, button: GuiObject)
	buttons[id] = button
end

function Guide.update(payload: any)
	mine = payload
end

function Guide.setGiftReady(ready: boolean)
	giftReady = ready
end

-- Où mène le chemin au sol après le tutoriel (TutorialUI) : "night" (socle de la Gangue de nuit), "dig" (Gouffre) ou nil.
function Guide.pathStep(): string?
	if mine == nil then
		return nil
	end
	local ctx = context()
	return if GuideRules.wantsNight(ctx) then "night" elseif GuideRules.wantsPit(ctx) then "dig" else nil
end

local function onScreen(object: GuiObject): boolean
	local current: Instance? = object
	while current ~= nil and not current:IsA("ScreenGui") do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return current ~= nil and (current :: ScreenGui).Enabled and object.AbsoluteSize.X > 0
end

-- Rien d'autre ne demande l'attention du joueur.
local function calm(): boolean
	local phase = HeistRules.phase(Workspace:GetServerTimeNow())
	return not phase.active
		and not phase.warning
		and not BaseUI.anyPanelOpen()
		and player:GetAttribute("ExpeditionState") == nil
		and player:GetAttribute("Film") == nil
		and player:GetAttribute("CarriedItemId") == nil
		and player:GetAttribute("NetShown") ~= true
end

-- Voile et bouton éclairé. `finish(answer)` est appelé une seule fois : "touched", "later" ou "timeout".
local function spotlight(entry: GuideConfig.Entry, target: GuiObject, finish: (string) -> ())
	local gui = new("ScreenGui", {
		Name = "GuideGui",
		ResetOnSpawn = false,
		DisplayOrder = 30,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.None,
	}, player:WaitForChild("PlayerGui"))
	-- Quatre panneaux autour du bouton : ils assombrissent ET arrêtent le doigt. Le trou laisse passer vers le vrai bouton.
	local veils: { TextButton } = {}
	for index = 1, 4 do
		veils[index] = new("TextButton", {
			Name = "Veil" .. index,
			BackgroundColor3 = C.BACKDROP,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
		}, gui)
		TweenService:Create(veils[index], TweenInfo.new(0.25), { BackgroundTransparency = VEIL }):Play()
	end
	local ring = new("Frame", { Name = "Ring", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, ring)
	new("UIStroke", { Color = C.GOLD_LIGHT, Thickness = 4 }, ring)
	local pulse = new("UIScale", { Scale = 1 }, ring)
	TweenService
		:Create(
			pulse,
			TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.1 }
		)
		:Play()

	local bubble = new("Frame", {
		Name = "Bubble",
		Size = UDim2.fromOffset(BUBBLE.X, BUBBLE.Y),
		BackgroundColor3 = C.PARCH,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, bubble)
	BaseUI.brass(bubble, 2)
	local function label(y: number, height: number, size: number, color: Color3, value: string): TextLabel
		return new("TextLabel", {
			Position = UDim2.fromOffset(12, y),
			Size = UDim2.new(1, -24, 0, height),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = value,
		}, bubble)
	end
	label(7, 24, 21, C.GOLD_LIGHT, text(entry.titleKey))
	BaseUI.fit(label(32, 44, 18, C.TEXT, text(entry.textKey)), 13)
	local later = new("TextButton", {
		Name = "Later",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 8),
		Size = UDim2.fromOffset(130, 40), -- assez grand pour un doigt
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 17,
		TextColor3 = C.SEPIA,
		Text = text("guide.later"),
		Visible = false,
	}, bubble)

	local connections: { RBXScriptConnection } = {}
	local open = true
	local function close(answer: string)
		if not open then
			return
		end
		open = false
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
		finish(answer)
	end

	local function place()
		local origin, screen = gui.AbsolutePosition, gui.AbsoluteSize
		-- Le bouton ET son nom (la case entière). Pixels entiers : sinon un trait clair apparaît entre deux panneaux.
		local cell = if target.Parent ~= nil and target.Parent:IsA("GuiObject") then target.Parent else target
		local corner, size = cell.AbsolutePosition - origin, cell.AbsoluteSize
		local low = Vector2.new(math.floor(corner.X - PAD), math.floor(corner.Y - PAD))
		local high = Vector2.new(math.ceil(corner.X + size.X + PAD), math.ceil(corner.Y + size.Y + PAD))
		local function rect(veil: TextButton, x0: number, y0: number, x1: number, y1: number)
			veil.Position = UDim2.fromOffset(x0, y0)
			veil.Size = UDim2.fromOffset(math.max(0, x1 - x0), math.max(0, y1 - y0))
		end
		rect(veils[1], -EDGE, -EDGE, screen.X + EDGE, low.Y)
		rect(veils[2], -EDGE, high.Y, screen.X + EDGE, screen.Y + EDGE)
		rect(veils[3], -EDGE, low.Y, low.X, high.Y)
		rect(veils[4], high.X, low.Y, screen.X + EDGE, high.Y)
		local middle = (low + high) / 2
		ring.Position = UDim2.fromOffset(middle.X, middle.Y)
		ring.Size = UDim2.fromOffset(high.X - low.X, high.Y - low.Y)
		-- La phrase va du côté du centre de l'écran, à la hauteur du bouton.
		local onRight = middle.X > screen.X / 2
		local x = if onRight then low.X - 16 - BUBBLE.X else high.X + 16
		local y = math.clamp(middle.Y - BUBBLE.Y / 2, 12, math.max(12, screen.Y - BUBBLE.Y - 60))
		bubble.Position = UDim2.fromOffset(math.clamp(x, 8, math.max(8, screen.X - BUBBLE.X - 8)), y)
	end
	place()
	later.Activated:Connect(function()
		close("later")
	end)
	if target:IsA("GuiButton") then
		table.insert(
			connections,
			target.Activated:Connect(function()
				close("touched")
			end)
		)
	end
	-- Même action au clavier ou à la manette : la fenêtre s'ouvre (ou le joueur est rentré).
	table.insert(
		connections,
		BaseUI.panelsChanged:Connect(function()
			if BaseUI.anyPanelOpen() then
				close("touched")
			end
		end)
	)
	task.spawn(function()
		local started = os.clock()
		while open do
			task.wait(0.1)
			if not open then
				break
			end
			local elapsed = os.clock() - started
			if entry.id == "g_home" and Guide.insideMuseum() then
				close("touched")
			elseif elapsed > GuideConfig.TimeoutSeconds or not onScreen(target) or not calm() then
				close("timeout") -- la Nuit des Voleurs commence, le bouton a disparu : on rend l'écran
			else
				place()
				later.Visible = elapsed > GuideConfig.LaterAfter
			end
		end
	end)
end

local function refreshShown(ctx: GuideRules.Context)
	local news = false
	local function check(id: string)
		if not lit[id] and GuideRules.isShown(id, ctx) then
			lit[id] = true
			news = true
		end
	end
	for _, entry in GuideConfig.List do
		check(entry.id)
	end
	for id in GuideConfig.Later do
		check(id)
	end
	if news then
		changedEvent:Fire()
	end
end

function Guide.start()
	local candidate: string? = nil
	local since = 0
	local lastEnd = -math.huge
	local pending = false
	task.spawn(function()
		while true do
			task.wait(0.4)
			if ScreenFlow.isBusy() then
				cardAt = os.clock()
			end
			local ctx = context()
			if not GuideRules.toolsWanted(ctx) then
				toolsSince = nil
			elseif toolsSince == nil then
				toolsSince = os.clock()
			end
			refreshShown(ctx)
			local entry = GuideRules.nextEntry(ctx)
			local now = os.clock()
			local id = if entry ~= nil then entry.id else nil
			if id ~= candidate then
				candidate, since = id, now
			end
			local target = if id ~= nil then buttons[id] else nil
			if
				entry == nil
				or target == nil
				or pending
				or now - since < GuideConfig.SettleSeconds
				or now - lastEnd < GuideConfig.PauseSeconds
				or ScreenFlow.isBusy()
				or ScreenFlow.isBlocked()
				or not calm()
				or not onScreen(target)
			then
				continue
			end
			pending = true
			ScreenFlow.show("guide", function(done)
				spotlight(entry, target, function(answer)
					lastEnd = os.clock()
					pending = false
					touched[entry.id] = true
					Remotes.get(Remotes.Names.TutorialHintSeen):FireServer(entry.id, answer)
					done()
				end)
			end, { priority = ScreenFlow.Priority.tutorial, cover = true })
		end
	end)
end

return Guide
