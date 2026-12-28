--!strict

-- Interface du Tombeau (nouvel habillage le 2026-12-27). Affichage pur : le serveur envoie dans PitState les heures de fin (temps serveur partagé) du
-- Tombeau puis de l'Effondrement ; ce module ne fait que compter.
-- 1. BANDEAU (pile du haut) : l'image de la relique à gagner, un titre, le temps restant. Même bandeau, plus petit, pour la Ferveur du Noyau.
--    Le Tombeau déjà visité pendant cette ouverture (attribut TombDone) ne s'affiche plus : il n'y a plus rien à y faire.
-- 2. PORTE, au fond du Gouffre : scellée, une barre dit combien de blocs du Noyau sont cassés et quand elle s'ouvre ; ouverte, le temps restant. Son bouton
--    « Entrer » est dessiné par DigPromptUI.
-- L'écran de départ, une fois la porte passée, est dans DepartureUI.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local Digs = require(ReplicatedStorage.Shared.Config.Digs)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local BAR_COLORS = { Color3.fromRGB(255, 226, 130), Color3.fromRGB(221, 142, 36) }
local BOARD_SIZE = Vector2.new(360, 150) -- repère du panneau de la porte, mis à l'échelle de sa taille en studs
local BOARD_STUDS = 11 -- largeur : lisible devant la porte sans sortir de l'écran de près

local TombUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

type Strip = {
	frame: Frame,
	set: (icon: string, title: string, detail: string, time: string) -> (),
	pop: () -> (),
}

-- Un bandeau : velours et or, image qui déborde à gauche, titre doré et détail blanc, temps restant à droite.
local function makeStrip(gui: ScreenGui, name: string, order: number, size: Vector2): Strip
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
	}, gui)
	ScreenFlow.stack(frame, order)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.PARCH_LIGHT, C.PARCH) }, frame)
	new("UIStroke", {
		Color = C.GOLD,
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, frame)
	local icon = BaseUI.icon(frame, "lock", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, size.Y * 0.62, 0.5, 0),
		Size = UDim2.fromOffset(size.Y * 1.12, size.Y * 1.12),
	})
	local left, right = size.Y * 1.25, size.Y * 1.7
	local function line(y: number, height: number, color: Color3): TextLabel
		local label = DigKit.text(frame, {
			Position = UDim2.new(0, left, y, 0),
			Size = UDim2.new(1, -left - right, height, 0),
			TextScaled = true,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
		}, 2)
		return label
	end
	local title = line(0.1, 0.45, DigKit.GOLD)
	local detail = line(0.55, 0.34, Color3.new(1, 1, 1))
	local time = DigKit.text(frame, {
		Name = "Time",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -size.Y * 0.32, 0.5, 0),
		Size = UDim2.fromOffset(right - size.Y * 0.36, size.Y * 0.62),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	}, 2.5)
	local scale = new("UIScale", {}, frame)
	local function goal(): number
		return math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
	end
	local function fit()
		scale.Scale = goal()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return {
		frame = frame,
		set = function(iconName, titleText, detailText, timeText)
			icon.Image = Icons.get(iconName)
			title.Text = titleText
			detail.Text = detailText
			time.Text = timeText
		end,
		-- Une seule fois par changement, jamais en boucle (guide de style).
		pop = function()
			scale.Scale = goal() * 0.8
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = goal() }):Play()
		end,
	}
end

type Board = {
	gui: BillboardGui,
	title: TextLabel,
	detail: TextLabel,
	icon: ImageLabel,
	bar: DigKit.Bar,
	barText: TextLabel,
	strokes: { UIStroke },
}

