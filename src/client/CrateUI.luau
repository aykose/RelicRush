--!strict

-- Interface des caisses (thème de BASE), mobile d'abord : un sélecteur de caisse (Égypte, Universelle…), puis pour la caisse choisie : stock, Fragments, TOUTES les chances (somme
-- 100 %) affichées avant l'ouverture, compteur de pitié, boutons d'achat (en Fragments) et d'ouverture. Le résultat d'une ouverture est montré par CrateRouletteUI. Les chiffres
-- viennent d'attributs écrits par le serveur (Fragments, Crate_<id>, Pity_<id>, ReserveCount) et de la config partagée (chances, prix). Le client n'envoie que CrateBuy / CrateOpen
-- (identifiant de caisse + nombre) ; le serveur contrôle le prix, le stock, le tirage et la pose des reliques.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(40, 29, 23)
local COLOR_TEXT = Color3.fromRGB(243, 234, 214)
local COLOR_MUTED = Color3.fromRGB(190, 176, 150)
local COLOR_GOLD = Color3.fromRGB(236, 206, 132)
local COLOR_BUY = Color3.fromRGB(36, 104, 78)
local COLOR_OPEN = Color3.fromRGB(150, 108, 44)
local COLOR_LOCKED = Color3.fromRGB(86, 72, 62)

local CrateUI = {}

local player = Players.LocalPlayer
local open: (string?) -> () = function(_crateId: string?) end -- remplacé par start()

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function rarityByOrder(order: number): Relics.Rarity?
	for _, rarity in Relics.Rarities do
		if rarity.order == order then
			return rarity
		end
	end
	return nil
end

