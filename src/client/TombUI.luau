--!strict

-- Bandeau du Tombeau (refonte, section 6). Affichage pur : le serveur envoie dans PitState les heures de fin (temps serveur partagé)
-- du Tombeau puis de l'Effondrement ; ce module ne fait que compter. Sans lui, le joueur ne savait ni combien de temps il restait
-- pour partir, ni pourquoi il ne pouvait plus creuser (vu le 2026-12-20). Placé sous le bandeau de la Nuit des Voleurs (HeistUI).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local TombUI = {}

local player = Players.LocalPlayer

local TOMB_COLOR = Color3.fromRGB(214, 150, 40) -- or chaud : Légendaire ou mieux à gagner
local COLLAPSE_COLOR = Color3.fromRGB(92, 70, 56) -- terre : le Gouffre se rebouche

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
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

	local banner = new("TextLabel", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		-- Sous le bandeau de la Nuit (y 64, 60 px de haut) : les deux peuvent tomber en même temps.
		Position = UDim2.new(0.5, 0, 0, 132),
		Size = UDim2.fromOffset(500, 56),
		BackgroundColor3 = TOMB_COLOR,
		BackgroundTransparency = 0.05,
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Visible = false,
	}, gui)
	ScreenFlow.stack(banner, 4) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (Tombeau)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, banner)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
	}, banner)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
	new("UIStroke", { Color = Color3.fromRGB(70, 40, 10), Thickness = 2 }, banner) -- contour du texte
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)),
	}, banner)
	new("UITextSizeConstraint", { MaxTextSize = 24 }, banner)
	-- Même mise à l'échelle que le bandeau de la Nuit (simulateur iPhone, 750 px de large).
	local scale = new("UIScale", {}, banner)
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Ferveur du Noyau (Pit.Fervor, 2026-12-21) : petite pastille de nuit sous le bandeau du Tombeau, tant que le bonus du serveur dure.
	-- Le serveur publie le palier et la fin (attributs de Workspace) ; le compte à rebours part de l'heure serveur partagée.
	-- Cadre (fond + dégradé) et texte séparés : un UIGradient sur un TextLabel teinterait aussi le texte (illisible au simulateur iPhone).
	local fervor = new("Frame", {
		Name = "Fervor",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 196),
		Size = UDim2.fromOffset(440, 34),
		BackgroundColor3 = C.PARCH,
		Visible = false,
	}, gui)
	ScreenFlow.stack(fervor, 4.2) -- sous le bandeau du Tombeau (4), au-dessus de l'équipe (4.5)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, fervor)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, fervor)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.PARCH_LIGHT, C.PARCH) }, fervor)
	local fervorLabel = new("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(12, 5),
		Size = UDim2.new(1, -24, 1, -10),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.TEXT,
		TextScaled = true,
	}, fervor)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, fervorLabel)
	local fervorScale = new("UIScale", {}, fervor)
	local fervorFit = 1
	local function fitFervor()
		fervorFit = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
		fervorScale.Scale = fervorFit
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitFervor)
	fitFervor()
	local shownFervorStep = 0
	local function updateFervor()
		local untilTime = Workspace:GetAttribute("PitFervorUntil")
		local step = Workspace:GetAttribute("PitFervorStep")
		local now = Workspace:GetServerTimeNow()
		local active = PitRules.fervorActive(untilTime, now) and type(step) == "number" and step > 0
		fervor.Visible = active and BaseUI.tutorialDone()
		if not active then
			return
		end
		local stepNumber = step :: number
		fervorLabel.Text = text(
			"pit.fervorBanner",
			stepNumber,
			math.floor(Pit.Fervor.coinBonus * 100 + 0.5),
			clock((untilTime :: number) - now)
		)
		if stepNumber ~= shownFervorStep then
			-- Pop une fois au nouveau palier (jamais en boucle).
			shownFervorStep = stepNumber
			fervorScale.Scale = fervorFit * 1.15
			TweenService:Create(
				fervorScale,
				TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = fervorFit }
			):Play()
		end
	end

	-- Équipe qui se forme à la porte du Tombeau (docs/PLAN_TOMBEAUX.md) : « Tombeau des Pharaons - 2/4 - départ dans 12 s » + Quitter.
	-- Le serveur forme l'équipe (file anonyme de la Fouille) ; ce panneau ne lit que les attributs qu'il publie.
	local team = new("Frame", {
		Name = "Team",
		Size = UDim2.fromOffset(500, 50),
		BackgroundColor3 = C.PARCH,
		Visible = false,
	}, gui)
	ScreenFlow.stack(team, 4.5) -- juste sous le bandeau du Tombeau (ordre 4)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, team)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, team)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.PARCH_LIGHT, C.PARCH) }, team)
	local teamScale = new("UIScale", {}, team)
	local teamLabel = new("TextLabel", {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -150, 1, -12),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.TEXT,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, team)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, teamLabel)
	local leave = new("TextButton", {
		Name = "Leave",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(124, 40),
		Text = "",
	}, team)
	BaseUI.skinButton(leave, "bordeaux")
	leave.Text = text("tomb.leave")
	leave.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
	end)

	-- Panneau au-dessus de la porte scellée (2026-12-21 : « le Tombeau ne s'ouvre pas » sans savoir pourquoi). Il dit combien de blocs
	-- du Noyau sont cassés sur combien, et le délai minimum restant. Calcul pur : PitRules.tombDoorStatus ; le client ne décide de rien.
	-- Le compte vient du SERVEUR (PitState et PitBroken).
	local coreBroken = 0
	local doorBoard: BillboardGui? = nil
	local doorLabel: TextLabel? = nil
	local function ensureBoard(): TextLabel?
		local door = Workspace:FindFirstChild("TombDoor")
		local seal = door and door:FindFirstChild("Seal")
		if seal == nil or not seal:IsA("BasePart") then
			return nil
		end
		if doorBoard ~= nil and doorBoard.Parent == seal then
			return doorLabel
		end
		local board = Instance.new("BillboardGui")
		board.Name = "TombStatus"
		board.Size = UDim2.fromScale(9, 2.6) -- en studs : lisible devant la porte sans sortir de l'écran de près
		board.StudsOffset = Vector3.new(0, 5, 0)
		-- Lu au fond du puits, devant la porte : c'est là que le joueur se demande pourquoi elle reste fermée (depuis la surface,
		-- l'annonce pit.tombSealed le dit déjà). Pas d'AlwaysOnTop : à travers 36 rangées de roche, il trahirait l'endroit de la porte.
		board.MaxDistance = 60
		board.AlwaysOnTop = false
		board.LightInfluence = 0
		local label = new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.PARCH,
			BackgroundTransparency = 0.1,
			Font = Enum.Font.GothamBold,
			TextColor3 = C.TEXT,
			TextScaled = true,
			TextWrapped = true,
			Text = "",
		}, board)
		new("UICorner", { CornerRadius = UDim.new(0.18, 0) }, label)
		new("UIStroke", {
			Color = C.BRASS,
			Thickness = 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, label)
		new("UIPadding", {
			PaddingLeft = UDim.new(0.05, 0),
			PaddingRight = UDim.new(0.05, 0),
			PaddingTop = UDim.new(0.08, 0),
			PaddingBottom = UDim.new(0.08, 0),
		}, label)
		board.Parent = seal
		doorBoard, doorLabel = board, label
		return label
	end
	Remotes.get(Remotes.Names.PitBroken).OnClientEvent:Connect(function(_keys: any, _by: any, reached: any)
		if type(reached) == "number" then
			coreBroken = reached
		end
	end)

	local state: any = nil
	local function tombName(): string
		local site = if state ~= nil then PitRules.getSite(state.site) else nil
		local dig = if site ~= nil then DigRules.tombDigFor(site.wing) else nil
		return if dig ~= nil then text(dig.tombNameKey) else ""
	end
	-- Invite de la porte (créée par le serveur, au fond du Gouffre) : textes dans la langue du joueur.
	local function labelPrompt()
		local door = Workspace:FindFirstChild("TombDoor")
		local prompt = door and door:FindFirstChild("TombPrompt", true)
		if prompt ~= nil and prompt:IsA("ProximityPrompt") then
			prompt.ActionText = text("tomb.enter")
			prompt.ObjectText = tombName()
		end
	end
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "TombDoor" then
			task.defer(labelPrompt)
		end
	end)
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			state = payload
			coreBroken = if type(payload.reached) == "number" then payload.reached else 0
			labelPrompt()
		end
	end)

	local shown: string? = nil
	task.spawn(function()
		while gui.Parent ~= nil do
			local phase, left = PitRules.tombPhase(state, Workspace:GetServerTimeNow())
			if phase == "open" then
				banner.BackgroundColor3 = TOMB_COLOR
				banner.Text = text("pit.tombBanner", clock(left))
			elseif phase == "collapse" then
				banner.BackgroundColor3 = COLLAPSE_COLOR
				banner.Text = text("pit.collapseBanner", clock(left))
			end
			banner.Visible = phase ~= nil and BaseUI.tutorialDone()
			updateFervor()
			local label = ensureBoard()
			if label ~= nil and doorBoard ~= nil then
				local sealed = phase == nil and state ~= nil and type(state.minOpenAt) == "number"
				doorBoard.Enabled = sealed
				if sealed then
					local status = PitRules.tombDoorStatus(
						coreBroken,
						#Players:GetPlayers(),
						state.minOpenAt,
						Workspace:GetServerTimeNow()
					)
					label.Text = if status.waitSeconds > 0
						then text(
							"tomb.door.sealedWait",
							math.min(status.reached, status.needed),
							status.needed,
							clock(status.waitSeconds)
						)
						else text("tomb.door.sealed", math.min(status.reached, status.needed), status.needed)
				end
			end
			local queuedAt = player:GetAttribute("ExpeditionQueuedAt")
			local queued = player:GetAttribute("ExpeditionState") == "queued" and type(queuedAt) == "number"
			if queued then
				local count = player:GetAttribute("ExpeditionQueueCount")
				teamLabel.Text = text(
					"tomb.queue",
					tombName(),
					math.clamp(if type(count) == "number" then count else 1, 1, 4),
					ExpeditionRules.queueLeft(queuedAt :: number, Workspace:GetServerTimeNow())
				)
				teamScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
			end
			team.Visible = queued
			if phase ~= shown then
				shown = phase
				if phase ~= nil then
					-- Apparition « pop » : une seule fois par changement de phase, jamais en boucle (guide de style).
					scale.Scale *= 0.8
					local goal = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
					TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = goal }):Play()
				end
			end
			task.wait(0.5)
		end
	end)
end

return TombUI
