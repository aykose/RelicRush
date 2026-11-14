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

local C = BaseUI.Colors
local new = BaseUI.new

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
	}
	local ENTRY_STYLE: { [string]: { icon: string, color: Color3 } } = {
		pack = { icon = "coin", color = C.YELLOW },
		potion = { icon = "flask", color = C.PURPLE },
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

	-- Passes : une carte par passe (la rangée défile au doigt).
	local cardWidth = 136
	local cardGap = 9
	local passRow = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.fromOffset(588, 192),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(#Products.Passes * (cardWidth + cardGap) - cardGap + 12, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.OUTLINE,
	}, content)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) },
		passRow
	)
	for index, pass in Products.Passes do
		local style = PASS_STYLE[pass.id] or { icon = "star", color = C.YELLOW }
		local card = new("Frame", {
			Position = UDim2.fromOffset((index - 1) * (cardWidth + cardGap), 0),
			Size = UDim2.fromOffset(cardWidth, 176),
		}, passRow)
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

	-- Packs de pièces et potions : une ligne par article (icône, nom, durée, bouton).
	label(content, {
		Position = UDim2.fromOffset(20, 204),
		Size = UDim2.fromOffset(300, 18),
		TextSize = 15,
		TextColor3 = C.SEPIA,
		Text = text("shop.packs"),
	})
	local packRow = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 226),
		Size = UDim2.fromOffset(588, 84),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset((#Products.CoinPacks + #Products.Potions) * 292 + 4, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.OUTLINE,
	}, content)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) },
		packRow
	)
	-- Entrées de la rangée : packs de pièces puis potions de chance de serveur (même carte).
	local entries: {
		{
			kind: string,
			id: string,
			nameKey: string,
			descKey: string,
			descArg: number,
			productId: number,
			priceRobux: number,
			oneTime: boolean?,
		}
	} =
		{}
	for _, pack in Products.CoinPacks do
		table.insert(entries, {
			kind = "pack",
			id = pack.id,
			nameKey = pack.nameKey,
			descKey = if pack.oneTime then "shop.starter.desc" else "daily.short.minutes",
			descArg = pack.minutes,
			productId = pack.productId,
			priceRobux = pack.priceRobux,
			oneTime = pack.oneTime,
		})
	end
	for _, potion in Products.Potions do
		table.insert(entries, {
			kind = "potion",
			id = potion.id,
			nameKey = potion.nameKey,
			descKey = "shop.potion.short",
			descArg = potion.minutes,
			productId = potion.productId,
			priceRobux = potion.priceRobux,
		})
	end
	for index, pack in entries do
		local style = ENTRY_STYLE[pack.kind] or ENTRY_STYLE.pack
		local row = new("Frame", {
			Position = UDim2.fromOffset((index - 1) * 292, 0),
			Size = UDim2.fromOffset(284, 72),
		}, packRow)
		tint(row, style.color)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
		BaseUI.brass(row, 1.5)
		BaseUI.icon(row, style.icon, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(48, 48),
		})
		local packName = label(row, {
			Position = UDim2.fromOffset(64, 10),
			Size = UDim2.fromOffset(112, 24),
			TextSize = 17,
			TextColor3 = C.WHITE,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.2,
			Text = text(pack.nameKey),
		})
		BaseUI.fit(packName, 10)
		label(row, {
			Position = UDim2.fromOffset(64, 36),
			Size = UDim2.fromOffset(112, 28),
			TextSize = 13,
			TextColor3 = C.INK,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = text(pack.descKey, pack.descArg),
		})
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(92, 44),
			TextSize = 15,
			TextWrapped = true,
			Text = if pack.productId > 0
				then text("shop.buy", shownPrice("product", pack.productId, pack.priceRobux))
				else text("shop.soon"),
		}, row)
		BaseUI.skinButton(button, if pack.productId > 0 then "vert" else "bois")
		PriceCache.request("product", pack.productId, function()
			if button.Parent ~= nil and not (pack.oneTime and player:GetAttribute("StarterBought") == true) then
				button.Text = text("shop.buy", shownPrice("product", pack.productId, pack.priceRobux))
			end
		end)
		if pack.oneTime then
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
			if pack.productId > 0 then
				Remotes.get(Remotes.Names.ShopBuy):FireServer(pack.kind, pack.id)
			end
		end)
	end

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
