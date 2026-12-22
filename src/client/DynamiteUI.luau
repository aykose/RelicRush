--!strict

-- Dynamite du Gouffre (2026-12-22), payée en Robux : combien j'en ai, « Faire sauter ici », achat, et TOUTES les chances par profondeur AVANT l'achat
-- (contenu aléatoire payant). Le client n'envoie que l'intention (PitDynamite, ShopBuy) ; le serveur choisit les blocs et le butin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local PitWingUI = require(script.Parent.PitWingUI)
local PriceCache = require(script.Parent.PriceCache)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)

local C = BaseUI.Colors
local new = BaseUI.new

local DynamiteUI = {}

local player = Players.LocalPlayer
local count = 0
local render: (() -> ())? = nil

local product: Products.Item? = nil
for _, item in Products.Items do
	if item.kind == "dynamite" then
		product = item
	end
end

-- Couches que la dynamite peut casser (toutes sauf le Noyau, qui est la dernière).
local layerCount = 0
for _, layer in Pit.Layers do
	if not layer.core then
		layerCount += 1
	end
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function percent(value: number): string
	return string.format("%g", math.floor(value * 100 + 0.5) / 100)
end

local function mayBuy(): boolean
	return product ~= nil and product.productId > 0 and player:GetAttribute("PaidRandomRestricted") == false
end