-- Ouvre le panneau (appelé par le portail et par l'écran de fin) ; crateId choisit la caisse affichée (par défaut : la précédente, ou la première).
function CrateUI.open(crateId: string?)
	open(crateId)
end

function CrateUI.start()
	local selected = Crates.List[1]
	local gui = new("ScreenGui", {
		Name = "CrateGui",
		ResetOnSpawn = false,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Bouton discret quand il y a des caisses ou des reliques en attente, pour ne jamais les rater.
	local badge = new("TextButton", {
		Position = UDim2.fromOffset(16, 160),
		Size = UDim2.fromOffset(150, 44),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = COLOR_GOLD,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, badge)

	-- Panneau principal.
	local dim = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel = new("ScrollingFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.92),
		BackgroundColor3 = COLOR_PANEL,
		Active = true,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		BorderSizePixel = 0,
	}, dim)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	new("UISizeConstraint", { MaxSize = Vector2.new(440, 620) }, panel)
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, panel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, panel)

	local order = 0
	local function line(size: number, font: Enum.Font, color: Color3, height: number): TextLabel
		order += 1
		return new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundTransparency = 1,
			Font = font,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
	end
	local titleLabel = line(24, Enum.Font.GothamBlack, COLOR_GOLD, 40)
	BaseUI.placard(titleLabel)

	-- Sélecteur de caisse : un bouton par caisse de la config (visible seulement s'il y en a plusieurs).
	order += 1
	local tabsRow = new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		Visible = #Crates.List > 1,
	}, panel)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabsRow)
	local tabButtons: { [string]: TextButton } = {}
	for index, crate in Crates.List do
		local tab = new("TextButton", {
			LayoutOrder = index,
			Size = UDim2.new(1 / #Crates.List, -6, 1, 0),
			BackgroundColor3 = COLOR_LOCKED,
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			TextColor3 = COLOR_TEXT,
			TextWrapped = true,
			Text = text(crate.nameKey),
		}, tabsRow)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, tab)
		BaseUI.brass(tab, 1.5)
		tabButtons[crate.id] = tab
	end
	local descLabel = line(16, Enum.Font.GothamMedium, COLOR_MUTED, 22)
	local fragmentsLabel = line(20, Enum.Font.GothamBold, COLOR_TEXT, 26)
	local stockLabel = line(20, Enum.Font.GothamBold, COLOR_TEXT, 26)
	local waitingLabel = line(17, Enum.Font.GothamMedium, Color3.fromRGB(235, 160, 90), 24)
	local oddsTitle = line(18, Enum.Font.GothamBold, COLOR_MUTED, 24)

	-- Une ligne par rareté (dans l'ordre de la config, avec sa couleur) : TOUTES les issues de la caisse choisie et leur chance réelle ; les raretés sans chance sont masquées.
	local oddsRows: { [string]: TextLabel } = {}
	for _, rarity in Relics.Rarities do
		oddsRows[rarity.id] = line(18, Enum.Font.GothamMedium, rarity.color, 22)
	end
	local pityLabel = line(17, Enum.Font.GothamMedium, COLOR_MUTED, 48)
	pityLabel.TextYAlignment = Enum.TextYAlignment.Top

	local function button(color: Color3, height: number): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextColor3 = COLOR_TEXT,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
		BaseUI.brass(b)
		return b
	end
	local buyOne = button(COLOR_BUY, 50)
	local buyTen = button(COLOR_BUY, 50)
	local openOne = button(COLOR_OPEN, 50)
	local openTen = button(COLOR_OPEN, 50)
	local closeButton = button(COLOR_LOCKED, 44)
	closeButton.Text = text("ui.close")

	local function refresh()
		local crate = selected
		titleLabel.Text = text(crate.nameKey)
		descLabel.Text = text(crate.nameKey .. ".desc")
		for id, tab in tabButtons do
			tab.BackgroundColor3 = if id == crate.id then COLOR_OPEN else COLOR_LOCKED
		end
		local fragments, stock = number("Fragments"), number("Crate_" .. crate.id)
		fragmentsLabel.Text = text("ui.crates.fragments", fragments)
		stockLabel.Text = text("ui.crates.stock", stock)
		local waiting = number("ReserveCount")
		waitingLabel.Text = if waiting > 0 then text("ui.crates.waiting", waiting) else ""
		waitingLabel.Visible = waiting > 0
		oddsTitle.Text = text("ui.crates.odds")
		for _, rarity in Relics.Rarities do
			local weight = crate.weights[rarity.id]
			local row = oddsRows[rarity.id]
			row.TextColor3 = BaseUI.readable(rarity.color)
			row.Visible = weight ~= nil and weight > 0
			if weight ~= nil then
				row.Text = `{text(rarity.nameKey)}   {string.format("%g", weight)} %`
			end
		end

		-- Pitié : « Rare ou mieux garantie dans N caisse(s) », calculé depuis les compteurs publiés par le serveur.
		local counters = {}
		local raw = player:GetAttribute("Pity_" .. crate.id)
		if type(raw) == "string" then
			for value in string.gmatch(raw, "[^,]+") do
				table.insert(counters, tonumber(value) or 0)
			end
		end
		local parts = {}
		for index, rule in crate.pity do
			local rarity = rarityByOrder(rule.minRarityOrder)
			if rarity ~= nil then
				local left = math.max(1, rule.everyN - (counters[index] or 0))
				table.insert(parts, text("ui.crates.pity", text(rarity.nameKey), left))
			end
		end
		pityLabel.Text = table.concat(parts, "\n")

		buyOne.Text = text("ui.crates.buy", 1, crate.priceFragments)
		buyTen.Text =
			text("ui.crates.buy", Crates.Rewards.maxBatchOpen, crate.priceFragments * Crates.Rewards.maxBatchOpen)
		openOne.Text = text("ui.crates.open", 1)
		local tenCount = math.min(Crates.Rewards.maxBatchOpen, stock)
		openTen.Text = text("ui.crates.open", math.max(2, tenCount))
		buyOne.BackgroundColor3 = if fragments >= crate.priceFragments then COLOR_BUY else COLOR_LOCKED
		buyTen.BackgroundColor3 = if fragments >= crate.priceFragments * Crates.Rewards.maxBatchOpen
			then COLOR_BUY
			else COLOR_LOCKED
		openOne.BackgroundColor3 = if stock >= 1 then COLOR_OPEN else COLOR_LOCKED
		openTen.BackgroundColor3 = if stock >= 2 then COLOR_OPEN else COLOR_LOCKED
		openTen.Visible = stock >= 2

		-- Bouton du HUD : visible seulement s'il y a quelque chose à ouvrir ou à signaler (stock de TOUTES les caisses).
		local totalStock = 0
		for _, other in Crates.List do
			totalStock += number("Crate_" .. other.id)
		end
		badge.Visible = (totalStock > 0 or waiting > 0) and not dim.Visible
		badge.Text = text("ui.crates.badge", totalStock)
	end

	local function send(remoteName: string, count: number)
		Remotes.get(remoteName):FireServer(selected.id, count)
	end
	buyOne.Activated:Connect(function()
		send(Remotes.Names.CrateBuy, 1)
	end)
	buyTen.Activated:Connect(function()
		send(Remotes.Names.CrateBuy, Crates.Rewards.maxBatchOpen)
	end)
	openOne.Activated:Connect(function()
		send(Remotes.Names.CrateOpen, 1)
	end)
	openTen.Activated:Connect(function()
		send(
			Remotes.Names.CrateOpen,
			math.min(Crates.Rewards.maxBatchOpen, math.max(2, number("Crate_" .. selected.id)))
		)
	end)
	for _, crate in Crates.List do
		tabButtons[crate.id].Activated:Connect(function()
			selected = crate
			refresh()
		end)
	end

	open = function(crateId: string?)
		if crateId ~= nil then
			local wanted = CrateRules.getCrate(crateId)
			if wanted ~= nil then
				selected = wanted
			end
		end
		refresh()
		dim.Visible = true
		badge.Visible = false
	end
	closeButton.Activated:Connect(function()
		dim.Visible = false
		refresh()
	end)
	badge.Activated:Connect(function()
		open(nil)
	end)

	local watched = { "Fragments", "ReserveCount" }
	for _, crate in Crates.List do
		table.insert(watched, "Crate_" .. crate.id)
		table.insert(watched, "Pity_" .. crate.id)
	end
	for _, name in watched do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- Garde-fou de configuration : les chances affichées doivent faire 100 % (sinon on n'affiche rien de faux en silence).
	for _, crate in Crates.List do
		if not CrateRules.weightsValid(crate) then
			warn(`[CrateUI] les chances de la caisse {crate.id} ne font pas 100 %`)
		end
	end
end

return CrateUI
