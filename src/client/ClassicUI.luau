--!strict

-- FENÊTRES ET CARTES du style « Cadre de tableau » (choisi par le propriétaire le 2026-12-27, planche 2, B) : cadre doré sculpté, filet bleu,
-- velours damassé bordeaux, plaque de titre dorée avec sa grande icône, croix rouge cerclée d'or. Couleurs et boutons : BaseUI. Le nom du module vient de l'ancien thème.

local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)

local C = BaseUI.Colors
local new = BaseUI.new

local ClassicUI = {}

local FONT_HEAVY = Font.fromEnum(Enum.Font.FredokaOne)
ClassicUI.FontHeavy = FONT_HEAVY

ClassicUI.Theme = {
	frame = C.BRASS, -- filet extérieur
	frameLight = C.BRASS_LIGHT,
	frameDark = C.BRASS_DARK,
	body = C.PARCH, -- fond de fenêtre
	bodyLight = Color3.fromRGB(125, 34, 51),
	outline = C.OUTLINE,
	card = Color3.fromRGB(109, 28, 44), -- carte ordinaire
	cardLight = Color3.fromRGB(150, 52, 70),
	special = Color3.fromRGB(126, 62, 112), -- carte mise en valeur (prune)
	specialLight = Color3.fromRGB(214, 140, 190),
	liner = Color3.fromRGB(29, 63, 143), -- filet bleu du cadre
	-- Dorure sculptée : la lumière accroche deux fois le cadre.
	gilt = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 233, 166)),
		ColorSequenceKeypoint.new(0.22, Color3.fromRGB(233, 169, 47)),
		ColorSequenceKeypoint.new(0.48, Color3.fromRGB(154, 97, 26)),
		ColorSequenceKeypoint.new(0.62, Color3.fromRGB(255, 215, 113)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(201, 138, 36)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(124, 74, 18)),
	}),
	plate = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 188)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(243, 188, 73)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(194, 128, 31)),
	}),
}
local T = ClassicUI.Theme

-- Motif répété d'un seul ImageLabel (pas de pile de Frames) : « stripe » (rayures) ou « diamond » (losanges), teinté par `color`, très transparent. Jamais sous du texte important.
function ClassicUI.pattern(
	parent: GuiObject,
	name: string,
	color: Color3,
	transparency: number,
	tileSize: number?
): ImageLabel
	local size = tileSize or 40
	local image = new("ImageLabel", {
		Name = "Pattern",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_" .. name),
		ImageColor3 = color,
		ImageTransparency = transparency,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(size, size),
		Active = false,
		ZIndex = 1,
	}, parent)
	local corner = parent:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		new("UICorner", { CornerRadius = corner.CornerRadius }, image)
	end
	return image
end

