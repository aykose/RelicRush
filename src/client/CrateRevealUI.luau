--!strict

-- Écran de RÉVÉLATION d'une relique sortie d'une caisse (thème musée) : fond sombre, rayons qui tournent lentement derrière la relique (couleur de sa rareté), pastille « Nouvelle
-- acquisition », cartel au nom, statut (exposée ou en attente de vitrine) et revenu, puis « OK » et, s'il reste des caisses, « Ouvrir N ». Le SERVEUR a déjà tiré et posé la relique :
-- ce module ne fait que MONTRER ce qu'il a envoyé. Conception 380 x 380, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = BaseUI.Colors
local new = BaseUI.new

local CrateRevealUI = {}

export type Reveal = {
	name: string,
	color: Color3, -- couleur lisible de la rareté
	rarityName: string,
	order: number,
	income: number,
	placed: boolean,
}

local player = Players.LocalPlayer
local current: ScreenGui? = nil

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function CrateRevealUI.close()
	if current ~= nil then
		current:Destroy()
		current = nil
	end
end

function CrateRevealUI.show(crateId: string, reveal: Reveal)
	CrateRevealUI.close()
	local accent = reveal.color
	local crateName = ""
	for _, crate in Crates.List do
		if crate.id == crateId then
			crateName = text(crate.nameKey)
		end
	end
	local gui = new("ScreenGui", {
		Name = "CrateRevealGui",
		ResetOnSpawn = false,
		DisplayOrder = 21,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		IgnoreGuiInset = true,
	}, player:WaitForChild("PlayerGui"))
	current = gui
	new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(24, 17, 12),
		BackgroundTransparency = 0.04,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	-- Rideaux de velours de part et d'autre (vernissage) : bandes bordeaux alternées, galon d'or en haut.
	for _, side in { 0, 1 } do
		local curtain = new("Frame", {
			AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.fromScale(side, 0),
			Size = UDim2.fromScale(0.18, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
		}, gui)
		for stripe = 0, 7 do
			new("Frame", {
				Position = UDim2.fromScale(stripe / 8, 0),
				Size = UDim2.fromScale(1 / 8, 1),
				BackgroundColor3 = if stripe % 2 == 0 then C.BORDEAUX else Color3.fromRGB(58, 18, 28),
				BorderSizePixel = 0,
			}, curtain)
		end
		new("Frame", {
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = C.BRASS,
			BorderSizePixel = 0,
		}, curtain)
	end

	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 380),
		BackgroundTransparency = 1,
	}, gui)
	local fitScale = new("UIScale", {}, root)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.96 / 380, size.Y * 0.96 / 380), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- Rayons : des faisceaux fins qui se croisent au centre de la relique et tournent très lentement (leur transparence dépend de la rareté).
	local rays = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(190, 100),
		Size = UDim2.fromOffset(1600, 1600),
		BackgroundTransparency = 1,
	}, root)
	local strength = if reveal.order >= 4 then 0.8 else 0.9
	for index = 1, 12 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if index % 2 == 0 then 44 else 24, 1600),
			Rotation = index * 15,
			BackgroundColor3 = accent,
			BackgroundTransparency = strength,
			BorderSizePixel = 0,
		}, rays)
	end
	TweenService
		:Create(rays, TweenInfo.new(60, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
		:Play()

	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(1, -20, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Merriweather,
		TextSize = 12,
		TextColor3 = C.BRASS_LIGHT,
		Text = string.upper(text("reveal.header", crateName)),
	}, root)

	-- La relique : un grand losange de la couleur de la rareté sur un halo.
	for _, halo in { { 190, 0.86 }, { 130, 0.72 } } do
		local disc = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(190, 100),
			Size = UDim2.fromOffset(halo[1], halo[1]),
			BackgroundColor3 = accent,
			BackgroundTransparency = halo[2],
			BorderSizePixel = 0,
		}, root)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	end
	local gem = BaseUI.gem(root, 120, UDim2.fromOffset(190, 100), Vector2.new(0.5, 0.5), accent)
	local gemScale = new("UIScale", { Scale = 0.2 }, gem)
	TweenService:Create(gemScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()

	local tag = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 172),
		Size = UDim2.fromOffset(190, 22),
		BackgroundColor3 = accent,
		Font = Enum.Font.Merriweather,
		TextSize = 11,
		TextColor3 = C.INK,
		Text = string.upper(text("reveal.new")),
	}, root)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, tag)

	-- Cartel : nom, rareté, puis deux colonnes STATUT / REVENU.
	local card = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 200),
		Size = UDim2.fromOffset(340, 118),
	}, root)
	BaseUI.parchment(card)
	local function label(props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center
		return new("TextLabel", props, card)
	end
	label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 32),
		Font = Enum.Font.Merriweather,
		TextSize = 22,
		TextColor3 = C.INK,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = reveal.name,
	})
	BaseUI.pill(card, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(170, 38),
		Size = UDim2.fromOffset(150, 20),
		TextSize = 12,
		TextColor3 = if accent.R * 0.299 + accent.G * 0.587 + accent.B * 0.114 > 0.6 then C.INK else C.PARCH_LIGHT,
	}, accent, reveal.rarityName)
	new("Frame", {
		Position = UDim2.fromOffset(14, 64),
		Size = UDim2.new(1, -28, 0, 2),
		BackgroundColor3 = C.BRASS,
		BorderSizePixel = 0,
	}, card)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(2, 38),
		BackgroundColor3 = C.BRASS,
		BorderSizePixel = 0,
	}, card)
	for column = 0, 1 do
		local caption = label({
			Position = UDim2.new(column * 0.5, 0, 0, 70),
			Size = UDim2.new(0.5, 0, 0, 16),
			Font = Enum.Font.Merriweather,
			TextSize = 10,
			TextColor3 = C.SEPIA,
			Text = string.upper(text(if column == 0 then "reveal.status" else "ui.incomeLabel")),
		})
		caption.Name = "Caption" .. column
		label({
			Position = UDim2.new(column * 0.5, 0, 0, 86),
			Size = UDim2.new(0.5, 0, 0, 28),
			Font = Enum.Font.Merriweather,
			TextSize = if column == 0 then 20 else 24,
			TextColor3 = if column == 0 then C.INK else C.FOREST,
			Text = if column == 0
				then text(if reveal.placed then "reveal.placed" else "reveal.waiting")
				else "+" .. text("ui.perSecond", Format.number(reveal.income)),
		})
	end

	-- Boutons : OK (vert) et, s'il reste des caisses, « Ouvrir N » (laiton).
	local stock = player:GetAttribute("Crate_" .. crateId)
	stock = if type(stock) == "number" then stock else 0
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 328),
		Size = UDim2.fromOffset(340, 48),
		BackgroundTransparency = 1,
	}, root)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)
	local ok = new("TextButton", {
		LayoutOrder = 1,
		Size = UDim2.new(if stock >= 1 then 0.45 else 1, -4, 1, 0),
		Font = Enum.Font.Merriweather,
		TextSize = 20,
		Text = text("ui.ok"),
	}, bar)
	BaseUI.skinButton(ok, "vert")
	ok.Activated:Connect(CrateRevealUI.close)
	if stock >= 1 then
		local count = math.min(Crates.Rewards.maxBatchOpen, stock)
		local again = new("TextButton", {
			LayoutOrder = 2,
			Size = UDim2.new(0.55, -4, 1, 0),
			Font = Enum.Font.Merriweather,
			TextSize = 18,
			TextWrapped = true,
			Text = text("ui.crates.open", count),
		}, bar)
		BaseUI.skinButton(again, "bronze")
		again.Activated:Connect(function()
			CrateRevealUI.close()
			Remotes.get(Remotes.Names.CrateOpen):FireServer(crateId, count)
		end)
	end

	-- Apparition : la carte et les boutons glissent légèrement vers le haut.
	for _, element in { card, bar } do
		local target = element.Position
		element.Position = target + UDim2.fromOffset(0, 16)
		TweenService:Create(element, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = target,
		}):Play()
	end
end

return CrateRevealUI
