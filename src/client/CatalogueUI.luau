--!strict

-- Catalogue (thème musée) : registre des reliques déjà possédées, par Aile. Une case découverte montre le nom et la couleur de la rareté ; une case inconnue reste en pointillés « ??? ».
-- Chaque set de 8 reliques découvertes d'une Aile donne un bonus de revenu permanent (Config/Codex). TOUT est affichage : la liste vient de l'attribut « Codex » écrit par le serveur
-- (data.codex), le bonus de « CodexBonus » ; le client n'envoie rien. Conception 620 x 372, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local Codex = require(ReplicatedStorage.Shared.Config.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local C = BaseUI.Colors
local new = BaseUI.new

local CatalogueUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local rarityById: { [string]: Relics.Rarity } = {}
for _, rarity in Relics.Rarities do
	rarityById[rarity.id] = rarity
end

-- Reliques d'une Aile, de la plus commune à la plus rare (ordre stable : rareté, puis position dans la config).
local function itemsOfWing(wingId: string): { Relics.Item }
	local list: { { item: Relics.Item, index: number } } = {}
	for index, item in Relics.Items do
		if item.wing == wingId then
			table.insert(list, { item = item, index = index })
		end
	end
	table.sort(list, function(a, b)
		local orderA = rarityById[a.item.rarity].order
		local orderB = rarityById[b.item.rarity].order
		if orderA ~= orderB then
			return orderA < orderB
		end
		return a.index < b.index
	end)
	local items = {}
	for _, entry in list do
		table.insert(items, entry.item)
	end
	return items
end

