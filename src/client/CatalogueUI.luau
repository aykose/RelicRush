--!strict

-- Catalogue (thème musée) : registre des reliques déjà possédées, par Aile. Une case découverte montre le nom et la couleur de la rareté ; une case inconnue reste en pointillés « ??? ».
-- Chaque set de 8 reliques découvertes d'une Aile donne un bonus de revenu permanent (Config/Codex). TOUT est affichage : la liste vient de l'attribut « Codex » écrit par le serveur
-- (data.codex), le bonus de « CodexBonus » ; le client n'envoie rien. Conception 620 x 372, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Codex = require(ReplicatedStorage.Shared.Config.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local ModelView = require(script.Parent.ModelView)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)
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

-- Onglets : les Ailes de la config, puis l'Aile Secrète (elle n'est pas dans Config/Wings : ni Gouffre, ni caisse).
local tabList: { Wings.Wing } = table.clone(Wings.List)
table.insert(
	tabList,
	{ id = SecretWing.id, order = 99, nameKey = SecretWing.nameKey, requiredRebirth = 0, enabled = true } :: any
)

-- Reliques d'une Aile, de la plus commune à la plus rare (ordre stable : rareté, puis position dans la config).
-- `found` : reliques découvertes ; celle d'un event reste cachée tant qu'on ne l'a pas.
local function itemsOfWing(wingId: string, found: { [string]: boolean }): { Relics.Item }
	local list: { { item: Relics.Item, index: number } } = {}
	for index, item in Relics.Items do
		if item.wing == wingId and (item.event ~= true or found[item.id] == true) then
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
	BaseUI.hideInExpedition(gui)

	-- Bouton du HUD : colonne gauche, sous Maison / Alarme / Caisses.
	local openButton = new("TextButton", {
		Name = "CatalogueButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 108),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		Text = text("ui.catalogue"),
	}, gui)
	BaseUI.skinButton(openButton, "bronze")

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel, content, closeButton = BaseUI.window(dim, {
		width = 620,
		height = 372,
		title = text("ui.catalogue"),
		icon = "book",
		color = C.FOREST,
	})

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.Font = props.Font or Enum.Font.FredokaOne
		props.TextColor3 = props.TextColor3 or C.TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- En-tête : compteur de l'Aile (blanc, à droite du bandeau).
	local countLabel = label(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 0),
		Size = UDim2.fromOffset(150, 50),
		TextSize = 26,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Onglets : une Aile par onglet (les Ailes pas encore ouvertes sont éteintes).
	local selectedWing = Wings.List[1].id
	local tabsRow = new("Frame", {
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.fromOffset(452, 30), -- « Mes reliques » commence à 476
		BackgroundTransparency = 1,
	}, content)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabsRow)
	local tabs: { [string]: TextButton } = {}
	local soonShown = false
	for _, wing in tabList do
		-- Une seule Aile « Bientôt » (la prochaine) : la rangée s'arrête avant « Mes reliques » (les autres onglets passaient dessous).
		if not wing.enabled then
			if soonShown then
				continue
			end
			soonShown = true
		end
		local tab = new("TextButton", {
			LayoutOrder = wing.order,
			Size = UDim2.fromOffset(if wing.enabled then 92 else 34, 30),
			TextSize = 14,
			Text = if wing.enabled then text(wing.nameKey) else tostring(wing.order),
		}, tabsRow)
		BaseUI.skinButton(tab, "bois")
		tabs[wing.id] = tab
	end

	-- « Mes reliques » : la liste de mes vitrines avec vente de n'importe où (autre fenêtre, MyRelicsUI) ; à droite des onglets.
	local myRelicsButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(590, 8),
		Size = UDim2.fromOffset(128, 30),
		TextSize = 14,
		Text = text("ui.myRelics"),
	}, content)
	BaseUI.skinButton(myRelicsButton, "vert")
	myRelicsButton.Activated:Connect(function()
		dim.Visible = false
		BaseUI.openPanel("relics")
	end)

	-- Grille des reliques (défilante : sur un petit écran toutes les cases restent accessibles).
	local grid = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.fromOffset(574, 206),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.OUTLINE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, content)
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(100, 88), -- 5 colonnes : la grille remplit toute la largeur
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 18),
		PaddingRight = UDim.new(0, 18),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	}, grid)
	local soonLabel = label(content, {
		Position = UDim2.fromOffset(24, 110),
		Size = UDim2.fromOffset(574, 30),
		TextSize = 22,
		TextColor3 = C.SEPIA,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("catalogue.soon"),
		Visible = false,
	})

	-- Pied : barre de progression vers le prochain set (le texte DANS la barre), puis Aile et bonus.
	local track = new("Frame", {
		Position = UDim2.fromOffset(16, 260),
		Size = UDim2.fromOffset(574, 24),
		BackgroundColor3 = C.OUTLINE,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, content)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, track)
	BaseUI.brass(track, 1.5)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.FOREST,
		BorderSizePixel = 0,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, fill)
	local setLabel = label(track, {
		Size = UDim2.fromScale(1, 1),
		TextSize = 15,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local wingLabel = label(content, {
		Visible = false, -- le compteur de l'en-tête dit déjà la progression de l'Aile
		Position = UDim2.fromOffset(20, 290),
		Size = UDim2.fromOffset(240, 20),
		TextSize = 14,
		TextColor3 = C.SEPIA,
	})
	local bonusLabel = label(content, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 290),
		Size = UDim2.fromOffset(560, 20),
		TextSize = 15,
		TextColor3 = C.FOREST,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	BaseUI.fit(bonusLabel, 10) -- les indices peuvent être longs

	-- FILTRE « Mutation » (2026-12-29, demande du propriétaire) : un menu déroulant à côté des Ailes. Rien de choisi = le Catalogue normal ;
	-- une mutation choisie = les mêmes cases, mais découvertes seulement si on a possédé la relique AVEC cette mutation.
	local selectedMutation: string? = nil
	local filterButton = new("TextButton", {
		Name = "MutationFilter",
		LayoutOrder = 1000,
		Size = UDim2.fromOffset(104, 30),
		TextSize = 14,
		Text = "",
	}, tabsRow)
	BaseUI.fit(filterButton, 9)
	local catcher = new("TextButton", { -- toucher à côté ferme le menu
		Name = "MenuCatcher",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 20,
		Visible = false,
	}, content)
	local menu = new("Frame", {
		Name = "MutationMenu",
		Position = UDim2.fromOffset(330, 42),
		Size = UDim2.fromOffset(190, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.PARCH_DARK,
		ZIndex = 21,
	}, catcher)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, menu)
	BaseUI.brass(menu, 2)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, menu)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 8),
	}, menu)

	local refresh: () -> ()

	local function fillMenu(choices: { any })
		for _, child in menu:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local function option(order: number, id: string?, name: string, color: Color3?)
			local row = new("TextButton", {
				Name = "Option",
				LayoutOrder = order,
				Size = UDim2.new(1, 0, 0, 34),
				TextSize = 16,
				Text = name,
				ZIndex = 22,
			}, menu)
			BaseUI.skinButton(row, if id == selectedMutation then "laiton" else "bois")
			if color ~= nil then
				local dot = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromOffset(14, 14),
					BackgroundColor3 = color,
					ZIndex = 23,
				}, row)
				new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
				new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, dot)
			end
			row.Activated:Connect(function()
				selectedMutation = id
				catcher.Visible = false
				refresh()
			end)
		end
		option(0, nil, text("catalogue.mutation.none"), nil)
		for index, mutation in choices do
			option(index, mutation.id, text(mutation.nameKey), mutation.color)
		end
	end
	filterButton.Activated:Connect(function()
		catcher.Visible = not catcher.Visible
	end)
	catcher.Activated:Connect(function()
		catcher.Visible = false
	end)

	function refresh()
		local found = CodexRules.decode(player:GetAttribute("Codex"))
		local mutated = CodexRules.decodeMutations(player:GetAttribute("CodexMutations"))
		local wing
		for _, candidate in tabList do
			if candidate.id == selectedWing then
				wing = candidate
			end
		end
		for id, tab in tabs do
			BaseUI.skinButton(tab, if id == selectedWing then "laiton" else "bois")
		end
		-- L'Aile Secrète est faite de reliques uniques : pas de mutation, donc pas de filtre.
		local choices = if wing ~= nil
				and wing.enabled
				and selectedWing ~= SecretWing.id
			then CodexRules.mutationChoices(selectedWing, mutated)
			else {}
		local mutation = nil
		for _, choice in choices do
			if choice.id == selectedMutation then
				mutation = choice
			end
		end
		if mutation == nil then
			selectedMutation = nil -- autre Aile : ses mutations sont différentes
		end
		filterButton.Visible = #choices > 0
		filterButton.Text = (if mutation ~= nil then text(mutation.nameKey) else text("catalogue.mutation")) .. " ▼"
		BaseUI.skinButton(filterButton, if mutation ~= nil then "violet" else "noyer")
		fillMenu(choices)
		local owned = if mutation ~= nil then mutated[mutation.id] or {} else found
		local items = if wing ~= nil and wing.enabled then itemsOfWing(selectedWing, found) else {}
		soonLabel.Visible = wing ~= nil and not wing.enabled
		grid.Visible = wing ~= nil and wing.enabled

		-- Cases : on réutilise les enfants (peu nombreux) en les reconstruisant à chaque rafraîchissement.
		for _, child in grid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local discovered = 0
		local secret = selectedWing == SecretWing.id
		for index, item in items do
			local rarity = rarityById[item.rarity]
			local known = owned[item.id] == true
			local named = known or found[item.id] == true -- relique connue, mais pas encore avec cette mutation : on lit son nom
			if known then
				discovered += 1
			end
			local color = if mutation ~= nil then mutation.color else rarity.color
			local cell = new("Frame", {
				LayoutOrder = index,
				BackgroundColor3 = C.WHITE,
			}, grid)
			new("UICorner", { CornerRadius = UDim.new(0, 9) }, cell)
			local base = if known then color else Color3.fromRGB(92, 40, 52)
			new("UIGradient", { Color = ColorSequence.new(base:Lerp(C.WHITE, 0.3), base), Rotation = 90 }, cell)
			BaseUI.brass(cell, 1.5)
			-- Découverte : son modèle 3D (l'amphore attend pendant le chargement) ; inconnue : silhouette sombre. Nom court dessous.
			local icon = BaseUI.icon(cell, "amphora", {
				Name = "Gem",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 5),
				Size = UDim2.fromOffset(44, 44),
				ImageColor3 = if known then C.WHITE else Color3.fromRGB(36, 8, 14),
			})
			if known then
				ModelView.preview(cell, item.id, color, {
					Name = "Model",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 1),
					Size = UDim2.fromOffset(64, 60),
				}, function()
					icon:Destroy()
				end)
			end
			label(cell, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -3),
				Size = UDim2.new(1, -8, 0, 32),
				TextSize = 12,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = C.WHITE,
				TextStrokeColor3 = C.OUTLINE,
				TextStrokeTransparency = 0.2,
				Text = if named then text(item.nameKey) else "???",
			})
			local hintKey = SecretWing.Hints[item.id]
			local baseItem = if item.base ~= nil then RelicInfo.getItem(item.base) else nil
			if secret and (baseItem ~= nil or (not known and hintKey ~= nil)) then
				new("TextButton", {
					Name = "Hint",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = "",
				}, cell).Activated:Connect(function()
					BaseUI.playClick()
					if baseItem == nil then
						bonusLabel.Text = text(hintKey :: string)
					elseif found[baseItem.id] then
						bonusLabel.Text = text("secret.hint.variant", text(baseItem.nameKey), SecretWing.variantOdds)
					else
						-- La base n'est pas encore découverte : on ne dit pas son nom, seulement où la chercher.
						bonusLabel.Text =
							text("secret.hint.base", text("wing." .. string.lower(baseItem.wing)), text(rarity.nameKey))
					end
				end)
			end
		end

		local total = #items
		local percent = if total > 0 then math.floor(discovered / total * 100 + 0.5) else 0
		countLabel.Text = `{discovered} / {total}`
		wingLabel.Text = if wing ~= nil and wing.enabled
			then text("catalogue.wingProgress", text(wing.nameKey), percent)
			else ""
		if secret then
			setLabel.Text = text("secret.progress", discovered, total)
			fill.Size = UDim2.fromScale(discovered / math.max(1, total), 1)
			bonusLabel.Text = text("secret.touch")
			return
		end
		if mutation ~= nil then
			setLabel.Text = text("catalogue.mutation.found", text(mutation.nameKey), discovered, total)
			fill.Size = UDim2.fromScale(discovered / math.max(1, total), 1)
			bonusLabel.Text = text("catalogue.mutation.info", mutation.multiplier, string.format("%g", mutation.chance))
			return
		end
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
			catcher.Visible = false
			refresh()
		end)
	end
	local function open()
		catcher.Visible = false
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
	player:GetAttributeChangedSignal("CodexMutations"):Connect(function()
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
end

return CatalogueUI
