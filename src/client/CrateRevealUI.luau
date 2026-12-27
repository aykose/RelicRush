--!strict

-- Écran de RÉVÉLATION d'une relique sortie d'une caisse (thème musée) : fond sombre, rayons qui tournent lentement derrière la relique (couleur de sa rareté), pastille « Nouvelle
-- acquisition », cartel au nom, statut (exposée ou en attente de vitrine) et revenu, puis « OK » et, s'il reste des caisses, « Ouvrir N ». Le SERVEUR a déjà tiré et posé la relique :
-- ce module ne fait que MONTRER ce qu'il a envoyé. Conception 380 x 380, mise à l'échelle de l'écran (mobile d'abord).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local ModelView = require(script.Parent.ModelView)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = BaseUI.Colors
local new = BaseUI.new

local CrateRevealUI = {}

export type Reveal = {
	itemId: string?, -- pour l'aperçu 3D (sans identifiant ou sans modèle : icône générique)
	name: string,
	color: Color3, -- couleur lisible de la rareté
	rarityName: string,
	order: number,
	income: number,
	placed: boolean,
}

local player = Players.LocalPlayer

-- Caisse « Aile au choix » : l'Aile choisie dans la fenêtre des caisses (attribut LOCAL écrit par CrateUI, jamais lu par le serveur) est renvoyée au « rouvrir » ; le serveur la revérifie.
local function crateWingChoice(crateId: string): string?
	for _, crate in Crates.List do
		if crate.id == crateId and crate.wing == Crates.ChooseWing then
			local choice = player:GetAttribute("CrateWingChoice")
			return if type(choice) == "string" then choice else nil
		end
	end
	return nil
end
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

-- Tout de suite : le joueur vient d'ouvrir la caisse, et cet écran couvre tout (il attendait parfois la fin d'une astuce du tutoriel).
-- Il prend quand même un tour dans la file : les autres écrans attendent qu'il se ferme.
function CrateRevealUI.show(crateId: string, reveal: Reveal)
	CrateRevealUI.build(crateId, reveal)
	local shown = current
	ScreenFlow.show("crate", function(done)
		if shown == nil or shown.Parent == nil then
			done()
		else
			shown.Destroying:Once(done)
		end
	end, { priority = ScreenFlow.Priority.reveal, cover = true })
end

function CrateRevealUI.build(crateId: string, reveal: Reveal)
	CrateRevealUI.close()
	BaseUI.play(if reveal.order >= 5 then "epic" elseif reveal.order >= 3 then "rare" else "buy") -- révélation : plus la rareté est haute, plus le son est fort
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
		ScreenInsets = Enum.ScreenInsets.None, -- le fond va jusqu'aux bords ; le contenu reste au centre
	}, player:WaitForChild("PlayerGui"))
	current = gui
	-- Velours presque noir, rayons de la couleur de la rareté qui tournent, confettis, la relique en grand sur son ombre.
	local background = Color3.fromRGB(58, 12, 24)
	new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = background,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	local rays = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(2200, 2200),
		BackgroundTransparency = 1,
	}, gui)
	for index = 1, 12 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(150, 2200),
			Rotation = index * 15,
			BackgroundColor3 = accent,
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
		}, rays)
	end
	TweenService
		:Create(rays, TweenInfo.new(80, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
		:Play()
	local confettiColors = { C.BRASS, C.BRASS_LIGHT, accent, C.BORDEAUX_LIGHT, C.BRASS }
	for index = 1, 16 do
		local angle = index * 2.4
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(
				0.5 + 0.42 * math.cos(angle) * (0.6 + (index % 3) * 0.2),
				0.4 + 0.4 * math.sin(angle)
			),
			Size = UDim2.fromOffset(10 + index % 3 * 3, 10 + index % 3 * 3),
			Rotation = index * 29,
			BackgroundColor3 = confettiColors[index % #confettiColors + 1],
			BorderSizePixel = 0,
		}, gui)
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

	local function stroked(props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = Enum.Font.FredokaOne
		props.TextColor3 = props.TextColor3 or C.WHITE
		props.TextStrokeColor3 = C.OUTLINE
		props.TextStrokeTransparency = 0
		return new("TextLabel", props, root)
	end

	stroked({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.new(1, -20, 0, 22),
		TextSize = 18,
		Text = crateName,
	})

	-- La relique : grande image sur une ombre ovale, qui « pop » à l'apparition.
	local shadow = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(190, 196),
		Size = UDim2.fromOffset(150, 20),
		BackgroundColor3 = C.OUTLINE,
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
	}, root)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shadow)
	local artProps = {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(190, 196),
		Size = UDim2.fromOffset(190, 190),
	}
	local preview = if reveal.itemId ~= nil then ModelView.preview(root, reveal.itemId, accent, artProps) else nil
	local art: GuiObject = preview or BaseUI.icon(root, "amphora", artProps)
	local artScale = new("UIScale", { Scale = 0.2 }, art)
	TweenService:Create(artScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()

	-- Pastille « Nouveau ! » rose, penchée.
	local tag = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(98, 62),
		Size = UDim2.fromOffset(120, 28),
		Rotation = -10,
		BackgroundColor3 = C.BORDEAUX,
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		Text = text("reveal.new"),
	}, root)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, tag)
	BaseUI.brass(tag, 1.5)

	-- Nom en grand, rareté (pastille de sa couleur) et revenu (pastille verte avec la flèche).
	BaseUI.fit(stroked({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 204),
		Size = UDim2.fromOffset(372, 40),
		TextSize = 32,
		Text = reveal.name,
	}))
	local rarityPill = BaseUI.pill(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 250),
		Size = UDim2.fromOffset(160, 24),
		TextSize = 14,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.25,
	}, accent, reveal.rarityName)
	BaseUI.brass(rarityPill, 1.5)
	local incomePill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 280),
		Size = UDim2.fromOffset(150, 26),
		BackgroundColor3 = C.FOREST,
	}, root)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, incomePill)
	BaseUI.brass(incomePill, 1.5)
	BaseUI.icon(incomePill, "arrow_white", { Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(18, 18) })
	new("TextLabel", {
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -36, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.25,
		Text = "+" .. text("ui.perSecond", Format.number(reveal.income)),
	}, incomePill)
	stroked({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 308),
		Size = UDim2.fromOffset(372, 18),
		TextSize = 13,
		Text = text(if reveal.placed then "reveal.placed" else "reveal.waiting"),
	})
	-- `card` désigne la pastille de revenu pour l'animation d'apparition ci-dessous.
	local card = incomePill

	-- Boutons : OK (vert) et, s'il reste des caisses, « Ouvrir N » (rose).
	local stock = player:GetAttribute("Crate_" .. crateId)
	stock = if type(stock) == "number" then stock else 0
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(190, 332),
		Size = UDim2.fromOffset(340, 46),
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
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		Text = text("ui.ok"),
	}, bar)
	BaseUI.skinButton(ok, "vert")
	ok.Activated:Connect(CrateRevealUI.close)
	if stock >= 1 then
		local count = math.min(Crates.Rewards.maxBatchOpen, stock)
		local again = new("TextButton", {
			LayoutOrder = 2,
			Size = UDim2.new(0.55, -4, 1, 0),
			Font = Enum.Font.FredokaOne,
			TextSize = 20,
			TextWrapped = true,
			Text = text("ui.crates.open", count),
		}, bar)
		BaseUI.skinButton(again, "bordeaux")
		again.Activated:Connect(function()
			CrateRevealUI.close()
			Remotes.get(Remotes.Names.CrateOpen):FireServer(crateId, count, crateWingChoice(crateId))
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