-- Panneau au-dessus de la porte : une image et un titre, une barre, une ligne dessous. Sans cadre. `Adornee` = le sceau.
local function makeBoard(seal: BasePart): Board
	local gui = new("BillboardGui", {
		Name = "TombStatus",
		Size = UDim2.fromScale(BOARD_STUDS, BOARD_STUDS * BOARD_SIZE.Y / BOARD_SIZE.X),
		StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0),
		-- Lu au fond du puits, devant la porte. Pas d'AlwaysOnTop : à travers la roche, il trahirait l'endroit de la porte.
		MaxDistance = 60,
		AlwaysOnTop = false,
		LightInfluence = 0,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, nil)
	-- Contenu dessiné dans un repère fixe, réduit ou agrandi avec la distance : contours et textes gardent leurs proportions.
	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(BOARD_SIZE.X, BOARD_SIZE.Y),
		BackgroundTransparency = 1,
	}, gui)
	local scale = new("UIScale", {}, root)
	local function fit()
		scale.Scale = math.max(0.05, gui.AbsoluteSize.X / BOARD_SIZE.X)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local icon = BaseUI.icon(root, "lock", { Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(58, 58) })
	local title, titleStroke = DigKit.text(root, {
		Position = UDim2.fromOffset(72, 6),
		Size = UDim2.fromOffset(284, 50),
		TextScaled = true,
		TextColor3 = DigKit.GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, 4)
	local bar = DigKit.bar(root, {
		Position = UDim2.fromOffset(12, 68),
		Size = UDim2.fromOffset(336, 36),
	}, BAR_COLORS)
	local barText, barStroke = DigKit.text(bar.frame, {
		Size = UDim2.fromScale(1, 1),
		TextSize = 28,
		ZIndex = 3,
		Text = "",
	})
	local detail, detailStroke = DigKit.text(root, {
		Position = UDim2.fromOffset(0, 112),
		Size = UDim2.fromOffset(BOARD_SIZE.X, 32),
		TextSize = 29,
		Text = "",
	})
	gui.Parent = seal
	fit()
	return {
		gui = gui,
		title = title,
		detail = detail,
		icon = icon,
		bar = bar,
		barText = barText,
		strokes = { titleStroke, barStroke, detailStroke, bar.stroke },
	}
end

function TombUI.start()
	if not Settings.Features.pit then
		return
	end
	local gui = new("ScreenGui", {
		Name = "TombGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui) -- dans la partie elle-même, le compte à rebours ne sert à rien
	local banner = makeStrip(gui, "Banner", 4, Vector2.new(400, 60))
	local fervor = makeStrip(gui, "Fervor", 4.2, Vector2.new(370, 46)) -- sous le bandeau du Tombeau

	-- Ferveur du Noyau (Pit.Fervor) : le serveur publie le palier et la fin (attributs de Workspace).
	local shownFervorStep = 0
	local function updateFervor()
		local untilTime = Workspace:GetAttribute("PitFervorUntil")
		local step = Workspace:GetAttribute("PitFervorStep")
		local now = Workspace:GetServerTimeNow()
		local active = PitRules.fervorActive(untilTime, now) and type(step) == "number" and step > 0
		fervor.frame.Visible = active and BaseUI.tutorialDone()
		if not active then
			return
		end
		local stepNumber = step :: number
		fervor.set(
			"pick",
			text("pit.fervorBanner", stepNumber),
			text("pit.fervorBonus", math.floor(Pit.Fervor.coinBonus * 100 + 0.5)),
			clock((untilTime :: number) - now)
		)
		if stepNumber ~= shownFervorStep then
			shownFervorStep = stepNumber
			fervor.pop()
		end
	end

	local state: any = nil
	local coreBroken = 0 -- compté par le SERVEUR (PitState et PitBroken)
	Remotes.get(Remotes.Names.PitBroken).OnClientEvent:Connect(function(_keys: any, _by: any, reached: any)
		if type(reached) == "number" then
			coreBroken = reached
		end
	end)
	local function tombDig(): Digs.Dig?
		local site = if state ~= nil then PitRules.getSite(state.site) else nil
		return if site ~= nil then DigRules.tombDigFor(site.wing) else nil
	end
	local function alreadyDone(): boolean
		return player:GetAttribute("TombDone") == true
	end

	-- La porte (créée par le serveur) : son invite prend les couleurs de la Fouille qui est derrière (DigPromptUI la dessine).
	local promptShown = false
	local function dressPrompt()
		local door = Workspace:FindFirstChild("TombDoor")
		local prompt = door and door:FindFirstChild("TombPrompt", true)
		local dig = tombDig()
		if prompt ~= nil and prompt:IsA("ProximityPrompt") then
			prompt.Style = Enum.ProximityPromptStyle.Custom
			prompt:SetAttribute("TombDig", if dig ~= nil then dig.id else "Classic")
		end
	end
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "TombDoor" then
			task.defer(dressPrompt)
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt:GetAttribute("TombDig") ~= nil then
			promptShown = true -- le bouton « Entrer » prend la place du panneau
			prompt.PromptHidden:Once(function()
				promptShown = false
			end)
		end
	end)
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			state = payload
			coreBroken = if type(payload.reached) == "number" then payload.reached else 0
			dressPrompt()
		end
	end)

	local board: Board? = nil
	local function updateBoard(phase: string?, left: number)
		local door = Workspace:FindFirstChild("TombDoor")
		local seal = door and door:FindFirstChild("Seal")
		if seal == nil or not seal:IsA("BasePart") or state == nil then
			return
		end
		if board == nil or board.gui.Parent ~= seal then
			board = makeBoard(seal)
		end
		local shown = board :: Board
		local dig = tombDig()
		local look = DigLooks.get(if dig ~= nil then dig.id else nil)
		for _, stroke in shown.strokes do
			stroke.Color = look.outline
		end
		local open = phase == "open"
		shown.gui.Enabled = phase ~= "collapse" and not (open and promptShown)
		shown.bar.frame.Visible = not open
		shown.icon.Image = Icons.get(if open then look.relic else "lock")
		shown.detail.Position = UDim2.fromOffset(0, if open then 66 else 112)
		if open then
			shown.title.Text = if dig ~= nil then text(dig.tombNameKey) else ""
			shown.detail.Text = if alreadyDone() then text("tomb.door.done") else text("tomb.door.open", clock(left))
			return
		end
		local status = PitRules.tombDoorStatus(
			coreBroken,
			#Players:GetPlayers(),
			if type(state.minOpenAt) == "number" then state.minOpenAt else 0,
			Workspace:GetServerTimeNow()
		)
		local reached = math.min(status.reached, status.needed)
		shown.title.Text = text("tomb.door.sealed")
		shown.bar.set(reached / math.max(1, status.needed))
		shown.barText.Text = text("tomb.door.core", reached, status.needed)
		shown.detail.Text = if NewYearRules.tombsSealed(EventClock.now())
			then text("tomb.door.midnight")
			elseif status.waitSeconds <= 0 then text("tomb.door.dig")
			elseif reached >= status.needed then text("tomb.door.opens", clock(status.waitSeconds))
			else text("tomb.door.earliest", clock(status.waitSeconds))
	end

	local shownPhase: string? = nil
	task.spawn(function()
		while gui.Parent ~= nil do
			local phase, left = PitRules.tombPhase(state, Workspace:GetServerTimeNow())
			if phase == "open" then
				local dig = tombDig()
				local look = DigLooks.get(if dig ~= nil then dig.id else nil)
				banner.set(look.relic, text("pit.tombBanner"), text("pit.tombBannerGo"), clock(left))
			elseif phase == "collapse" then
				banner.set("pick", text("pit.collapseBanner"), text("pit.collapseNew"), clock(left))
			end
			banner.frame.Visible = phase ~= nil and BaseUI.tutorialDone() and not (phase == "open" and alreadyDone())
			updateFervor()
			updateBoard(phase, left)
			if phase ~= shownPhase then
				shownPhase = phase
				if phase ~= nil then
					banner.pop()
				end
			end
			task.wait(0.5)
		end
	end)
end

return TombUI
