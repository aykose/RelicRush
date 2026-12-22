--!strict

-- Écran du Marché (refonte 2026-12-19, section 9). Affichage seulement : la liste vient du serveur (MarketState), mes reliques sont lues sur les
-- attributs des socles de mon musée (comme MyRelicsUI). Le client n'envoie que des intentions (MarketList, MarketCancel, MarketBuy) ;
-- le serveur revalide tout. Mobile d'abord : deux onglets, de grosses lignes, un champ de prix avec la fourchette permise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local TradeRules = require(ReplicatedStorage.Shared.TradeRules)

local C = BaseUI.Colors
local new = BaseUI.new

local MarketUI = {}

local player = Players.LocalPlayer

local CONFIRM_SECONDS = 3 -- le bouton « Confirmer » redevient « Acheter » après ce délai

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, parent)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

local function describe(itemId: string, mutationId: string?): (string, Color3)
	local item = RelicInfo.getItem(itemId)
	local rarity = RelicInfo.getItemRarity(itemId)
	local name = if item ~= nil then text(item.nameKey) else "?"
	if mutationId ~= nil then
		local mutation = RelicInfo.getMutation(mutationId)
		if mutation ~= nil then
			name = text(mutation.nameKey) .. " " .. name
		end
	end
	return name, if rarity ~= nil then BaseUI.readable(rarity.color) else C.TEXT
end

local function reference(itemId: string, mutationId: string?): number?
	local price = RelicInfo.getPrice(itemId)
	if price == nil then
		return nil
	end
	local mutation = if mutationId ~= nil then RelicInfo.getMutation(mutationId) else nil
	return TradeRules.referenceValue(price, if mutation ~= nil then mutation.multiplier else nil)
end

type Mine = { slot: number, itemId: string, mutationId: string?, entryId: string? } -- entryId : relique de la Réserve (2026-12-22)

-- Mes reliques, lues sur les socles de mon musée (sans les reliques exigées par la prochaine Renommée : elles ne se vendent pas).
local function myRelics(): { Mine }
	local list: { Mine } = {}
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return list
	end
	local rebirths = tonumber(player:GetAttribute("Rebirths")) or 0
	for _, pedestal in museums:GetDescendants() do
		local slot = pedestal:GetAttribute("Slot")
		local itemId = pedestal:GetAttribute("ItemId")
		if
			type(slot) == "number"
			and type(itemId) == "string"
			and pedestal:GetAttribute("OwnerUserId") == player.UserId
			and pedestal:GetAttribute("Stolen") ~= true
			and not RebirthRules.isRequiredItem(itemId, rebirths)
			and not RelicInfo.isUnique(itemId)
		then
			local mutationId = pedestal:GetAttribute("MutationId")
			table.insert(
				list,
				{ slot = slot, itemId = itemId, mutationId = if type(mutationId) == "string" then mutationId else nil }
			)
		end
	end
	-- La Réserve aussi (2026-12-22 : « la réserve pourrait servir de stockage pour les ventes entre joueurs ») ; ses reliques ne sont jamais exigées.
	for _, entry in ReserveRules.decode(player:GetAttribute("ReserveItems")) do
		if entry.id ~= nil and not RelicInfo.isUnique(entry.item) then
			table.insert(list, { slot = 0, itemId = entry.item, mutationId = entry.mutation, entryId = entry.id })
		end
	end
	table.sort(list, function(a: Mine, b: Mine)
		return (reference(a.itemId, a.mutationId) or 0) > (reference(b.itemId, b.mutationId) or 0)
	end)
	return list
end

