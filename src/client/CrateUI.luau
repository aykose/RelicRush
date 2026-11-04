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
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		Visible = false,
	}, gui)
	BaseUI.skinButton(badge, "bronze")

	-- Panneau principal : 600 x 340 de conception (paysage mobile), mis à l'échelle de l'écran. À gauche le coffre, les stocks et les boutons ; à droite le cartel, les chances en barres
	-- (TOUTES les issues, somme 100 %) et les barres de pitié.
	local dim = new("TextButton", {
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
		Size = UDim2.fromOffset(600, 340),
		BackgroundColor3 = COLOR_PANEL,
	}, dim)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	local inner = new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 13) }, inner)
	new("UIStroke", { Color = BaseUI.Colors.BRASS_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	local fitScale = new("UIScale", {}, panel)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.96 / 600, size.Y * 0.8 / 340), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Coffre dessiné en blocs (aucune image) : corps de bois, couvercle, deux sangles de laiton et une étiquette « N°1 ».
	local art = new("Frame", {
		Position = UDim2.fromOffset(40, 16),
		Size = UDim2.fromOffset(140, 90),
		BackgroundTransparency = 1,
	}, panel)
	local body = new("Frame", {
		Position = UDim2.fromOffset(10, 32),
		Size = UDim2.fromOffset(120, 58),
		BackgroundColor3 = Color3.fromRGB(112, 78, 44),
	}, art)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, body)
	BaseUI.brass(body, 2, Color3.fromRGB(46, 30, 18))
	local lid = new("Frame", {
		Position = UDim2.fromOffset(4, 12),
		Size = UDim2.fromOffset(132, 24),
		BackgroundColor3 = Color3.fromRGB(140, 100, 58),
		ZIndex = 2,
	}, art)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, lid)
	BaseUI.brass(lid, 2, Color3.fromRGB(46, 30, 18))
	for _, x in { 26, 82 } do
		new("Frame", {
			Position = UDim2.fromOffset(x, 12),
			Size = UDim2.fromOffset(12, 78),
			BackgroundColor3 = BaseUI.Colors.BRASS,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, art)
	end
	local tag = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(70, 58),
		Size = UDim2.fromOffset(32, 28),
		BackgroundColor3 = BaseUI.Colors.CREAM,
		ZIndex = 4,
	}, art)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, tag)
	label(tag, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = BaseUI.Colors.INK,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "N°1",
		ZIndex = 5,
	})

	local fragmentsLabel =
		label(panel, { Position = UDim2.fromOffset(20, 114), Size = UDim2.fromOffset(180, 22), TextSize = 17 })
	local stockLabel =
		label(panel, { Position = UDim2.fromOffset(20, 136), Size = UDim2.fromOffset(180, 22), TextSize = 17 })
	local waitingLabel = label(panel, {
		Position = UDim2.fromOffset(20, 150),
		Size = UDim2.fromOffset(180, 32),
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(235, 160, 90),
	})

	-- Boutons, empilés depuis le bas de la colonne gauche (ceux qui disparaissent libèrent la place).
	local buttons = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -16),
		Size = UDim2.fromOffset(180, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, panel)
	new("UIListLayout", {
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
	}, buttons)
	local order = 0
	local function button(kind: string): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 40),
			Font = Enum.Font.GothamBlack,
			TextSize = 15,
			TextWrapped = true,
		}, buttons)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, b)
		BaseUI.skinButton(b, kind)
		return b
	end
	local buyOne = button("bronze")
	local buyTen = button("bronze")
	local openOne = button("vert")
	local openTen = button("vert")

	-- Fermer : bouton carré en haut à droite du panneau.
	local closeButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(36, 36),
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		Text = "X",
		ZIndex = 10,
	}, panel)
	BaseUI.skinButton(closeButton, "velours")

	-- Colonne de droite : cartel, description (ou sélecteur si plusieurs caisses), chances.
	local titleLabel = new("TextLabel", {
		Position = UDim2.fromOffset(224, 14),
		Size = UDim2.fromOffset(316, 42),
		Font = Enum.Font.Merriweather,
		TextSize = 24,
	}, panel)
	BaseUI.placard(titleLabel)
	local descLabel = label(panel, {
		Position = UDim2.fromOffset(224, 60),
		Size = UDim2.fromOffset(354, 20),
		TextSize = 15,
		TextColor3 = COLOR_MUTED,
	})
	local tabsRow = new("Frame", {
		Position = UDim2.fromOffset(224, 58),
		Size = UDim2.fromOffset(354, 24),
		BackgroundTransparency = 1,
		Visible = #Crates.List > 1,
	}, panel)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabsRow)
	local tabButtons: { [string]: TextButton } = {}
	for index, crate in Crates.List do
		local tab = new("TextButton", {
			LayoutOrder = index,
			Size = UDim2.new(1 / #Crates.List, -6, 1, 0),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			Text = text(crate.nameKey),
		}, tabsRow)
		BaseUI.skinButton(tab, "bronze")
		tabButtons[crate.id] = tab
	end
	descLabel.Visible = #Crates.List <= 1
	local oddsTitle = label(panel, {
		Position = UDim2.fromOffset(224, 86),
		Size = UDim2.fromOffset(354, 16),
		TextSize = 13,
		TextColor3 = COLOR_MUTED,
	})

	-- Une ligne par rareté (dans l'ordre de la config) : nom coloré, barre proportionnelle, pourcentage réel. Les raretés sans chance sont masquées.
	local oddsRows: { [string]: { frame: Frame, name: TextLabel, fill: Frame, percent: TextLabel } } = {}
	local oddsList = new("Frame", {
		Position = UDim2.fromOffset(224, 104),
		Size = UDim2.fromOffset(354, 160),
		BackgroundTransparency = 1,
	}, panel)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, oddsList)
	for index, rarity in Relics.Rarities do
		local frame =
			new("Frame", { LayoutOrder = index, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }, oddsList)
		local name = label(frame, { Size = UDim2.fromOffset(100, 20), TextSize = 14 })
		local track = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 108, 0.5, 0),
			Size = UDim2.fromOffset(176, 8),
			BackgroundColor3 = Color3.fromRGB(22, 15, 11),
			BorderSizePixel = 0,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, track)
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, fill)
		local percent = label(frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(64, 20),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		oddsRows[rarity.id] = { frame = frame, name = name, fill = fill, percent = percent }
	end

	-- Barres de pitié (une par règle de la caisse, au plus 2) : « Rare ou mieux garantie    0 / 10 caisses ».
	new("Frame", {
		Position = UDim2.fromOffset(224, 267),
		Size = UDim2.fromOffset(354, 2),
		BackgroundColor3 = BaseUI.Colors.BRASS_DARK,
		BorderSizePixel = 0,
	}, panel)
	local pityRows: { { title: TextLabel, count: TextLabel, fill: Frame, frame: Frame } } = {}
	for index = 1, 2 do
		local frame = new("Frame", {
			Position = UDim2.fromOffset(224, 272 + (index - 1) * 31),
			Size = UDim2.fromOffset(354, 28),
			BackgroundTransparency = 1,
		}, panel)
		local title = label(frame, { Size = UDim2.fromOffset(220, 18), TextSize = 14 })
		local count = label(frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(130, 18),
			TextSize = 14,
			TextColor3 = COLOR_GOLD,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local track = new("Frame", {
			Position = UDim2.fromOffset(0, 20),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundColor3 = Color3.fromRGB(22, 15, 11),
			BorderSizePixel = 0,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, track)
		local fill = new("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = BaseUI.Colors.BRASS,
			BorderSizePixel = 0,
		}, track)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
		pityRows[index] = { title = title, count = count, fill = fill, frame = frame }
	end

	local function refresh()
		local crate = selected
		titleLabel.Text = text(crate.nameKey)
		descLabel.Text = text(crate.nameKey .. ".desc")
		for id, tab in tabButtons do
			BaseUI.skinButton(tab, if id == crate.id then "laiton" else "bois")
		end
		local fragments, stock = number("Fragments"), number("Crate_" .. crate.id)
		fragmentsLabel.Text = text("ui.crates.fragments", fragments)
		stockLabel.Text = text("ui.crates.stock", stock)
		local waiting = number("ReserveCount")
		waitingLabel.Text = if waiting > 0 then text("ui.crates.waiting", waiting) else ""
		waitingLabel.Visible = waiting > 0
		oddsTitle.Text = text("ui.crates.odds")
		local maxWeight = 0
		for _, rarity in Relics.Rarities do
			maxWeight = math.max(maxWeight, crate.weights[rarity.id] or 0)
		end
		for _, rarity in Relics.Rarities do
			local weight = crate.weights[rarity.id]
			local row = oddsRows[rarity.id]
			local color = BaseUI.readable(rarity.color)
			row.frame.Visible = weight ~= nil and weight > 0
			row.name.Text = text(rarity.nameKey)
			row.name.TextColor3 = color
			row.fill.BackgroundColor3 = color
			row.percent.TextColor3 = color
			if weight ~= nil and maxWeight > 0 then
				row.percent.Text = string.format("%g", weight) .. " %"
				row.fill.Size = UDim2.fromScale(math.clamp(weight / maxWeight, 0.015, 1), 1)
			end
		end

		-- Pitié : compteurs publiés par le serveur (un par règle, dans l'ordre de la config).
		local counters = {}
		local raw = player:GetAttribute("Pity_" .. crate.id)
		if type(raw) == "string" then
			for value in string.gmatch(raw, "[^,]+") do
				table.insert(counters, tonumber(value) or 0)
			end
		end
		for index, row in pityRows do
			local rule = crate.pity[index]
			local rarity = if rule ~= nil then rarityByOrder(rule.minRarityOrder) else nil
			row.frame.Visible = rule ~= nil and rarity ~= nil
			if rule ~= nil and rarity ~= nil then
				local done = math.clamp(counters[index] or 0, 0, rule.everyN)
				row.title.Text = text("ui.crates.pityTitle", text(rarity.nameKey))
				row.count.Text = text("ui.crates.pityCount", done, rule.everyN)
				row.fill.Size = UDim2.fromScale(done / rule.everyN, 1)
			end
		end

		buyOne.Text = text("ui.crates.buy", 1, crate.priceFragments)
		buyTen.Text =
			text("ui.crates.buy", Crates.Rewards.maxBatchOpen, crate.priceFragments * Crates.Rewards.maxBatchOpen)
		openOne.Text = text("ui.crates.open", 1)
		local tenCount = math.min(Crates.Rewards.maxBatchOpen, stock)
		openTen.Text = text("ui.crates.open", math.max(2, tenCount))
		BaseUI.skinButton(buyOne, if fragments >= crate.priceFragments then "laiton" else "bois")
		BaseUI.skinButton(
			buyTen,
			if fragments >= crate.priceFragments * Crates.Rewards.maxBatchOpen then "laiton" else "bois"
		)
		BaseUI.skinButton(openOne, if stock >= 1 then "vert" else "bois")
		BaseUI.skinButton(openTen, "vert")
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
