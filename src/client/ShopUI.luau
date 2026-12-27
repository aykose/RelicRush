--!strict

-- Boutique (thème musée) : quatre passes permanents en cartes crème (médaillon, nom, description, bouton), puis les packs de pièces. Tout est AFFICHAGE : la liste vient de
-- Config/Products, la possession de l'attribut « Pass_<id> » écrit par le serveur ; le client envoie seulement ShopBuy (genre + identifiant), le serveur vérifie tout et ouvre lui-même
-- la fenêtre d'achat Roblox. Un article sans identifiant Roblox (0) est montré « Bientôt » et ne peut pas être acheté. Conception 620 x 372, mise à l'échelle de l'écran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PriceCache = require(script.Parent.PriceCache)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local CrateUI = require(script.Parent.CrateUI)

local C = BaseUI.Colors
local new = BaseUI.new

type Entry = {
	kind: string, -- "pack" | "potion" | "item" (ce que le client envoie à ShopBuy)
	id: string,
	nameKey: string?,
	descKey: string?,
	descArg: number?,
	productId: number,
	priceRobux: number,
	oneTime: boolean?,
	style: string?, -- clé de ENTRY_STYLE (image et couleur)
	random: boolean?, -- contenu aléatoire payant (soumis à PolicyService)
}

local ShopUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function ShopUI.start()
	local gui = new("ScreenGui", {
		Name = "ShopGui",
		ResetOnSpawn = false,
		DisplayOrder = 16, -- au-dessus de tous les boutons du HUD
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local openButton = new("TextButton", {
		Name = "ShopButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 158),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		Text = text("ui.shop"),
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
	local panel, content, closeButton = ClassicUI.window(dim, {
		width = 700,
		height = 430,
		title = text("ui.shop"),
		icon = "bag",
	})
	_ = panel

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.FredokaOne
		props.TextColor3 = props.TextColor3 or C.TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Image et couleur de chaque article (l'image parle avant le texte).
	local PASS_STYLE: { [string]: { icon: string, color: Color3 } } = {
		slots6 = { icon = "frame", color = C.BLUE },
		offline8 = { icon = "clock", color = C.ORANGE },
		vip = { icon = "crown", color = C.BORDEAUX },
		speed20 = { icon = "bolt", color = C.FOREST },
		vaults3 = { icon = "chest", color = C.PURPLE },
		bigBackpack = { icon = "bag", color = C.BLUE },
		restoreSpeed = { icon = "brush", color = C.FOREST },
	}
	local PACK_ICON: { [string]: string } = { coinsS = "coins_s", coinsM = "coins_m", coinsL = "coins_l" } -- une image par taille de pack
	local SPECIAL_PASSES: { [string]: boolean } = { vip = true } -- carte mise en valeur (losanges, filet d'or, étincelles)
	local ENTRY_STYLE: { [string]: { icon: string, color: Color3 } } = {
		pack = { icon = "coin", color = C.YELLOW },
		potion = { icon = "flask", color = C.PURPLE },
		alarm = { icon = "bell", color = C.BORDEAUX },
		crates = { icon = "chest", color = C.FOREST },
		dynamite = { icon = "bolt", color = C.ORANGE },
		restore = { icon = "brush", color = C.FOREST },
	}

	-- Bouton d'achat d'une carte : « R$ 499 », « Possédé » ou « Bientôt ». Le prix affiché est celui lu chez Roblox (prix régional possible, tests de prix) ; le prix de la config n'est qu'un
	-- REPLI quand la lecture échoue ou n'est pas encore arrivée.
	local passButtons: { [string]: TextButton } = {}
	local function shownPrice(kind: "pass" | "product", robloxId: number, fallback: number): number
		return PriceCache.get(kind, robloxId) or fallback
	end
	local function buyButton(
		parent: Instance,
		kind: string,
		id: string,
		robloxId: number,
		fallbackPrice: number
	): TextButton
		local available = robloxId > 0
		local priceKind: "pass" | "product" = if kind == "pass" then "pass" else "product"
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -16, 0, 34),
			TextSize = 17,
			TextWrapped = true,
			Text = if available
				then text("shop.buy", shownPrice(priceKind, robloxId, fallbackPrice))
				else text("shop.soon"),
		}, parent)
		BaseUI.skinButton(button, if available then "vert" else "bois")
		-- Le vrai prix arrive en arrière-plan : on met le bouton à jour (sauf s'il est déjà « Possédé »).
		PriceCache.request(priceKind, robloxId, function()
			if player:GetAttribute("Pass_" .. id) ~= true and button.Parent ~= nil then
				button.Text = text("shop.buy", shownPrice(priceKind, robloxId, fallbackPrice))
			end
		end)
		button.Activated:Connect(function()
			if available and player:GetAttribute("Pass_" .. id) ~= true then
				Remotes.get(Remotes.Names.ShopBuy):FireServer(kind, id)
			end
		end)
		return button
	end

	-- Bouton d'achat d'un produit répétable ou de l'offre unique : « R$ 99 », « Possédé » (offre unique prise) ou « Bientôt ».
	local function productButton(parent: Instance, entry: Entry, props: { [string]: any }): TextButton
		props.TextWrapped = true
		props.Text = if entry.productId > 0
			then text("shop.buy", shownPrice("product", entry.productId, entry.priceRobux))
			else text("shop.soon")
		local button = new("TextButton", props, parent)
		BaseUI.skinButton(button, if entry.productId > 0 then "vert" else "bois")
		PriceCache.request("product", entry.productId, function()
			if button.Parent ~= nil and not (entry.oneTime and player:GetAttribute("StarterBought") == true) then
				button.Text = text("shop.buy", shownPrice("product", entry.productId, entry.priceRobux))
			end
		end)
		if entry.oneTime then
			-- Offre unique : une fois prise, le bouton devient « Possédé » (attribut écrit par le serveur).
			local function markOwned()
				if player:GetAttribute("StarterBought") == true then
					button.Text = text("shop.owned")
					BaseUI.skinButton(button, "bois")
				end
			end
			player:GetAttributeChangedSignal("StarterBought"):Connect(markOwned)
			markOwned()
		end
		button.Activated:Connect(function()
			if entry.productId > 0 and not (entry.oneTime and player:GetAttribute("StarterBought") == true) then
				Remotes.get(Remotes.Names.ShopBuy):FireServer(entry.kind, entry.id)
			end
		end)
		return button
	end

	-- ONGLETS : Passes, Pièces, Objets, Caisses. Chaque onglet = un cadre défilant vertical dont le contenu est CENTRÉ (bannière éventuelle, puis une grille de cartes identiques). Un seul visible à la fois.
	local TABS = {
		{ id = "passes", icon = "crown", textKey = "shop.tab.passes" },
		{ id = "coins", icon = "coin", textKey = "shop.tab.coins" },
		{ id = "items", icon = "flask", textKey = "shop.tab.items" },
		{ id = "crates", icon = "chest", textKey = "shop.tab.crates" },
	}
	local tabBar = new("Frame", {
		Name = "Tabs",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(1, -48, 0, 42),
		BackgroundTransparency = 1,
	}, content)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabBar)
	local tabButtons: { [string]: TextButton } = {}
	local tabScrolls: { [string]: ScrollingFrame } = {}
	local tabGrids: { [string]: Frame } = {}
	local selectedTab = "passes"
	local TAB_WIDTH = if Settings.Features.codes then 104 else 128 -- barre de 652 px : quatre onglets, « Codes », « Bug/Idée »
	-- « Codes » (2026-12-22, il quitte le HUD) : pas un onglet, il ferme la Boutique et ouvre la fenêtre des codes (CodeUI).
	if Settings.Features.codes then
		local codes = new("TextButton", {
			Name = "OpenCodes",
			LayoutOrder = #TABS + 1,
			Size = UDim2.fromOffset(TAB_WIDTH, 40),
			TextSize = 17,
			Text = text("code.button"),
		}, tabBar)
		BaseUI.skinButton(codes, "vert")
		BaseUI.insetText(codes, 30)
		local codesIcon = BaseUI.buttonIcon(codes, "ticket", 28)
		codesIcon.AnchorPoint = Vector2.new(0, 0.5)
		codesIcon.Position = UDim2.new(0, 8, 0.5, -3)
		codes.Activated:Connect(function()
			BaseUI.playClick()
			dim.Visible = false
			BaseUI.openPanel("codes")
		end)
	end

	-- « Bug/Idée » (2026-12-23) : bugs ET suggestions (musique, améliorations...). Ouvre la fenêtre d'avis officielle de Roblox ; les messages arrivent dans Creator Hub > Audience > Feedback.
	-- Elle ne marche ni dans Studio ni pour le propriétaire du jeu ; un message par jour et par joueur (limite de Roblox).
	local bug = new("TextButton", {
		Name = "ReportBug",
		LayoutOrder = #TABS + 2,
		Size = UDim2.fromOffset(102, 40),
		TextSize = 15,
		Text = text("bug.button"),
	}, tabBar)
	BaseUI.skinButton(bug, "bleu")
	BaseUI.insetText(bug, 26)
	local bugIcon = BaseUI.buttonIcon(bug, "question", 24)
	bugIcon.AnchorPoint = Vector2.new(0, 0.5)
	bugIcon.Position = UDim2.new(0, 7, 0.5, -3)
	local asking = false
	bug.Activated:Connect(function()
		if asking then
			return
		end
		asking = true
		BaseUI.playClick()
		local ok, problem = pcall(function()
			SocialService:PromptFeedbackSubmissionAsync()
		end)
		if not ok then
			warn("[ShopUI] fenêtre d'avis indisponible : " .. tostring(problem))
			BaseUI.play("error")
		end
		asking = false
	end)

	for index, tab in TABS do
		local button = new("TextButton", {
			Name = "Tab_" .. tab.id,
			LayoutOrder = index,
			Size = UDim2.fromOffset(TAB_WIDTH, 40),
			TextSize = 17,
			Text = text(tab.textKey),
		}, tabBar)
		BaseUI.skinButton(button, "bois")
		BaseUI.insetText(button, 30) -- place de l'icône à gauche, texte centré dans le reste
		local tabIcon = BaseUI.buttonIcon(button, tab.icon, 28)
		tabIcon.AnchorPoint = Vector2.new(0, 0.5)
		tabIcon.Position = UDim2.new(0, 8, 0.5, -3)
		tabButtons[tab.id] = button
		local scroll = new("ScrollingFrame", {
			Name = "Scroll_" .. tab.id,
			Position = UDim2.fromOffset(0, 56),
			Size = UDim2.new(1, 0, 1, -72), -- s'arrête avant le filet doré du bas
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 5,
			ScrollBarImageColor3 = C.OUTLINE,
			Visible = false,
		}, content)
		new("UIListLayout", {
			Padding = UDim.new(0, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, scroll)
		new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 18) }, scroll)
		tabScrolls[tab.id] = scroll
		local grid = new("Frame", {
			Name = "Grid",
			LayoutOrder = 2,
			Size = UDim2.new(1, -40, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, scroll)
		-- Liste qui retourne à la ligne ET centre chaque ligne (une grille laisserait la dernière ligne à gauche).
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Wraps = true,
			Padding = UDim.new(0, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, grid)
		tabGrids[tab.id] = grid
	end

	local function selectTab(id: string)
		selectedTab = id
		for _, tab in TABS do
			local on = tab.id == id
			tabScrolls[tab.id].Visible = on
			BaseUI.skinButton(tabButtons[tab.id], if on then "laiton" else "bois")
		end
	end

	-- Une carte d'article (passe, pack, objet, caisse) : icône centrée, nom, description courte, bouton d'achat en bas. `extra` ajoute des éléments (étiquette, bouton « % »).
	local function itemCard(
		grid: Frame,
		order: number,
		style: { icon: string, color: Color3 },
		special: boolean,
		nameText: string,
		descText: string
	): Frame
		local card = ClassicUI.card(grid, style.color, special)
		card.LayoutOrder = order
		card.Size = UDim2.fromOffset(150, 196)
		if special then
			ClassicUI.rays(card, UDim2.fromScale(0.5, 0.3), 120, C.GOLD_LIGHT, 0.82)
			ClassicUI.sparkle(card, UDim2.fromOffset(18, 24), 18, 0)
			ClassicUI.sparkle(card, UDim2.new(1, -20, 0, 84), 14, 0.6)
		end
		BaseUI.icon(card, style.icon, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(72, 72),
			ZIndex = 5,
		})
		local name = label(card, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 82),
			Size = UDim2.new(1, -10, 0, 24),
			TextSize = 17,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = nameText,
			ZIndex = 5,
		})
		BaseUI.fit(name, 10)
		label(card, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 108),
			Size = UDim2.new(1, -10, 0, 44),
			TextSize = 16, -- 10 px à l'écran sur téléphone (fenêtre réduite) : deux lignes, donc des textes courts
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.5,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = descText,
			ZIndex = 5,
		})
		return card
	end

	-- 1. PASSES.
	for index, pass in Products.Passes do
		local style = PASS_STYLE[pass.id] or { icon = "star", color = C.YELLOW }
		local special = SPECIAL_PASSES[pass.id] == true
		local card = itemCard(tabGrids.passes, index, style, special, text(pass.nameKey), text(pass.descKey))
		ClassicUI.tag(card, pass.badge, if special then nil else C.GOLD_LIGHT)
		passButtons[pass.id] = buyButton(card, "pass", pass.id, pass.gamePassId, pass.priceRobux)
	end

	-- 2. PIÈCES : l'OFFRE DE DÉPART en bannière dorée centrée (elle disparaît une fois prise), puis les packs.
	local starter: Products.CoinPack? = nil
	for _, pack in Products.CoinPacks do
		if pack.oneTime then
			starter = pack
		end
	end
	if starter ~= nil then
		local offer = starter :: Products.CoinPack
		local banner = ClassicUI.card(tabScrolls.coins, C.ORANGE, true)
		banner.Name = "StarterBanner"
		banner.LayoutOrder = 1
		banner.Size = UDim2.new(1, -40, 0, 112)
		ClassicUI.rays(banner, UDim2.new(0, 70, 0.5, 0), 120, C.GOLD_LIGHT, 0.8)
		ClassicUI.sparkle(banner, UDim2.fromOffset(20, 20), 18, 0)
		ClassicUI.sparkle(banner, UDim2.fromOffset(122, 94), 14, 0.6)
		BaseUI.icon(banner, "coin", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0),
			Size = UDim2.fromOffset(84, 84),
			ZIndex = 5,
		})
		local pill = ClassicUI.tag(banner, text("shop.featured"), C.BORDEAUX)
		pill.AnchorPoint = Vector2.new(0, 0)
		pill.Position = UDim2.fromOffset(122, 10)
		pill.Size = UDim2.fromOffset(130, 22)
		pill.TextColor3 = C.WHITE
		local title = label(banner, {
			Position = UDim2.fromOffset(122, 38),
			Size = UDim2.new(1, -310, 0, 30),
			TextSize = 22,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			Text = text(offer.nameKey),
			ZIndex = 5,
		})
		BaseUI.fit(title, 12)
		label(banner, {
			Position = UDim2.fromOffset(122, 70),
			Size = UDim2.new(1, -310, 0, 34),
			TextSize = 14,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.5,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = text("shop.starter.desc", offer.minutes),
			ZIndex = 5,
		})
		productButton(banner, {
			kind = "pack",
			id = offer.id,
			productId = offer.productId,
			priceRobux = offer.priceRobux,
			oneTime = true,
		}, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(150, 60),
			TextSize = 22,
			ZIndex = 5,
		})
		local function hideIfBought()
			banner.Visible = player:GetAttribute("StarterBought") ~= true
		end
		player:GetAttributeChangedSignal("StarterBought"):Connect(hideIfBought)
		hideIfBought()
	end

	-- Packs, objets, potions et caisses : triés par onglet (pièces / objets / caisses).
	local tabEntries: { [string]: { Entry } } = { coins = {}, items = {}, crates = {} }
	for _, pack in Products.CoinPacks do
		if not pack.oneTime then
			table.insert(tabEntries.coins, {
				kind = "pack",
				id = pack.id,
				nameKey = pack.nameKey,
				descKey = "daily.short.minutes",
				descArg = pack.minutes,
				productId = pack.productId,
				priceRobux = pack.priceRobux,
				style = "pack",
			})
		end
	end
	for _, item in Products.Items do
		local entry: Entry = {
			kind = "item",
			id = item.id,
			nameKey = item.nameKey,
			descKey = item.descKey,
			descArg = item.count or 0,
			productId = item.productId,
			priceRobux = item.priceRobux,
			style = item.kind,
			random = item.random,
		}
		table.insert(if item.kind == "crates" then tabEntries.crates else tabEntries.items, entry)
	end
	for _, potion in Products.Potions do
		table.insert(tabEntries.items, {
			kind = "potion",
			id = potion.id,
			nameKey = potion.nameKey,
			descKey = "shop.potion.short",
			descArg = potion.minutes,
			productId = potion.productId,
			priceRobux = potion.priceRobux,
			style = "potion",
		})
	end
	local randomCards: { GuiObject } = {}
	for tabId, entries in tabEntries do
		for index, entry in entries do
			local base = ENTRY_STYLE[entry.style or "pack"] or ENTRY_STYLE.pack
			local style = { icon = PACK_ICON[entry.id] or base.icon, color = base.color }
			local card = itemCard(
				tabGrids[tabId],
				index,
				style,
				false,
				text(entry.nameKey or ""),
				text(entry.descKey or "", entry.descArg or 0)
			)
			if entry.random then
				-- Contenu ALÉATOIRE payant : le bouton « % » ouvre l'écran des caisses, qui montre TOUTES les chances (somme 100 %) avant l'achat.
				local odds = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -6, 0, 6),
					Size = UDim2.fromOffset(40, 28),
					TextSize = 15,
					Text = "%",
					ZIndex = 8,
				}, card)
				BaseUI.skinButton(odds, "laiton")
				odds.Activated:Connect(function()
					dim.Visible = false
					if entry.id == "dynamite" then
						BaseUI.openPanel("dynamite") -- ses chances dépendent de la profondeur (DynamiteUI)
					else
						CrateUI.open()
					end
				end)
				if tabId ~= "crates" then
					table.insert(randomCards, card) -- hors de l'onglet Caisses : la carte seule est masquée dans les régions restreintes
				end
			end
			productButton(card, entry, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -8),
				Size = UDim2.new(1, -16, 0, 34),
				TextSize = 17,
			})
		end
	end

	-- Régions où les objets aléatoires payants sont restreints (PolicyService) : l'onglet des caisses est masqué, une note l'explique ; les caisses gratuites (Fouilles, quêtes) restent.
	local restrictedNote = label(tabScrolls.crates, {
		LayoutOrder = 1,
		Size = UDim2.new(1, -60, 0, 50),
		TextSize = 14,
		TextColor3 = C.SEPIA,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("shop.restricted"),
		Visible = false,
	})
	local function applyPolicy()
		local allowed = player:GetAttribute("PaidRandomRestricted") == false
		tabGrids.crates.Visible = allowed
		for _, card in randomCards do
			card.Visible = allowed
		end
		restrictedNote.Visible = not allowed
		if #tabEntries.crates == 0 then
			tabButtons.crates.Visible = false
		end
	end
	player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(applyPolicy)
	applyPolicy()

	-- Possédé : le bouton du passe devient « Possédé » (attribut écrit par le serveur).
	local function refresh()
		for _, pass in Products.Passes do
			local button = passButtons[pass.id]
			if player:GetAttribute("Pass_" .. pass.id) == true then
				button.Text = text("shop.owned")
				BaseUI.skinButton(button, "bois")
			end
		end
	end
	for _, pass in Products.Passes do
		player:GetAttributeChangedSignal("Pass_" .. pass.id):Connect(refresh)
	end
	refresh()
	selectTab(selectedTab)
	for _, tab in TABS do
		tabButtons[tab.id].Activated:Connect(function()
			selectTab(tab.id)
		end)
	end

	local function open()
		refresh()
		dim.Visible = true
	end
	BaseUI.bindPanel("shop", dim, openButton, open)
	openButton.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
end

return ShopUI