function MarketUI.start()
	if not Settings.Features.market then
		return
	end
	local gui = new("ScreenGui", {
		Name = "MarketGui",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local listRemote = Remotes.get(Remotes.Names.MarketList)
	local cancelRemote = Remotes.get(Remotes.Names.MarketCancel)
	local buyRemote = Remotes.get(Remotes.Names.MarketBuy)

	-- Audit de style (2026-12-20) : bouton et fenêtre du kit, comme Maison / Inviter et les autres fenêtres.
	-- Pile en bas à gauche : Maison, Inviter, cadeau, (Échange), Marché.
	local slot = if Settings.Features.trade then 4 else 3
	local openHolder = new("Frame", {
		Name = "MarketHolder",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
	}, gui)
	local openScale = new("UIScale", {}, openHolder)
	local function fitOpen()
		openScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		openHolder.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom() - 52 * slot * openScale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitOpen)
	BaseUI.onPreferredInputChanged(fitOpen)
	fitOpen()
	local open = new("TextButton", {
		Name = "Market",
		Size = UDim2.fromScale(1, 1),
		TextSize = 18,
		Text = text("market.button"),
	}, openHolder)
	BaseUI.skinButton(open, "orange")
	BaseUI.buttonIcon(open, "coins_m", 26, -75 + 22)
	BaseUI.insetText(open, 36)

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, window, close = BaseUI.window(dim, {
		width = 600,
		height = 480,
		title = text("market.button"),
		icon = "coins_m",
		color = C.ORANGE,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, window)

	-- Haut : deux onglets (la croix est celle de la fenêtre du kit).
	local tabs = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, window)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		HorizontalFlex = Enum.UIFlexAlignment.Fill,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabs)
	local function tabButton(label: string, order: number, name: string): TextButton
		local b = new("TextButton", {
			Name = name,
			Size = UDim2.fromScale(0.5, 1),
			TextSize = 20,
			Text = label,
			LayoutOrder = order,
		}, tabs)
		BaseUI.skinButton(b, "bleu")
		return b
	end
	local buyTab = tabButton(text("market.tab.buy"), 1, "BuyTab")
	local sellTab = tabButton(text("market.tab.sell"), 2, "SellTab")
	local body = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 1, -56),
		BackgroundColor3 = C.PARCH_DARK,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, window)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, body)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 14),
	}, body)

	local listings: { any } = {}
	local tab = "buy"
	local selected: Mine? = nil
	-- Achat en deux touchers : la liste se retrie toute seule, un seul toucher pouvait acheter la mauvaise relique.
	local armedId: string? = nil
	local armedAt = -math.huge

	local function clearBody()
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function label(parent: Instance, value: string, color: Color3, order: number, height: number?): TextLabel
		return new("TextLabel", {
			Size = UDim2.new(1, 0, 0, height or 36),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = color,
			TextScaled = true,
			Text = value,
			LayoutOrder = order,
		}, parent)
	end

	-- Une ligne : nom de la relique (couleur de rareté), sous-titre, bouton à droite.
	local function row(
		order: number,
		name: string,
		color: Color3,
		sub: string,
		action: string?,
		actionKind: string?
	): TextButton?
		local frame = new("Frame", {
			Size = UDim2.new(1, 0, 0, 60),
			BackgroundColor3 = C.PARCH_LIGHT,
			LayoutOrder = order,
		}, body)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
		new("UIStroke", { Color = color, Thickness = 2 }, frame)
		new("TextLabel", {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(0.62, -10, 0, 30),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextColor3 = color,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = name,
		}, frame)
		new("TextLabel", {
			Position = UDim2.fromOffset(10, 34),
			Size = UDim2.new(0.62, -10, 0, 20),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextColor3 = C.INK_SOFT,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = sub,
		}, frame)
		if action == nil then
			return nil
		end
		local b = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.new(0.36, 0, 0, 44),
			TextSize = 18,
			Text = action,
		}, frame)
		BaseUI.skinButton(b, actionKind or "vert")
		return b
	end

	local render: () -> ()

	local function renderBuy()
		if #listings == 0 then
			label(body, text("market.empty"), C.INK_SOFT, 1, 40)
			return
		end
		for index, listing in listings do
			local name, color = describe(listing.itemId, listing.mutationId)
			local mine = listing.sellerUserId == player.UserId
			local armed = armedId == listing.id and os.clock() - armedAt <= CONFIRM_SECONDS
			local b = row(
				index,
				name,
				color,
				text("market.by", tostring(listing.seller)) .. "  ·  " .. Format.number(listing.price),
				if mine
					then text("market.remove")
					elseif armed then text("market.confirm", Format.number(listing.price))
					else text("market.buy", Format.number(listing.price)),
				if mine then "velours" elseif armed then "orange" else "vert"
			)
			if b ~= nil then
				b.Activated:Connect(function()
					BaseUI.playClick()
					if mine then
						cancelRemote:FireServer(listing.id)
					elseif armedId == listing.id and os.clock() - armedAt <= CONFIRM_SECONDS then
						armedId = nil
						buyRemote:FireServer(listing.id)
						render()
					else
						local at = os.clock()
						armedId, armedAt = listing.id, at
						render()
						task.delay(CONFIRM_SECONDS, function()
							if armedAt == at and armedId ~= nil then
								armedId = nil
								if dim.Visible and tab == "buy" then
									render()
								end
							end
						end)
					end
				end)
			end
		end
	end

	local function renderSell()
		local current = selected
		if current ~= nil then
			-- Formulaire de prix : fourchette permise, ce que reçoit le vendeur, bouton de mise en vente.
			local name, color = describe(current.itemId, current.mutationId)
			local ref = reference(current.itemId, current.mutationId) or 0
			local low, high = TradeRules.priceBand(ref)
			label(body, name, color, 1, 40)
			label(body, text("market.price", Format.number(low), Format.number(high)), C.SEPIA, 2, 28)
			local box = new("TextBox", {
				Size = UDim2.new(1, 0, 0, 52),
				BackgroundColor3 = C.PARCH_LIGHT,
				Font = Enum.Font.GothamBlack,
				TextColor3 = C.GOLD_LIGHT,
				TextScaled = true,
				ClearTextOnFocus = false,
				Text = tostring(ref),
				LayoutOrder = 3,
			}, body)
			corner(box)
			local tax =
				label(body, text("market.tax", Format.number(TradeRules.sellerProceeds(ref))), C.INK_SOFT, 4, 26)
			local function price(): number
				return math.floor(tonumber((string.gsub(box.Text, "%D", ""))) or 0)
			end
			box:GetPropertyChangedSignal("Text"):Connect(function()
				tax.Text = text("market.tax", Format.number(TradeRules.sellerProceeds(price())))
			end)
			local listButton = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 54),
				TextSize = 22,
				Text = text("market.list"),
				LayoutOrder = 5,
			}, body)
			BaseUI.skinButton(listButton, "vert")
			listButton.Activated:Connect(function()
				BaseUI.playClick()
				listRemote:FireServer(current.entryId or current.slot, price())
				selected = nil
				render()
			end)
			local back = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 44),
				TextSize = 18,
				Text = text("trade.cancel"),
				LayoutOrder = 6,
			}, body)
			BaseUI.skinButton(back, "bleu")
			back.Activated:Connect(function()
				BaseUI.playClick()
				selected = nil
				render()
			end)
			return
		end
		label(body, text("market.pick"), C.SEPIA, 0, 30)
		for index, mine in myRelics() do
			local name, color = describe(mine.itemId, mine.mutationId)
			local b = row(
				index,
				if mine.entryId ~= nil then name .. " · " .. text("ui.reserve") else name,
				color,
				Format.number(reference(mine.itemId, mine.mutationId) or 0),
				text("market.tab.sell"),
				"bordeaux"
			)
			if b ~= nil then
				b.Activated:Connect(function()
					BaseUI.playClick()
					selected = mine
					render()
				end)
			end
		end
	end

	render = function()
		clearBody()
		BaseUI.skinButton(buyTab, if tab == "buy" then "bordeaux" else "bleu")
		BaseUI.skinButton(sellTab, if tab == "sell" then "bordeaux" else "bleu")
		if tab == "buy" then
			renderBuy()
		else
			renderSell()
		end
	end

	buyTab.Activated:Connect(function()
		BaseUI.playClick()
		tab = "buy"
		selected = nil
		render()
	end)
	sellTab.Activated:Connect(function()
		BaseUI.playClick()
		tab = "sell"
		render()
	end)
	close.Activated:Connect(function()
		BaseUI.playClick()
		dim.Visible = false
	end)
	open.Activated:Connect(function()
		BaseUI.playClick()
		dim.Visible = not dim.Visible
		if dim.Visible then
			Remotes.get(Remotes.Names.MarketRequest):FireServer()
			render()
		end
	end)

	Remotes.get(Remotes.Names.MarketState).OnClientEvent:Connect(function(list: any)
		if type(list) ~= "table" then
			return
		end
		listings = list
		if dim.Visible and (tab == "buy" or selected == nil) then
			render()
		end
	end)
end

return MarketUI