function CatalogueUI.start()
	local gui = new("ScreenGui", {
		Name = "CatalogueGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Le HUD du musée disparaît pendant une expédition (comme le bouton Rebirth).
	RunService.Heartbeat:Connect(function()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end)

	-- Bouton du HUD : colonne gauche, sous Maison / Alarme / Caisses.
	local openButton = new("TextButton", {
		Name = "CatalogueButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 108),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		Text = text("ui.catalogue"),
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

	-- En-tête : registre, titre, compteur de l'Aile.
	label(panel, {
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("catalogue.caption"),
	})
	label(panel, {
		Position = UDim2.fromOffset(24, 30),
		Size = UDim2.fromOffset(300, 40),
		Font = Enum.Font.Merriweather,
		TextSize = 32,
		Text = text("ui.catalogue"),
	})
	local countLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(540, 12),
		Size = UDim2.fromOffset(200, 34),
		Font = Enum.Font.Merriweather,
		TextSize = 30,
		TextColor3 = C.BRASS_LIGHT,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local wingLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(540, 46),
		Size = UDim2.fromOffset(220, 16),
		TextSize = 12,
		TextColor3 = C.MUTED,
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

	-- Onglets : une Aile par onglet (les Ailes pas encore ouvertes sont éteintes).
	local selectedWing = Wings.List[1].id
	local tabsRow = new("Frame", {
		Position = UDim2.fromOffset(24, 76),
		Size = UDim2.fromOffset(572, 30),
		BackgroundTransparency = 1,
	}, panel)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabsRow)
	local tabs: { [string]: TextButton } = {}
	for _, wing in Wings.List do
		local tab = new("TextButton", {
			LayoutOrder = wing.order,
			Size = UDim2.fromOffset(if wing.enabled then 110 else 58, 30),
			Font = Enum.Font.GothamBlack,
			TextSize = 14,
			Text = if wing.enabled then text(wing.nameKey) else text("catalogue.wingTab", wing.order),
		}, tabsRow)
		BaseUI.skinButton(tab, "bois")
		tabs[wing.id] = tab
	end

	-- Grille des reliques (défilante : sur un petit écran toutes les cases restent accessibles).
	local grid = new("ScrollingFrame", {
		Position = UDim2.fromOffset(24, 114),
		Size = UDim2.fromOffset(572, 186),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.BRASS,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, panel)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) },
		grid
	)
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(104, 70),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	new(
		"UIPadding",
		{ PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4) },
		grid
	)
	local soonLabel = label(panel, {
		Position = UDim2.fromOffset(24, 180),
		Size = UDim2.fromOffset(572, 30),
		Font = Enum.Font.Merriweather,
		TextSize = 20,
		TextColor3 = C.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("catalogue.soon"),
		Visible = false,
	})

	-- Pied : progression vers le prochain set et bonus actuel.
	local setLabel = label(panel, {
		Position = UDim2.fromOffset(24, 310),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 13,
		TextColor3 = C.MUTED,
	})
	local bonusLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(596, 310),
		Size = UDim2.fromOffset(280, 16),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(128, 206, 156),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = new("Frame", {
		Position = UDim2.fromOffset(24, 330),
		Size = UDim2.fromOffset(572, 12),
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
	label(panel, {
		Position = UDim2.fromOffset(24, 346),
		Size = UDim2.fromOffset(572, 16),
		TextSize = 12,
		TextColor3 = C.MUTED,
		Text = text("catalogue.rule", Codex.setSize, string.format("%g", Codex.bonusPerSet * 100)),
	})

	local function refresh()
		local found = CodexRules.decode(player:GetAttribute("Codex"))
		local wing
		for _, candidate in Wings.List do
			if candidate.id == selectedWing then
				wing = candidate
			end
		end
		for id, tab in tabs do
			BaseUI.skinButton(tab, if id == selectedWing then "laiton" else "bois")
		end
		local items = if wing ~= nil and wing.enabled then itemsOfWing(selectedWing) else {}
		soonLabel.Visible = wing ~= nil and not wing.enabled
		grid.Visible = wing ~= nil and wing.enabled

		-- Cases : on réutilise les enfants (peu nombreux) en les reconstruisant à chaque rafraîchissement.
		for _, child in grid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local discovered = 0
		for index, item in items do
			local rarity = rarityById[item.rarity]
			local known = found[item.id] == true
			if known then
				discovered += 1
			end
			local color = BaseUI.readable(rarity.color)
			local cell = new("Frame", {
				LayoutOrder = index,
				BackgroundColor3 = if known then Color3.fromRGB(58, 43, 33) else Color3.fromRGB(30, 22, 17),
			}, grid)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, cell)
			new("UIStroke", {
				Color = if known then color else C.LOCKED,
				Thickness = if known then 2 else 1.5,
				Transparency = if known then 0 else 0.3,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, cell)
			local gem = BaseUI.gem(
				cell,
				26,
				UDim2.new(0.5, 0, 0, 4),
				Vector2.new(0.5, 0),
				if known then color else Color3.fromRGB(78, 62, 52)
			)
			gem.Name = "Gem"
			label(cell, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -3),
				Size = UDim2.new(1, -8, 0, 34),
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = if known then C.CREAM else C.MUTED,
				Text = if known then text(item.nameKey) else "???",
			})
		end

		local total = #items
		local percent = if total > 0 then math.floor(discovered / total * 100 + 0.5) else 0
		countLabel.Text = `{discovered} / {total}`
		wingLabel.Text = if wing ~= nil and wing.enabled
			then text("catalogue.wingProgress", text(wing.nameKey), percent)
			else ""
		local inSet = discovered % Codex.setSize
		setLabel.Text = text("catalogue.nextSet", inSet, Codex.setSize)
		fill.Size = UDim2.fromScale(inSet / Codex.setSize, 1)
		local bonus = player:GetAttribute("CodexBonus_" .. selectedWing)
		bonusLabel.Text = text(
			"catalogue.bonus",
			string.format("%g", math.floor((if type(bonus) == "number" then bonus else 0) * 1000 + 0.5) / 10)
		)
	end

	for id, tab in tabs do
		tab.Activated:Connect(function()
			selectedWing = id
			refresh()
		end)
	end
	local function open()
		refresh()
		dim.Visible = true
	end
	BaseUI.bindPanel("catalogue", dim, openButton, open)
	openButton.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	player:GetAttributeChangedSignal("Codex"):Connect(function()
		if dim.Visible then
			refresh()
		end
	end)
	for _, wingEntry in Wings.List do
		player:GetAttributeChangedSignal("CodexBonus_" .. wingEntry.id):Connect(function()
			if dim.Visible then
				refresh()
			end
		end)
	end
	refresh()
end

return CatalogueUI
