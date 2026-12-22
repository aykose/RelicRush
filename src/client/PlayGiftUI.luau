--!strict

-- Cadeaux de jeu (2026-12-21, Config/PlayGifts) : un bouton dans la pile en bas à gauche (« Cadeau prêt ! » avec une pastille, visible
-- seulement quand un cadeau attend) et une fenêtre de 6 tuiles (5, 10, 20, 30, 45, 60 min de jeu aujourd'hui). Tout est AFFICHAGE : le serveur publie PlayGiftClaimed,
-- PlayGiftSeconds et PlayGiftReadyAt (heure serveur partagée du prochain cadeau, -1 si tout est pris) ; le client n'envoie que PlayGiftClaim.
-- Le bouton se range dans la pile : juste au-dessus d'« Inviter », ou au-dessus du « Cadeau du jour » quand celui-ci est affiché.
-- Pas de fenêtre qui s'ouvre toute seule : un message (PlayGiftService) annonce chaque cadeau prêt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PlayGifts = require(ReplicatedStorage.Shared.Config.PlayGifts)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local C = BaseUI.Colors
local new = BaseUI.new
local T = ClassicUI.Theme

local PlayGiftUI = {}

local player = Players.LocalPlayer

local TILE_W = 96
local TILE_H = 150
local GAP = 8
local WIDTH = 660
local GRID_TOP = 16
local HEIGHT = 34 + GRID_TOP + TILE_H + 12 + 24 + 10 -- bandeau + marge + tuiles + marge + ligne du bas + marge
local GRID_LEFT = (WIDTH - (#PlayGifts.Steps * TILE_W + (#PlayGifts.Steps - 1) * GAP)) / 2

-- Icône et quantité de chaque élément (mêmes icônes que la récompense de connexion).
local KIND_ICON: { [string]: string } = { coins = "coin", luck = "flask", fragments = "gem", crate = "chest" }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

local function amountText(part: DailyReward.Part): string
	if part.kind == "coins" or part.kind == "luck" then
		return text("daily.short.minutes", part.minutes or 0)
	elseif part.kind == "fragments" then
		return "+" .. tostring(part.count or 0)
	end
	return "x" .. tostring(part.count or 1)
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Secondes avant le prochain cadeau (0 = prêt), nil si tout est pris aujourd'hui ou si le serveur n'a encore rien publié.
local function secondsLeft(): number?
	local readyAt = player:GetAttribute("PlayGiftReadyAt")
	if type(readyAt) ~= "number" or readyAt < 0 then
		return nil
	end
	return math.max(0, readyAt - Workspace:GetServerTimeNow())
end

function PlayGiftUI.start()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", {
		Name = "PlayGiftGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	BaseUI.hideInExpedition(gui)

	-- Bouton de la pile en bas à gauche (même gabarit que « Inviter » et « Cadeau du jour » : 150 x 44, UIScale sur le cadre porteur).
	local holder = new("Frame", {
		Name = "PlayGiftHolder",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local holderScale = new("UIScale", {}, holder)
	local function dailyShown(): boolean
		local dailyGui = playerGui:FindFirstChild("DailyGui")
		local dailyHolder = dailyGui and dailyGui:FindFirstChild("DailyHolder")
		return dailyHolder ~= nil and dailyHolder:IsA("GuiObject") and dailyHolder.Visible
	end
	local function place()
		local scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		holderScale.Scale = scale
		-- Accueil en bas (BaseUI.leftStackBottom), puis Inviter, puis (si affiché) Cadeau du jour : chaque place = 44 + 8 d'écart, à l'échelle.
		local slot = if dailyShown() then 3 else 2
		holder.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom() - 52 * slot * scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	BaseUI.onPreferredInputChanged(place)
	local button = new("TextButton", {
		Name = "PlayGiftButton",
		Size = UDim2.fromScale(1, 1),
		TextSize = 16,
		TextWrapped = true,
		Text = text("playgift.ready"),
	}, holder)
	BaseUI.skinButton(button, "vert")
	BaseUI.buttonIcon(button, "gift", 26, -75 + 22)
	BaseUI.insetText(button, 36)
	local dot = new("Frame", {
		Name = "Pastille",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C.BORDEAUX_LIGHT,
		ZIndex = 20,
		Visible = false,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
	BaseUI.brass(dot, 1)

	-- Fenêtre.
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
		title = text("playgift.caption"),
		icon = "gift",
	})
	local tiles: { Frame } = {}
	for index = 1, #PlayGifts.Steps do
		local tile = new("Frame", {
			Position = UDim2.fromOffset(GRID_LEFT + (index - 1) * (TILE_W + GAP), GRID_TOP),
			Size = UDim2.fromOffset(TILE_W, TILE_H),
			BackgroundColor3 = C.WHITE,
			ClipsDescendants = true,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, tile)
		tiles[index] = tile
	end
	local footer = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -32, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = C.INK_SOFT,
	}, content)
	BaseUI.fit(footer, 10)

	local function claim()
		local left = secondsLeft()
		if left ~= nil and left <= 0 then
			Remotes.get(Remotes.Names.PlayGiftClaim):FireServer()
		end
	end

	-- Bouton d'état de la tuile du prochain cadeau : son compte à rebours change chaque seconde (le reste ne change qu'avec les attributs).
	local nextStatus: TextButton? = nil

	local function renderTiles()
		nextStatus = nil
		local claimed = number("PlayGiftClaimed", 0)
		local left = secondsLeft()
		for index, tile in tiles do
			for _, child in tile:GetChildren() do
				if not child:IsA("UICorner") then
					child:Destroy()
				end
			end
			local step = PlayGifts.Steps[index]
			local done = index <= claimed
			local isNext = index == claimed + 1
			local ready = isNext and left ~= nil and left <= 0
			local base, top = T.card, T.cardLight
			if done then
				base = base:Lerp(C.DISABLED, 0.55)
				top = top:Lerp(C.DISABLED, 0.55)
			end
			new("UIGradient", { Color = ColorSequence.new(top, base), Rotation = 90 }, tile)
			ClassicUI.pattern(tile, "stripe", C.WHITE, 0.92, 36)
			BaseUI.brass(tile, if ready then 2.5 else 1.5)
			-- Plaque du temps (en haut).
			local plaque = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 5),
				Size = UDim2.new(0.8, 0, 0, 20),
				BackgroundColor3 = T.body,
				ZIndex = 5,
			}, tile)
			new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, plaque)
			new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plaque)
			new("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = ClassicUI.FontHeavy,
				TextSize = 13,
				TextColor3 = C.WHITE,
				Text = string.upper(text("playgift.minutes", step.minutes)),
				ZIndex = 6,
			}, plaque)
			-- Élément (un seul par palier aujourd'hui ; s'il y en a plusieurs, côte à côte).
			local count = #step.parts
			for partIndex, part in step.parts do
				local centerX = (partIndex - 0.5) / count
				BaseUI.icon(tile, KIND_ICON[part.kind] or "gift", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(centerX, 0, 0, 32),
					Size = UDim2.fromOffset(if count == 1 then 48 else 36, if count == 1 then 48 else 36),
					ImageTransparency = if done then 0.35 else 0,
				})
				BaseUI.fit(
					new("TextLabel", {
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(centerX, 0, 0, 84),
						Size = UDim2.new(1 / count, -6, 0, 18),
						BackgroundTransparency = 1,
						Font = Enum.Font.GothamBold,
						TextSize = 15,
						TextColor3 = C.INK,
						Text = amountText(part),
					}, tile),
					9
				)
			end
			local status = new("TextButton", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -6),
				Size = UDim2.new(1, -12, 0, 30),
				TextSize = 15,
				Text = "",
			}, tile)
			if ready then
				status.Text = text("playgift.claim")
				BaseUI.skinButton(status, "vert")
				status.Activated:Connect(claim)
			elseif done then
				status.Text = text("playgift.done")
				BaseUI.skinButton(status, "laiton")
				status.Active = false
			elseif isNext and left ~= nil then
				status.Text = clock(left)
				BaseUI.skinButton(status, "bois")
				status.Active = false
				nextStatus = status
			else
				BaseUI.skinButton(status, "bois")
				BaseUI.buttonIcon(status, "lock", 22)
				status.Active = false
			end
		end
		footer.Text = if left == nil
			then text("playgift.tomorrow")
			else text("playgift.played", math.floor(number("PlayGiftSeconds", 0) / 60))
	end

	local function refreshButton()
		local left = secondsLeft()
		local tutorialDone = number("TutorialStep", 1) > #Tutorial.Steps
		-- Affiché seulement quand un cadeau est PRÊT (2026-12-22, « trop de boutons ») : plus de compte à rebours dans le HUD.
		local ready = left ~= nil and left <= 0
		holder.Visible = ready and tutorialDone and not dim.Visible and not BaseUI.anyPanelOpen()
		dot.Visible = ready
		place()
	end

	local wasReady = false
	local function tickSecond()
		local left = secondsLeft()
		local ready = left ~= nil and left <= 0
		if dim.Visible then
			-- Reconstruit SEULEMENT quand le cadeau devient prêt (sinon le bouton « Prendre » serait remplacé pendant le clic) ;
			-- le reste du temps, seul le compte à rebours de la tuile suivante change.
			if ready ~= wasReady then
				renderTiles()
			elseif left ~= nil and nextStatus ~= nil then
				nextStatus.Text = clock(left)
			end
		end
		wasReady = ready
		refreshButton()
	end

	local function open()
		dim.Visible = true
		renderTiles()
		refreshButton()
	end
	button.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	-- Bouton FANTÔME pour BaseUI (comme DailyUI) : BaseUI force la visibilité des boutons enregistrés, alors que celui-ci suit son propre état.
	local hudProxy =
		new("TextButton", { Name = "PlayGiftHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("playgift", dim, hudProxy, open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshButton)
	BaseUI.panelsChanged:Connect(refreshButton) -- caché sous toute fenêtre ouverte (comme le Cadeau du jour)

	for _, name in { "PlayGiftClaimed", "PlayGiftReadyAt", "PlayGiftSeconds" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible and name ~= "PlayGiftSeconds" then
				renderTiles()
			end
			refreshButton()
		end)
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshButton)
	-- La pile bouge quand le « Cadeau du jour » apparaît ou disparaît.
	task.spawn(function()
		local dailyGui = playerGui:WaitForChild("DailyGui", 30)
		local dailyHolder = dailyGui and dailyGui:WaitForChild("DailyHolder", 30)
		if dailyHolder ~= nil and dailyHolder:IsA("GuiObject") then
			dailyHolder:GetPropertyChangedSignal("Visible"):Connect(place)
			place()
		end
	end)
	task.spawn(function()
		while gui.Parent ~= nil do
			tickSecond()
			task.wait(1)
		end
	end)
	place()
	refreshButton()
end

return PlayGiftUI