-- Cadre de tableau : dorure sculptée épaisse, filet sombre, filet bleu, fin filet d'or. Rend le cadre intérieur.
function ClassicUI.frame(panel: GuiObject, thickness: number?)
	local corner = panel:FindFirstChildOfClass("UICorner")
	local radius = if corner ~= nil then corner.CornerRadius.Offset else 10
	new("UIStroke", { Color = T.outline, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
	local function line(name: string, inset: number, color: Color3, width: number): UIStroke
		local frame = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -inset, 1, -inset),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, math.max(2, radius - inset / 2)) }, frame)
		return new(
			"UIStroke",
			{ Color = color, Thickness = width, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
			frame
		)
	end
	local width = thickness or 9
	local gold = line("GoldFrame", width * 2, Color3.new(1, 1, 1), width)
	new("UIGradient", { Color = T.gilt, Rotation = 70 }, gold)
	local inner = line("InnerLine", width * 2 + 4, T.outline, 2)
	line("BlueLine", width * 2 + 10, T.liner, 3)
	line("ThinGold", width * 2 + 13, T.frame, 1.5)
	return inner.Parent :: Frame
end

-- Fenêtre : rend (panneau, contenu, bouton X).
-- Le contenu commence sous le bandeau (y = 44) et occupe toute la largeur ; `dim` est le fond assombri déjà créé par l'écran.
function ClassicUI.window(
	dim: GuiObject,
	options: { width: number, height: number, title: string, icon: string, top: number? }
): (Frame, Frame, TextButton)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.width, options.height),
		BackgroundColor3 = Color3.new(1, 1, 1), -- blanc : le dégradé donne la couleur
	}, dim)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	new("UIGradient", { Color = ColorSequence.new(T.bodyLight, T.body), Rotation = 90 }, panel)
	ClassicUI.pattern(panel, "diamond", C.BRASS_LIGHT, 0.95, 46)
	ClassicUI.frame(panel)
	-- Coins sculptés : feuilles d'or et rubis, tournés à chaque coin.
	for i, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(1, 1), Vector2.new(0, 1) } do
		BaseUI.icon(panel, "frame_corner", {
			Name = "Corner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(at.X, 24 - 48 * at.X, at.Y, 24 - 48 * at.Y),
			Size = UDim2.fromOffset(74, 74),
			Rotation = (i - 1) * 90,
			ZIndex = 5,
		})
	end

	local scale = new("UIScale", {}, panel)
	local gui = dim:FindFirstAncestorOfClass("ScreenGui")
	local function fit()
		local size = if gui ~= nil then gui.AbsoluteSize else Vector2.new(800, 400)
		-- L'icône et le bandeau débordent d'environ 48 px au-dessus du panneau : on les compte dans la hauteur et on descend le panneau de la moitié pour que l'ensemble soit centré et jamais coupé.
		local overhang = 48
		local below = 14 -- les coins sculptés débordent un peu en bas
		-- Centrée sur l'écran ENTIER (captures iPhone du propriétaire, 2026-12-20 : centrée sous la barre Roblox, elle paraissait trop basse),
		-- avec la même marge en haut et en bas : l'ensemble (icône comprise) n'est jamais coupé.
		local margin = 12
		scale.Scale = math.clamp(
			math.min(size.X * 0.94 / options.width, (size.Y - 2 * margin) / (options.height + overhang + below)),
			0.4,
			2
		)
		panel.Position = UDim2.new(0.5, 0, 0.5, (overhang - below) / 2 * scale.Scale)
	end
	fit()
	if gui ~= nil then
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	end
	dim:GetPropertyChangedSignal("Visible"):Connect(function()
		if dim.Visible then
			BaseUI.play("open")
			local target = scale.Scale
			scale.Scale = target * 0.85
			TweenService
				:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target })
				:Play()
		end
	end)

	-- Titre : plaque dorée à cheval sur le haut du cadre, grande icône à sa gauche.
	local ribbonW = math.clamp(options.width * 0.56, 220, 360)
	local ribbon = new("Frame", {
		Name = "Ribbon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(ribbonW, 48),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 6,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, ribbon)
	new("UIGradient", { Color = T.plate, Rotation = 90 }, ribbon)
	new("UIStroke", { Color = T.outline, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ribbon)
	local engraved = new("Frame", {
		Name = "Engraved",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 1, -10),
		BackgroundTransparency = 1,
		ZIndex = 6,
	}, ribbon)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, engraved)
	new("UIStroke", { Color = T.frameDark, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, engraved)
	-- Le titre est un enfant du PANNEAU (nom « Title ») : certains écrans (Rebirth, Caisses) changent son texte.
	local title = new("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 20, 0, 0),
		Size = UDim2.fromOffset(ribbonW - 96, 44),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 28,
		TextColor3 = C.INK,
		Text = options.title,
		ZIndex = 7,
	}, panel)
	BaseUI.fit(title, 14)
	BaseUI.icon(panel, options.icon, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -ribbonW / 2 + 26, 0, -8),
		Size = UDim2.fromOffset(76, 76),
		ZIndex = 8,
	})
	local close = new("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(50, 50),
		Text = "",
		ZIndex = 9,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, close)
	BaseUI.skinButton(close, "velours")
	local ring = new("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -7, 1, -7),
		BackgroundTransparency = 1,
		ZIndex = 7,
		Active = false,
	}, close)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
	new("UIStroke", { Color = T.frame, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ring)
	BaseUI.buttonIcon(close, "close", 26)
	local content = new("Frame", {
		Name = "Content",
		-- marge de 7 px : le cadre sculpté est plus épais que l'ancien, le contenu ne doit pas le toucher
		Position = UDim2.fromOffset(7, options.top or 34),
		Size = UDim2.new(1, -14, 1, -(options.top or 34) - 10),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, panel)
	return panel, content, close
end

-- Étincelle (étoile 3D) posée sur un coin ; elle scintille doucement (échelle) tant qu'elle existe. À n'utiliser que sur les éléments mis en valeur.
function ClassicUI.sparkle(parent: GuiObject, position: UDim2, size: number, delay: number?)
	local star = BaseUI.icon(parent, "star", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		ZIndex = 6,
		Rotation = 12,
	})
	local pulse = new("UIScale", { Scale = 0.8 }, star)
	TweenService:Create(
		pulse,
		TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, delay or 0),
		{ Scale = 1.15 }
	):Play()
	return star
end

-- Rayons de lumière derrière une icône (6 bandes claires en éventail, statiques) : met en valeur sans animation.
function ClassicUI.rays(parent: GuiObject, center: UDim2, size: number, color: Color3, transparency: number)
	local holder = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, parent)
	for i = 0, 5 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, size * 0.16, 1.15, 0),
			Rotation = i * 30,
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, holder)
	end
	return holder
end

-- Carte du thème (boutique, passes, packs) : dégradé de `color`, motif (rayures, ou losanges + filet d'or pour une carte `special`), contour franc. Le contenu est ajouté par l'écran.
function ClassicUI.card(parent: GuiObject, color: Color3, special: boolean?): Frame
	local card = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true }, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
	new("UIGradient", {
		Color = ColorSequence.new(color:Lerp(T.outline, 0.06), color:Lerp(T.outline, 0.52)),
		Rotation = 90,
	}, card)
	ClassicUI.pattern(
		card,
		if special then "diamond" else "stripe",
		Color3.new(1, 1, 1),
		if special then 0.84 else 0.92,
		if special then 28 else 36
	)
	local gold = new("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = if special then 4 else 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, card)
	new("UIGradient", { Color = T.gilt, Rotation = 70 }, gold)
	return card
end

-- Pastille ronde ou ovale (étiquette courte : « -20 % », « NEW », nombre) sur fond doré ou coloré.
function ClassicUI.tag(parent: GuiObject, text: string, color: Color3?): TextLabel
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(44, 22),
		BackgroundColor3 = color or T.frame,
		FontFace = FONT_HEAVY,
		TextSize = 13,
		TextColor3 = C.INK,
		Text = text,
		ZIndex = 6,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, label)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, label)
	return label
end

-- Décor d'une carte déjà créée par un écran (appelé par BaseUI.new pour les cadres « carte ») : dégradé et contour sombre.
function ClassicUI.skinCard(card: GuiObject)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	new("UIGradient", { Color = ColorSequence.new(T.card, Color3.fromRGB(70, 15, 26)), Rotation = 90 }, card)
	local gold = new(
		"UIStroke",
		{ Color = Color3.new(1, 1, 1), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		card
	)
	new("UIGradient", { Color = T.gilt, Rotation = 70 }, gold)
end

return ClassicUI
