--!strict

-- Boutique (thème musée) : quatre passes permanents en cartes crème (médaillon, nom, description, bouton), puis les packs de pièces. Tout est AFFICHAGE : la liste vient de
-- Config/Products, la possession de l'attribut « Pass_<id> » écrit par le serveur ; le client envoie seulement ShopBuy (genre + identifiant), le serveur vérifie tout et ouvre lui-même
-- la fenêtre d'achat Roblox. Un article sans identifiant Roblox (0) est montré « Bientôt » et ne peut pas être acheté. Conception 620 x 372, mise à l'échelle de l'écran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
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
	RunService.Heartbeat:Connect(function()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end)

	local openButton = new("TextButton", {
		Name = "ShopButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 158),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		Text = text("ui.shop"),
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
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or C.CREAM
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	label(panel, {
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("shop.caption"),
	})
	label(panel, {
		Position = UDim2.fromOffset(24, 30),
		Size = UDim2.fromOffset(250, 40),
		Font = Enum.Font.Merriweather,
		TextSize = 32,
		Text = text("ui.shop"),
	})
	label(panel, {
		Position = UDim2.fromOffset(250, 24),
		Size = UDim2.fromOffset(280, 40),
		TextSize = 12,
		TextColor3 = C.MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = text("shop.note"),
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

	-- Bouton d'achat d'une carte : « Acheter · R$ 499 », « Possédé » ou « Bientôt ».
	local passButtons: { [string]: TextButton } = {}
	local function buyButton(parent: Instance, kind: string, id: string, price: number, available: boolean): TextButton
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -20, 0, 38),
			Font = Enum.Font.GothamBlack,
			TextSize = 14,
			TextWrapped = true,
			Text = if available then text("shop.buy", price) else text("shop.soon"),
		}, parent)
		BaseUI.skinButton(button, if available then "vert" else "bois")
		button.Activated:Connect(function()
			if available then
				Remotes.get(Remotes.Names.ShopBuy):FireServer(kind, id)
			end
		end)
		return button
	end

	-- Passes : une carte crème par passe (quatre en rangée).
	local cardWidth = 126 -- un peu plus étroit : la 5e carte dépasse à droite et invite à défiler
	local cardGap = 9
	-- Rangée qui défile au doigt (6 passes : elles ne tiennent pas toutes dans la largeur).
	local passRow = new("ScrollingFrame", {
		Position = UDim2.fromOffset(24, 76),
		Size = UDim2.fromOffset(572, 188),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(#Products.Passes * (cardWidth + cardGap) - cardGap + 8, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.BRASS,
	}, panel)
	new(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) },
		passRow
	)
	for index, pass in Products.Passes do
		local card = new("Frame", {
			Position = UDim2.fromOffset((index - 1) * (cardWidth + cardGap), 0),
			Size = UDim2.fromOffset(cardWidth, 176),
			BackgroundColor3 = C.CREAM,
		}, passRow)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
		BaseUI.brass(card, 2)
		local medal = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = C.WOOD,
		}, card)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, medal)
		BaseUI.brass(medal, 2)
		label(medal, {
			Size = UDim2.fromScale(1, 1),
			Font = Enum.Font.GothamBlack,
			TextSize = 16,
			TextColor3 = C.BRASS_LIGHT,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = pass.badge,
		})
		label(card, {
			Position = UDim2.fromOffset(6, 52),
			Size = UDim2.new(1, -12, 0, 22),
			Font = Enum.Font.Merriweather,
			TextSize = 15,
			TextColor3 = C.INK,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = text(pass.nameKey),
		})
		label(card, {
			Position = UDim2.fromOffset(8, 76),
			Size = UDim2.new(1, -16, 0, 50),
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(86, 66, 48),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = text(pass.descKey),
		})
		passButtons[pass.id] = buyButton(card, "pass", pass.id, pass.priceRobux, pass.gamePassId > 0)
	end

	-- Packs de pièces : une ligne par pack.
	label(panel, {
		Position = UDim2.fromOffset(24, 262),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 12,
		TextColor3 = C.BRASS,
		Text = text("shop.packs"),
	})
	local packRow = new("ScrollingFrame", {
		Position = UDim2.fromOffset(24, 282),
		Size = UDim2.fromOffset(572, 84),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset((#Products.CoinPacks + #Products.Potions) * 292 + 4, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.BRASS,
	}, panel)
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
		}
	} =
		{}
	for _, pack in Products.CoinPacks do
		table.insert(entries, {
			kind = "pack",
			id = pack.id,
			nameKey = pack.nameKey,
			descKey = "shop.pack.desc",
			descArg = pack.minutes,
			productId = pack.productId,
			priceRobux = pack.priceRobux,
		})
	end
	for _, potion in Products.Potions do
		table.insert(entries, {
			kind = "potion",
			id = potion.id,
			nameKey = potion.nameKey,
			descKey = "shop.potion.desc",
			descArg = potion.minutes,
			productId = potion.productId,
			priceRobux = potion.priceRobux,
		})
	end
	for index, pack in entries do
		local row = new("Frame", {
			Position = UDim2.fromOffset((index - 1) * 292, 0),
			Size = UDim2.fromOffset(284, 70),
			BackgroundColor3 = Color3.fromRGB(58, 43, 33),
		}, packRow)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
		BaseUI.brass(row, 1.5, C.BRASS_DARK)
		label(row, {
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.fromOffset(150, 24),
			Font = Enum.Font.Merriweather,
			TextSize = 17,
			Text = text(pack.nameKey),
		})
		label(row, {
			Position = UDim2.fromOffset(12, 32),
			Size = UDim2.fromOffset(150, 32),
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextColor3 = C.MUTED,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = text(pack.descKey, pack.descArg),
		})
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(100, 46),
			Font = Enum.Font.GothamBlack,
			TextSize = 14,
			TextWrapped = true,
			Text = if pack.productId > 0 then text("shop.buy", pack.priceRobux) else text("shop.soon"),
		}, row)
		BaseUI.skinButton(button, if pack.productId > 0 then "vert" else "bois")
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
