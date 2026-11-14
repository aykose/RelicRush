--!strict

-- Boutique (thème musée) : quatre passes permanents en cartes crème (médaillon, nom, description, bouton), puis les packs de pièces. Tout est AFFICHAGE : la liste vient de
-- Config/Products, la possession de l'attribut « Pass_<id> » écrit par le serveur ; le client envoie seulement ShopBuy (genre + identifiant), le serveur vérifie tout et ouvre lui-même
-- la fenêtre d'achat Roblox. Un article sans identifiant Roblox (0) est montré « Bientôt » et ne peut pas être acheté. Conception 620 x 372, mise à l'échelle de l'écran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PriceCache = require(script.Parent.PriceCache)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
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
		Font = Enum.Font.GothamBold,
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
	local panel, content, closeButton = BaseUI.window(dim, {
		width = 620,
		height = 372,
		title = text("ui.shop"),
		icon = "bag",
		color = C.BORDEAUX,
	})
	_ = panel

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or C.TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- Image et couleur de chaque article (l'image parle avant le texte).
	local PASS_STYLE: { [string]: { icon: string, color: Color3 } } = {
		income2 = { icon = "coin", color = C.YELLOW },
		slots6 = { icon = "frame", color = C.BLUE },
		offline8 = { icon = "star", color = C.ORANGE },
		vip = { icon = "crown", color = C.BORDEAUX },
		speed20 = { icon = "bolt", color = C.FOREST },
		vaults3 = { icon = "chest", color = C.PURPLE },
		digsPlus = { icon = "clover", color = C.ORANGE },
	}
	local ENTRY_STYLE: { [string]: { icon: string, color: Color3 } } = {
		pack = { icon = "coin", color = C.YELLOW },
		potion = { icon = "flask", color = C.PURPLE },
		tickets = { icon = "ticket", color = C.BLUE },
		alarm = { icon = "bell", color = C.BORDEAUX },
		crates = { icon = "chest", color = C.FOREST },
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
			Size = UDim2.new(1, -16, 0, 32),
			TextSize = 16,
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

	-- Cartes de couleur : fond en dégradé, grosse icône, nom, petite description sur cartouche crème, bouton vert.
	local function tint(frame: GuiObject, color: Color3)
		frame.BackgroundColor3 = C.WHITE
		new("UIGradient", { Color = ColorSequence.new(color:Lerp(C.WHITE, 0.35), color), Rotation = 90 }, frame)
	end

	-- Défilement VERTICAL de toute la boutique (on descend pour voir le reste) : l'OFFRE DE DÉPART tout en haut (mise en avant), puis les passes, puis les packs et objets.
	local scroll = new("ScrollingFrame", {
		Name = "Scroll",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.OUTLINE,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 16),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 12),
	}, scroll)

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

	-- 1. OFFRE DE DÉPART : grande bannière dorée, la première chose qu'on voit. Elle disparaît une fois l'offre prise.
	local starter: Products.CoinPack? = nil
	for _, pack in Products.CoinPacks do
		if pack.oneTime then
			starter = pack
		end
	end
	if starter ~= nil then
		local offer = starter :: Products.CoinPack
		local banner = new("Frame", {
			Name = "StarterBanner",
			LayoutOrder = 1,
			Size = UDim2.new(1, -6, 0, 112),
		}, scroll)
		tint(banner, C.ORANGE)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, banner)
		new("UIStroke", { Color = C.GOLD_LIGHT, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
		BaseUI.icon(banner, "coin", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Size = UDim2.fromOffset(84, 84),
		})
		BaseUI.pill(banner, {
			Position = UDim2.fromOffset(110, 8),
			Size = UDim2.fromOffset(120, 22),
			TextSize = 13,
		}, C.BORDEAUX, text("shop.featured"))
		local title = label(banner, {
			Position = UDim2.fromOffset(110, 34),
			Size = UDim2.new(1, -290, 0, 30),
			TextSize = 22,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			Text = text(offer.nameKey),
		})
		BaseUI.fit(title, 12)
		label(banner, {
			Position = UDim2.fromOffset(110, 66),
			Size = UDim2.new(1, -290, 0, 38),
			TextSize = 14,
			TextColor3 = C.INK,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = text("shop.starter.desc", offer.minutes),
		})
		productButton(banner, {
			kind = "pack",
			id = offer.id,
			productId = offer.productId,
			priceRobux = offer.priceRobux,
			oneTime = true,
		}, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(150, 60),
			TextSize = 20,
		})
		local function hideIfBought()
			banner.Visible = player:GetAttribute("StarterBought") ~= true
		end
		player:GetAttributeChangedSignal("StarterBought"):Connect(hideIfBought)
		hideIfBought()
	end

	-- 2. Passes : une carte par passe (la rangée défile au doigt).
	label(scroll, {
		LayoutOrder = 2,
		Size = UDim2.new(1, -6, 0, 18),
		TextSize = 15,
		TextColor3 = C.SEPIA,
		Text = text("shop.passes"),
	})
	-- Passes : une grille qui retourne à la ligne (jamais de défilement sur le côté).
	local passGrid = new("Frame", {
		LayoutOrder = 3,
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, scroll)
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(136, 176),
		CellPadding = UDim2.fromOffset(9, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, passGrid)
	for index, pass in Products.Passes do
		local style = PASS_STYLE[pass.id] or { icon = "star", color = C.YELLOW }
		local card = new("Frame", { LayoutOrder = index }, passGrid)
		tint(card, style.color)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
		BaseUI.brass(card, 1.5)
		BaseUI.icon(card, style.icon, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 14),
			Size = UDim2.fromOffset(78, 78),
		})
		BaseUI.pill(card, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 6),
			Size = UDim2.fromOffset(40, 20),
			TextSize = 13,
		}, C.BRASS_LIGHT, pass.badge).TextColor3 =
			C.INK -- pastille or à texte encre (l'ancienne, sombre sur sombre, se lisait mal)
		local passName = label(card, {
			Position = UDim2.fromOffset(4, 100),
			Size = UDim2.new(1, -8, 0, 24),
			TextSize = 17,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = text(pass.nameKey),
		})
		-- Le nom rétrécit pour tenir sur une ligne (« Conservateur Plus » était coupé) sans dépasser 17.
		BaseUI.fit(passName, 10)
		passButtons[pass.id] = buyButton(card, "pass", pass.id, pass.gamePassId, pass.priceRobux)
	end

	-- 3. Packs, tickets, potions et caisses : TRIÉS PAR TYPE, chaque type dans sa section (titre, puis une ligne par article : icône, nom, description, bouton), bien séparés.
	local sections: { { titleKey: string, entries: { Entry }, random: boolean } } = {
		{ titleKey = "shop.sec.coins", entries = {}, random = false },
		{ titleKey = "shop.sec.tickets", entries = {}, random = false },
		{ titleKey = "shop.sec.potions", entries = {}, random = false },
		{ titleKey = "shop.sec.crates", entries = {}, random = true },
	}
	for _, pack in Products.CoinPacks do
		if not pack.oneTime then
			table.insert(sections[1].entries, {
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
		table.insert(if item.kind == "crates" then sections[4].entries else sections[2].entries, entry)
	end
	for _, potion in Products.Potions do
		table.insert(sections[3].entries, {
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
	local randomParts: { GuiObject } = {} -- titre, espace et grille des sections à contenu aléatoire payant (masquées si PolicyService le demande)
	for sectionIndex, section in sections do
		if #section.entries > 0 then
			local base = 10 + (sectionIndex - 1) * 3
			local spacer =
				new("Frame", { LayoutOrder = base, Size = UDim2.new(1, -6, 0, 12), BackgroundTransparency = 1 }, scroll)
			local title = label(scroll, {
				LayoutOrder = base + 1,
				Size = UDim2.new(1, -6, 0, 22),
				TextSize = 16,
				TextColor3 = C.SEPIA,
				Text = text(section.titleKey),
			})
			local grid = new("Frame", {
				LayoutOrder = base + 2,
				Size = UDim2.new(1, -6, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
			}, scroll)
			new("UIGridLayout", {
				CellSize = UDim2.new(1, -4, 0, 72), -- une colonne : les noms longs (« 5 tickets de fouille ») tiennent sur une ligne
				CellPadding = UDim2.fromOffset(8, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}, grid)
			if section.random then
				table.insert(randomParts, spacer)
				table.insert(randomParts, title)
				table.insert(randomParts, grid)
			end
			for index, entry in section.entries do
				local style = ENTRY_STYLE[entry.style or "pack"] or ENTRY_STYLE.pack
				local row = new("Frame", { LayoutOrder = index }, grid)
				tint(row, style.color)
				new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
				BaseUI.brass(row, 1.5)
				BaseUI.icon(row, style.icon, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 8, 0.5, 0),
					Size = UDim2.fromOffset(48, 48),
				})
				local packName = label(row, {
					Position = UDim2.fromOffset(64, 8),
					Size = UDim2.new(1, -240, 0, 24),
					TextSize = 17,
					TextColor3 = C.WHITE,
					TextStrokeColor3 = C.OUTLINE,
					TextStrokeTransparency = 0.2,
					Text = text(entry.nameKey or ""),
				})
				BaseUI.fit(packName, 10)
				label(row, {
					Position = UDim2.fromOffset(64, 34),
					Size = UDim2.new(1, -240, 0, 34),
					TextSize = 12,
					TextColor3 = C.INK,
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					Text = text(entry.descKey or "", entry.descArg or 0),
				})
				productButton(row, entry, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(92, 44),
					TextSize = 15,
				})
				if entry.random then
					-- Contenu ALÉATOIRE payant : le bouton « % » ouvre l'écran des caisses, qui montre TOUTES les chances (somme 100 %) avant l'achat.
					local odds = new("TextButton", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -108, 0.5, 0),
						Size = UDim2.fromOffset(44, 44),
						TextSize = 15,
						Text = "%",
					}, row)
					BaseUI.skinButton(odds, "laiton")
					odds.Activated:Connect(function()
						dim.Visible = false
						CrateUI.open()
					end)
				end
			end
		end
	end
	-- Régions où les objets aléatoires payants sont restreints (PolicyService) : la section des caisses est masquée, une note l'explique ; les caisses gratuites (Fouilles, quêtes) restent.
	local restrictedNote = label(scroll, {
		LayoutOrder = 100,
		Size = UDim2.new(1, -6, 0, 34),
		TextSize = 13,
		TextColor3 = C.SEPIA,
		TextWrapped = true,
		Text = text("shop.restricted"),
		Visible = false,
	})
	local function applyPolicy()
		local allowed = player:GetAttribute("PaidRandomRestricted") == false
		for _, part in randomParts do
			part.Visible = allowed
		end
		restrictedNote.Visible = not allowed and #randomParts > 0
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
