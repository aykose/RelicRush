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
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local COLOR_TEXT = BaseUI.Colors.TEXT
local COLOR_MUTED = BaseUI.Colors.INK_SOFT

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

	-- Bouton discret quand il y a des caisses à ouvrir. Il fait partie de la pile en bas à gauche, au-dessus de Maison, Inviter et des cadeaux
	-- (2026-12-27 : à une hauteur fixe, il recouvrait « Inviter » sur téléphone).
	local badge = new("Frame", {
		Name = "CratesHolder",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local badgeScale = new("UIScale", {}, badge)
	local badgeButton = new("TextButton", {
		Name = "CratesButton",
		Size = UDim2.fromScale(1, 1),
		TextSize = 16,
		Text = "",
	}, badge)
	BaseUI.skinButton(badgeButton, "bronze")
	local neighbours: { GuiObject } = {} -- cadeaux affichés sous lui : chacun prend une place
	local function placeBadge()
		local slot = 2
		for _, neighbour in neighbours do
			if neighbour.Visible then
				slot += 1
			end
		end
		badgeScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		badge.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom() - 52 * slot * badgeScale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeBadge)
	BaseUI.onPreferredInputChanged(placeBadge)
	placeBadge()
	for guiName, holderName in { DailyGui = "DailyHolder", PlayGiftGui = "PlayGiftHolder" } do
		task.spawn(function()
			local other = player:WaitForChild("PlayerGui"):WaitForChild(guiName, 60)
			local holder = other and other:WaitForChild(holderName, 60)
			if holder ~= nil and holder:IsA("GuiObject") then
				table.insert(neighbours, holder)
				holder:GetPropertyChangedSignal("Visible"):Connect(placeBadge)
				placeBadge()
			end
		end)
	end

	-- Panneau principal : 600 x 340 de conception (paysage mobile), mis à l'échelle de l'écran. À gauche le coffre, les stocks et les boutons ; à droite le cartel, les chances en barres
	-- (TOUTES les issues, somme 100 %) et les barres de pitié.
	local dim = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BaseUI.Colors.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local windowPanel, panel, closeButton = BaseUI.window(dim, {
		width = 620,
		height = 392,
		title = "",
		icon = "chest",
		color = BaseUI.Colors.BORDEAUX_LIGHT,
	})
	local titleLabel: TextLabel = windowPanel.Title
	local C = BaseUI.Colors

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Colonne gauche : grande image du coffre sur fond orange, Fragments et stock avec leurs icônes.
	local art = new("Frame", {
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.fromOffset(180, 112),
		BackgroundColor3 = C.WHITE,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, art)
	new("UIGradient", { Color = ColorSequence.new(C.ORANGE:Lerp(C.WHITE, 0.35), C.ORANGE), Rotation = 90 }, art)
	BaseUI.brass(art, 1.5)
	BaseUI.icon(art, "chest", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(100, 100),
	})

	BaseUI.icon(panel, "gem", { Position = UDim2.fromOffset(20, 128), Size = UDim2.fromOffset(24, 24) })
	local fragmentsLabel =
		label(panel, { Position = UDim2.fromOffset(50, 128), Size = UDim2.fromOffset(150, 24), TextSize = 17 })
	BaseUI.icon(panel, "chest", { Position = UDim2.fromOffset(20, 154), Size = UDim2.fromOffset(24, 24) })
	local stockLabel =
		label(panel, { Position = UDim2.fromOffset(50, 154), Size = UDim2.fromOffset(150, 24), TextSize = 17 })
	local waitingLabel = label(panel, {
		Position = UDim2.fromOffset(20, 180),
		Size = UDim2.fromOffset(180, 32),
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.BORDEAUX_LIGHT,
	})

	-- Boutons, empilés depuis le bas de la colonne gauche (ceux qui disparaissent libèrent la place).
	local buttons = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -12),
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
			Size = UDim2.new(1, 0, 0, 38),
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextWrapped = true,
		}, buttons)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, b)
		BaseUI.skinButton(b, kind)
		return b
	end
	-- Choix de l'Aile (caisse « Aile au choix » seulement) : un bouton qui fait défiler les Ailes que le joueur a débloquées. Le serveur revérifie l'Aile à l'ouverture.
	local wingButton = button("violet")
	local chosenWing: string = Wings.List[1].id
	local function unlockedWingIds(): { string }
		local list = {}
		for _, wing in Wings.List do
			if WingRules.isUnlocked(wing.id, number("Rebirths")) then
				table.insert(list, wing.id)
			end
		end
		return list
	end
	local buyOne = button("laiton")
	local buyTen = button("laiton")
	-- Boutons d'achat : « 10 x   1200 » et la gemme à droite (l'image dit « Fragments »).
	for _, buyButton in { buyOne, buyTen } do
		local padding = buyButton:FindFirstChildOfClass("UIPadding")
		if padding ~= nil then
			padding.PaddingRight = UDim.new(0, 36)
		end
		BaseUI.icon(buyButton, "gem", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 34, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
		})
	end
	local openOne = button("vert")
	local openTen = button("vert")

	-- Colonne de droite : description (ou sélecteur si plusieurs caisses), chances.
	local descLabel = label(panel, {
		Position = UDim2.fromOffset(224, 8),
		Size = UDim2.fromOffset(376, 20),
		TextSize = 15,
		TextColor3 = COLOR_MUTED,
	})
	local tabsRow = new("Frame", {
		Position = UDim2.fromOffset(224, 6),
		Size = UDim2.fromOffset(376, 26),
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
		BaseUI.skinButton(tab, "violet")
		tabButtons[crate.id] = tab
	end
	descLabel.Visible = false -- moins de texte : le titre de la fenêtre et les chances suffisent
	local oddsTitle = label(panel, {
		Position = UDim2.fromOffset(224, 36),
		Size = UDim2.fromOffset(376, 18),
		TextSize = 14,
		TextColor3 = COLOR_MUTED,
	})

	-- Une ligne par rareté (dans l'ordre de la config) : barre de la couleur de la rareté, proportionnelle à la chance, le nom à gauche et le pourcentage réel à droite (cerné de foncé).
	-- Les raretés sans chance sont masquées.
	local oddsRows: { [string]: { frame: Frame, name: TextLabel, fill: Frame, percent: TextLabel } } = {}
	local oddsList = new("Frame", {
		Position = UDim2.fromOffset(224, 56),
		Size = UDim2.fromOffset(376, 190),
		BackgroundTransparency = 1,
	}, panel)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, oddsList)
	for index, rarity in Relics.Rarities do
		local frame = new("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 21),
			BackgroundColor3 = C.OUTLINE,
			ClipsDescendants = true,
		}, oddsList)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, frame)
		local fill =
			new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.WHITE, BorderSizePixel = 0 }, frame)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, fill)
		local name = label(frame, {
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.fromOffset(150, 21),
			TextSize = 14,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
		})
		local percent = label(frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, 0),
			Size = UDim2.fromOffset(80, 21),
			TextSize = 14,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		oddsRows[rarity.id] = { frame = frame, name = name, fill = fill, percent = percent }
	end

	-- Barres de pitié (une par règle de la caisse, au plus 2) : plaque sombre, barre jaune qui se remplit, « Rare ou mieux garantie  0 / 10 caisses ».
	local pityRows: { { title: TextLabel, count: TextLabel, fill: Frame, frame: Frame } } = {}
	for index = 1, 2 do
		local frame = new("Frame", {
			Position = UDim2.fromOffset(224, 252 + (index - 1) * 32),
			Size = UDim2.fromOffset(376, 28),
			BackgroundColor3 = C.OUTLINE,
			ClipsDescendants = true,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
		local fill = new("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = C.PURPLE,
			BorderSizePixel = 0,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, fill)
		local title = label(frame, {
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.fromOffset(240, 28),
			TextSize = 13,
			TextColor3 = C.WHITE,
		})
		local count = label(frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, 0),
			Size = UDim2.fromOffset(130, 28),
			TextSize = 13,
			TextColor3 = C.WHITE,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		pityRows[index] = { title = title, count = count, fill = fill, frame = frame }
	end

	local function refresh()
		local crate = selected
		titleLabel.Text = text(crate.nameKey)
		descLabel.Text = text(crate.nameKey .. ".desc")
		for id, tab in tabButtons do
			BaseUI.skinButton(tab, if id == crate.id then "laiton" else "violet")
		end
		local fragments, stock = number("Fragments"), number("Crate_" .. crate.id)
		fragmentsLabel.Text = tostring(fragments) -- la gemme dit « Fragments »
		stockLabel.Text = "x" .. tostring(stock) -- le coffre dit « caisses non ouvertes »
		local waiting = number("ReserveCount")
		waitingLabel.Text = if waiting > 0 then text("ui.crates.waiting", waiting) else ""
		waitingLabel.Visible = waiting > 0
		oddsTitle.Text = text("ui.crates.odds.variant", SecretWing.variantOdds)
		local maxWeight = 0
		for _, rarity in Relics.Rarities do
			maxWeight = math.max(maxWeight, crate.weights[rarity.id] or 0)
		end
		for _, rarity in Relics.Rarities do
			local weight = crate.weights[rarity.id]
			local row = oddsRows[rarity.id]
			local color = rarity.color
			row.frame.Visible = weight ~= nil and weight > 0
			row.name.Text = text(rarity.nameKey)
			row.fill.BackgroundColor3 = color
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

		-- Caisse « Aile au choix » : bouton de choix d'Aile ; jamais d'achat (récompense seulement).
		local choosing = crate.wing == Crates.ChooseWing
		local wingIds = unlockedWingIds()
		if table.find(wingIds, chosenWing) == nil and #wingIds > 0 then
			chosenWing = wingIds[1]
		end
		player:SetAttribute("CrateWingChoice", chosenWing) -- local : lu par les écrans de résultat pour « rouvrir » avec la même Aile
		local chosenInfo = WingRules.get(chosenWing)
		wingButton.Visible = choosing
		wingButton.Text = text("ui.crates.wing", if chosenInfo ~= nil then text(chosenInfo.nameKey) else "")
		local buyable = crate.buyable ~= false
		buyOne.Visible = buyable
		buyTen.Visible = buyable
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

		-- Bouton du HUD : visible seulement s'il y a une caisse à ouvrir (stock de TOUTES les caisses). La Réserve a son propre bouton.
		local totalStock = 0
		for _, other in Crates.List do
			totalStock += number("Crate_" .. other.id)
		end
		badge.Visible = totalStock > 0 and not dim.Visible
		badgeButton.Text = text("ui.crates.badge", totalStock)
	end

	local function send(remoteName: string, count: number)
		-- Le choix d'Aile n'est envoyé que pour la caisse « Aile au choix » ; le serveur le valide.
		Remotes.get(remoteName)
			:FireServer(selected.id, count, if selected.wing == Crates.ChooseWing then chosenWing else nil)
	end
	wingButton.Activated:Connect(function()
		local wingIds = unlockedWingIds()
		local index = table.find(wingIds, chosenWing) or 0
		if #wingIds > 0 then
			chosenWing = wingIds[index % #wingIds + 1]
		end
		refresh()
	end)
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
	badgeButton.Activated:Connect(function()
		open(nil)
	end)
	-- 7e guichet du hub « Caisses » (2026-12-22, « un endroit où je peux les ouvrir ») : la dalle ouvre ce panneau. Bouton FANTÔME pour BaseUI.
	local hubProxy =
		new("TextButton", { Name = "CratesHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, dim.Parent)
	BaseUI.bindPanel("crates", dim, hubProxy, function()
		open(nil)
	end)

	local watched = { "Fragments", "ReserveCount", "Rebirths" }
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