local function pitOffset(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local marker = Workspace:FindFirstChild("PitOrigin")
	if root == nil or not root:IsA("BasePart") or marker == nil or not marker:IsA("BasePart") then
		return nil
	end
	return root.Position - marker.Position
end

function DynamiteUI.nearPit(): boolean
	local offset = pitOffset()
	return offset ~= nil and Vector2.new(offset.X, offset.Z).Magnitude < 50
end

function DynamiteUI.owned(): number
	return count
end

function DynamiteUI.useful(): boolean
	return count > 0 or mayBuy()
end

-- Appelé par PitUI à chaque état personnel reçu.
function DynamiteUI.update(value: any)
	local fresh = if type(value) == "number" then value else 0
	if fresh ~= count then
		count = fresh
		if render ~= nil then
			render()
		end
	end
end

function DynamiteUI.start()
	local gui = new("ScreenGui", {
		Name = "DynamiteGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = ClassicUI.window(dim, {
		width = 660,
		height = 380,
		title = text("dynamite.caption"),
		icon = "bolt",
	})
	local function label(props: { [string]: any }, parent: Instance?): TextLabel
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or C.TEXT
		return new("TextLabel", props, parent or content)
	end

	-- À gauche : ce qu'elle fait, mon stock, les deux boutons.
	local owned = label({
		Position = UDim2.fromOffset(24, 20),
		Size = UDim2.fromOffset(250, 34),
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = C.GOLD_LIGHT,
	})
	label({
		Position = UDim2.fromOffset(24, 60),
		Size = UDim2.fromOffset(250, 104),
		TextSize = 16,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = text("dynamite.info", Pit.Dynamite.minGangues),
	})
	local useButton = new("TextButton", {
		Name = "Use",
		Position = UDim2.fromOffset(24, 172),
		Size = UDim2.fromOffset(250, 54),
		TextSize = 20,
		Text = text("dynamite.use"),
	}, content)
	local buyButton = new("TextButton", {
		Name = "Buy",
		Position = UDim2.fromOffset(24, 238),
		Size = UDim2.fromOffset(250, 54),
		TextSize = 20,
		Text = "",
	}, content)

	-- À droite : les chances, par profondeur.
	local layerIndex = 1
	local layerLabel = label({
		Position = UDim2.fromOffset(350, 14),
		Size = UDim2.fromOffset(230, 44),
		Font = Enum.Font.GothamBlack,
		TextSize = 19,
	})
	local previous = new("TextButton", {
		Name = "Previous",
		Position = UDim2.fromOffset(300, 14),
		Size = UDim2.fromOffset(46, 44),
		TextSize = 22,
		Text = "<",
	}, content)
	local following = new("TextButton", {
		Name = "Next",
		Position = UDim2.fromOffset(584, 14),
		Size = UDim2.fromOffset(46, 44),
		TextSize = 22,
		Text = ">",
	}, content)
	BaseUI.skinButton(previous, "bronze")
	BaseUI.skinButton(following, "bronze")
	local chanceLabel = label({
		Position = UDim2.fromOffset(300, 62),
		Size = UDim2.fromOffset(330, 22),
		TextSize = 16,
		TextColor3 = C.GOLD_LIGHT,
	})
	label({
		Position = UDim2.fromOffset(300, 84),
		Size = UDim2.fromOffset(330, 20),
		TextSize = 14,
		TextColor3 = C.INK_SOFT,
		Text = text("dynamite.rarity"),
	})
	local rows = new("Frame", {
		Name = "Odds",
		Position = UDim2.fromOffset(300, 106),
		Size = UDim2.fromOffset(330, 124),
		BackgroundTransparency = 1,
	}, content)
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(161, 26),
		CellPadding = UDim2.fromOffset(8, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, rows)
	local mutationLabel = label({
		Position = UDim2.fromOffset(300, 232),
		Size = UDim2.fromOffset(330, 66),
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = C.INK_SOFT,
	})

	local function renderOdds()
		layerLabel.Text = text("dynamite.layer", layerIndex, layerCount)
		local chance, odds = PitRules.gangueOdds(layerIndex)
		chanceLabel.Text = text("dynamite.chance", percent(chance))
		for _, child in rows:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for index, entry in odds do
			local rarity = RelicInfo.getRarity(entry.id)
			if rarity ~= nil then
				local row = new("Frame", { LayoutOrder = index, BackgroundColor3 = rarity.color }, rows)
				new("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
				new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, row)
				local line = label({
					Position = UDim2.fromOffset(6, 0),
					Size = UDim2.new(1, -12, 1, 0),
					Font = Enum.Font.GothamBlack,
					TextSize = 14,
					TextColor3 = C.WHITE,
					TextStrokeColor3 = C.OUTLINE,
					TextStrokeTransparency = 0.1,
					Text = `{text(rarity.nameKey)} {percent(entry.percent)} %`,
				}, row)
				BaseUI.fit(line, 9)
			end
		end
		-- Mutations de l'Aile choisie pour mes Gangues (et de toutes les Ailes), hors événements.
		local wing = PitWingUI.current()
		local parts: { string } = {}
		for _, mutation in Mutations.List do
			if mutation.event == nil and (mutation.wing == nil or mutation.wing == wing) then
				table.insert(parts, `{text(mutation.nameKey)} {percent(mutation.chance)}\u{00A0}%`)
			end
		end
		mutationLabel.Text = text("dynamite.mutations", table.concat(parts, ", "), SecretWing.variantOdds)
	end

	local function renderButtons()
		owned.Text = text("dynamite.owned", count)
		BaseUI.skinButton(useButton, if count > 0 then "bordeaux" else "bois")
		local item = product
		if item == nil then
			return
		end
		if item.productId <= 0 then
			buyButton.Text = text("shop.soon")
		else
			buyButton.Text = text("shop.buy", PriceCache.get("product", item.productId) or item.priceRobux)
		end
		buyButton.Visible = player:GetAttribute("PaidRandomRestricted") == false
		BaseUI.skinButton(buyButton, if item.productId > 0 then "vert" else "bois")
	end
	render = renderButtons
	player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(renderButtons)
	if product ~= nil then
		PriceCache.request("product", product.productId, renderButtons)
	end

	local function step(delta: number)
		layerIndex = (layerIndex - 1 + delta) % layerCount + 1
		renderOdds()
	end
	previous.Activated:Connect(function()
		step(-1)
	end)
	following.Activated:Connect(function()
		step(1)
	end)
	useButton.Activated:Connect(function()
		if count > 0 then
			dim.Visible = false -- on voit l'explosion
			Remotes.get(Remotes.Names.PitDynamite):FireServer()
		end
	end)
	buyButton.Activated:Connect(function()
		if mayBuy() and product ~= nil then
			Remotes.get(Remotes.Names.ShopBuy):FireServer("item", product.id)
		end
	end)

	local function open()
		-- On ouvre sur la profondeur où je suis.
		local offset = pitOffset()
		if offset ~= nil and DynamiteUI.nearPit() then
			local _, y = PitRules.cellAt(offset.X, offset.Y - 4, offset.Z)
			layerIndex = math.clamp(PitRules.layerIndexAt(math.clamp(y, 1, PitRules.depth)), 1, layerCount)
		end
		renderOdds()
		renderButtons()
		dim.Visible = true
	end
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local proxy = new("TextButton", { Name = "DynamiteHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("dynamite", dim, proxy, open)
end

return DynamiteUI
