--!strict

-- KIT DU THÈME CLASSIQUE (musée), 2026-11-16 : détaillé mais enfantin, dans la DA Roblox. Couleurs de BaseUI inchangées (bleu nuit, or, turquoise, cornaline, violet) ; ce qui change : cadre
-- à double filet d'or avec rivets, bandeau-cartel doré qui déborde en haut, icône 3D CENTRÉE au-dessus du bandeau, fond à fines rayures, cartes à motifs. Un thème par Aile suivra le même modèle
-- (mêmes fonctions, autre table de couleurs). Aucun élément ne boucle sans raison ; tout est détruit avec la fenêtre. Perf mobile : UIGradient et UIStroke seulement sur le cadre et les éléments mis en valeur.
-- Les écrans refaits appellent ClassicUI ; les autres restent sur BaseUI tant qu'ils ne sont pas passés au kit.

local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)

local C = BaseUI.Colors
local new = BaseUI.new

local ClassicUI = {}

local FONT_HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
ClassicUI.FontHeavy = FONT_HEAVY

ClassicUI.Theme = {
	frame = C.BRASS, -- filet extérieur
	frameLight = C.BRASS_LIGHT,
	frameDark = C.BRASS_DARK,
	body = C.PARCH, -- fond de fenêtre
	bodyLight = C.PARCH_LIGHT,
	outline = C.OUTLINE,
	card = Color3.fromRGB(34, 78, 140), -- carte ordinaire (bleu lapis)
	cardLight = Color3.fromRGB(70, 140, 220),
	special = Color3.fromRGB(104, 58, 190), -- carte mise en valeur (velours violet)
	specialLight = Color3.fromRGB(176, 120, 255),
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

-- Rivet doré (petit disque à contour), pour les coins des cadres.
local function rivet(parent: GuiObject, anchor: Vector2, position: UDim2, size: number)
	local dot = new("Frame", {
		AnchorPoint = anchor,
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = T.frameLight,
		ZIndex = 4,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
	new("UIStroke", { Color = T.frameDark, Thickness = 1.5 }, dot)
end

-- Cadre à double filet d'or avec quatre rivets, posé sur `panel` (un Frame arrondi). Rend le cadre intérieur.
function ClassicUI.frame(panel: GuiObject, thickness: number?)
	local stroke =
		new("UIStroke", { Color = T.outline, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	local gold = new("Frame", {
		Name = "GoldFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 1, -10),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 11) }, gold)
	new(
		"UIStroke",
		{ Color = T.frame, Thickness = thickness or 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		gold
	)
	local inner = new("Frame", {
		Name = "InnerLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -22, 1, -22),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, inner)
	new(
		"UIStroke",
		{ Color = T.frameLight, Thickness = 1.5, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		inner
	)
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		rivet(
			panel,
			Vector2.new(0.5, 0.5),
			UDim2.new(corner.X, corner.X == 0 and 10 or -10, corner.Y, corner.Y == 0 and 10 or -10),
			9
		)
	end
	return inner
end

-- Fenêtre du thème : cadre doré, fond nuit rayé, bandeau-cartel doré centré qui déborde en haut, icône 3D centrée au-dessus, bouton X rond. Rend (panneau, contenu, bouton X).
-- Le contenu commence sous le bandeau (y = 44) et occupe toute la largeur ; `dim` est le fond assombri déjà créé par l'écran.
-- Capitales avec accents : string.upper laisse « é » en minuscule (« AMéLIORATIONS », vu en Play le 2026-12-20).
local ACCENTS = {
	["é"] = "É",
	["è"] = "È",
	["ê"] = "Ê",
	["à"] = "À",
	["â"] = "Â",
	["ç"] = "Ç",
	["î"] = "Î",
	["ô"] = "Ô",
	["û"] = "Û",
	["ù"] = "Ù",
	["ë"] = "Ë",
	["ï"] = "Ï",
}
local function upper(value: string): string
	local result = string.upper(value)
	for lower, capital in ACCENTS do
		result = string.gsub(result, lower, capital)
	end
	return result
end

function ClassicUI.window(
	dim: GuiObject,
	options: { width: number, height: number, title: string, icon: string, top: number? }
): (Frame, Frame, TextButton)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.width, options.height),
		BackgroundColor3 = T.body,
	}, dim)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	new("UIGradient", { Color = ColorSequence.new(T.bodyLight, T.body), Rotation = 90 }, panel)
	ClassicUI.pattern(panel, "stripe", T.cardLight, 0.93, 36)
	ClassicUI.frame(panel)

	local scale = new("UIScale", {}, panel)
	local gui = dim:FindFirstAncestorOfClass("ScreenGui")
	local function fit()
		local size = if gui ~= nil then gui.AbsoluteSize else Vector2.new(800, 400)
		-- L'icône et le bandeau débordent d'environ 70 px au-dessus du panneau : on les compte dans la hauteur et on descend le panneau de la moitié pour que l'ensemble soit centré et jamais coupé.
		local overhang = 70
		-- Centrée sur l'écran ENTIER (captures iPhone du propriétaire, 2026-12-20 : centrée sous la barre Roblox, elle paraissait trop basse),
		-- avec la même marge en haut et en bas : l'ensemble (icône comprise) n'est jamais coupé.
		local margin = 12
		scale.Scale = math.clamp(
			math.min(size.X * 0.94 / options.width, (size.Y - 2 * margin) / (options.height + overhang)),
			0.4,
			2
		)
		panel.Position = UDim2.new(0.5, 0, 0.5, overhang / 2 * scale.Scale)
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

	-- Bandeau-cartel : plaque dorée centrée, deux queues de ruban derrière, texte nuit extrudé.
	local ribbonW = math.clamp(options.width * 0.52, 200, 340)
	local ribbon = new("Frame", {
		Name = "Ribbon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(ribbonW, 40),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 6,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, ribbon)
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.frameLight),
			ColorSequenceKeypoint.new(0.5, T.frame),
			ColorSequenceKeypoint.new(1, T.frameDark),
		}),
		Rotation = 90,
	}, ribbon)
	new("UIStroke", { Color = T.outline, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ribbon)
	for _, side in { -1, 1 } do
		local tail = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * (ribbonW / 2 + 6), 0, 12),
			Size = UDim2.fromOffset(34, 30),
			BackgroundColor3 = T.frameDark,
			Rotation = side * 8,
			ZIndex = 5,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, tail)
		new("UIStroke", { Color = T.outline, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tail)
	end
	-- Le titre est un enfant du PANNEAU (nom « Title ») : certains écrans (Rebirth, Caisses) changent son texte ; posé par-dessus le bandeau.
	local title = new("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(ribbonW - 24, 40),
		BackgroundTransparency = 1,
		FontFace = FONT_HEAVY,
		TextSize = 22,
		TextColor3 = Color3.fromRGB(46, 28, 6),
		Text = upper(options.title),
		ZIndex = 7,
	}, panel)
	BaseUI.fit(title, 12)
	-- Un écran qui réécrit son titre (« Rebirth 2 », nom d'une caisse) le garde en capitales accentuées, comme toutes les fenêtres.
	title:GetPropertyChangedSignal("Text"):Connect(function()
		local wanted = upper(title.Text)
		if title.Text ~= wanted then
			title.Text = wanted
		end
	end)
	-- Icône 3D centrée, qui chevauche le haut du bandeau.
	BaseUI.icon(panel, options.icon, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(62, 62),
		ZIndex = 8,
	})
	local close = new("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(40, 40),
		TextSize = 24,
		Text = "X",
		ZIndex = 9,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, close)
	BaseUI.skinButton(close, "velours")
	local content = new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(0, options.top or 34),
		Size = UDim2.new(1, 0, 1, -(options.top or 34)),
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
		Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color:Lerp(Color3.new(0, 0, 0), 0.15)),
		Rotation = 90,
	}, card)
	ClassicUI.pattern(
		card,
		if special then "diamond" else "stripe",
		Color3.new(1, 1, 1),
		if special then 0.84 else 0.92,
		if special then 28 else 36
	)
	BaseUI.brass(card, if special then 3 else 1.5, if special then T.frameLight else nil)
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
		TextColor3 = Color3.fromRGB(46, 28, 6),
		Text = text,
		ZIndex = 6,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, label)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, label)
	return label
end

-- Décor d'une carte déjà créée par un écran (appelé par BaseUI.new pour les cadres « carte ») : dégradé lapis, rayures fines, contour sombre ; les coins sont ceux que l'écran ajoute (10 par défaut sur le motif).
function ClassicUI.skinCard(card: GuiObject)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	new("UIGradient", {
		Color = ColorSequence.new(T.card:Lerp(Color3.new(1, 1, 1), 0.12), T.card:Lerp(Color3.new(0, 0, 0), 0.25)),
		Rotation = 90,
	}, card)
	local pattern = ClassicUI.pattern(card, "stripe", Color3.new(1, 1, 1), 0.93, 36)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, pattern)
	new("UIStroke", { Color = T.outline, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
end

return ClassicUI
