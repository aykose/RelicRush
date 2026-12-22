--!strict

-- Briques d'interface du THÈME ÉGYPTE ANTIQUE, partagées par tous les écrans modaux (fin d'expédition, roulette des caisses, plus tard le panneau du portail) : palette (nuit de
-- lapis-lazuli, or, sable, turquoise), carte à cadre doré et ornements, soleil ailé, cartouche pour le titre, boutons, gemme, coffre, rayons de lumière, éclats. Tout est dessiné en code
-- (cadres, dégradés, formes) : net à toutes les tailles d'écran, rien d'importé.
--
-- RÈGLES DE RENDU (apprises à la dure, voir docs/DECISIONS.md) : jamais de ZIndex plus haut sur un parent que sur ses enfants ; un UIStroke sur un TextButton contourne son TEXTE
-- (utiliser ApplyStrokeMode = Border) ; un UIGradient sur un bouton teinte aussi son texte (bouton = cadre décoré + bouton transparent par-dessus).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)

local EgyptUI = {}

-- DEUX THÈMES SELON LA FOUILLE (2026-11-16, demande de l'utilisateur : « le thème Égypte est seulement pour la Fouille Égypte ») :
--   * "egypt" : PALETTE CHAUDE (grès, ocre, terre cuite, or, turquoise), frises de hiéroglyphes, ankh, scarabée, pyramide ;
--   * "classic" : bleu nuit, lapis et or (la direction artistique Classique), sans motifs égyptiens.
-- Les NOMS de couleur (NIGHT, LAPIS...) sont les mêmes dans les deux : EgyptUI.Colors est MODIFIÉ SUR PLACE par setTheme, donc les écrans construits plus tard prennent la bonne palette, et
-- les écrans déjà construits (combat, carte, bandeau) sont reteintés par `registerGui`. Le thème suit l'attribut ExpeditionDig du joueur (écrit par le serveur) et reste celui de la dernière
-- Fouille jouée (l'écran de fin arrive après la fin de la Fouille). Au départ : Classique.
EgyptUI.Themes = {
	egypt = {
		NIGHT = Color3.fromRGB(48, 22, 12),
		LAPIS = Color3.fromRGB(120, 54, 26),
		LAPIS_LIGHT = Color3.fromRGB(172, 90, 44),
		GOLD = Color3.fromRGB(236, 190, 78),
		GOLD_LIGHT = Color3.fromRGB(255, 232, 150),
		GOLD_DARK = Color3.fromRGB(146, 100, 28),
		SAND = Color3.fromRGB(238, 216, 164),
		SAND_LIGHT = Color3.fromRGB(250, 236, 196),
		SAND_DARK = Color3.fromRGB(205, 175, 112),
		TURQUOISE = Color3.fromRGB(70, 200, 190),
		SILVER = Color3.fromRGB(214, 196, 170), -- défaite : pierre poussiéreuse
		SILVER_LIGHT = Color3.fromRGB(240, 228, 208),
		INK = Color3.fromRGB(38, 26, 12), -- texte foncé sur le sable et l'or
		TEXT = Color3.fromRGB(250, 240, 220),
	},
	classic = {
		NIGHT = Color3.fromRGB(12, 19, 42),
		LAPIS = Color3.fromRGB(28, 54, 112),
		LAPIS_LIGHT = Color3.fromRGB(46, 78, 150),
		GOLD = Color3.fromRGB(232, 188, 78),
		GOLD_LIGHT = Color3.fromRGB(255, 232, 150),
		GOLD_DARK = Color3.fromRGB(146, 100, 28),
		SAND = Color3.fromRGB(238, 216, 164),
		SAND_LIGHT = Color3.fromRGB(250, 236, 196),
		SAND_DARK = Color3.fromRGB(205, 175, 112),
		TURQUOISE = Color3.fromRGB(70, 200, 190),
		SILVER = Color3.fromRGB(200, 214, 236),
		SILVER_LIGHT = Color3.fromRGB(235, 242, 255),
		INK = Color3.fromRGB(38, 26, 12),
		TEXT = Color3.fromRGB(246, 240, 224),
	},
} :: { [string]: { [string]: Color3 } }
EgyptUI.Theme = "classic"
EgyptUI.Colors = table.clone(EgyptUI.Themes.classic)
local C = EgyptUI.Colors

function EgyptUI.new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end
local new = EgyptUI.new

-- Écrans déjà construits (thème d'origine = celui de leur création) : retintés quand le thème change.
local registered: { [ScreenGui]: string } = {}

-- Un élément de décor propre au thème Égypte (frise, ankh, scarabée...) : visible seulement dans ce thème. `classicOnly` = l'inverse (décor du thème Classique).
function EgyptUI.decor(instance: GuiObject, classicOnly: boolean?)
	instance:SetAttribute(if classicOnly == true then "ClassicDecor" else "EgyptDecor", true)
	instance.Visible = (EgyptUI.Theme == "egypt") ~= (classicOnly == true)
end

local function retintInstance(instance: Instance, map: { [string]: Color3 })
	local function swap(color: Color3): Color3
		return map[color:ToHex()] or color
	end
	if instance:IsA("GuiObject") then
		instance.BackgroundColor3 = swap(instance.BackgroundColor3)
		if instance:IsA("TextLabel") or instance:IsA("TextButton") then
			instance.TextColor3 = swap(instance.TextColor3)
		end
		if instance:IsA("ImageLabel") then
			instance.ImageColor3 = swap(instance.ImageColor3)
		end
	elseif instance:IsA("UIStroke") then
		instance.Color = swap(instance.Color)
	elseif instance:IsA("UIGradient") then
		local points = {}
		for _, keypoint in instance.Color.Keypoints do
			table.insert(points, ColorSequenceKeypoint.new(keypoint.Time, swap(keypoint.Value)))
		end
		instance.Color = ColorSequence.new(points)
	end
end

local function retintGui(gui: ScreenGui, from: string, to: string)
	local map: { [string]: Color3 } = {}
	for name, color in EgyptUI.Themes[from] do
		map[color:ToHex()] = EgyptUI.Themes[to][name]
	end
	retintInstance(gui, map)
	for _, descendant in gui:GetDescendants() do
		retintInstance(descendant, map)
		if descendant:IsA("GuiObject") then
			if descendant:GetAttribute("EgyptDecor") == true then
				descendant.Visible = to == "egypt"
			elseif descendant:GetAttribute("ClassicDecor") == true then
				descendant.Visible = to ~= "egypt"
			end
		end
	end
	registered[gui] = to
end

-- Enregistre un écran construit une fois pour toutes : il suivra les changements de thème.
function EgyptUI.registerGui(gui: ScreenGui)
	registered[gui] = EgyptUI.Theme
	gui.Destroying:Connect(function()
		registered[gui] = nil
	end)
end

local themeListeners: { (string) -> () } = {}
-- Pour ce que les couleurs et la visibilité ne suffisent pas à changer (mise en page d'un bouton...) : rappelé à chaque changement de thème.
function EgyptUI.onTheme(listener: (string) -> ())
	table.insert(themeListeners, listener)
end

function EgyptUI.setTheme(name: string)
	if EgyptUI.Themes[name] == nil or name == EgyptUI.Theme then
		return
	end
	EgyptUI.Theme = name
	for key, color in EgyptUI.Themes[name] do
		EgyptUI.Colors[key] = color -- sur place : les modules qui ont gardé `EgyptUI.Colors` voient la nouvelle palette
	end
	for gui, from in registered do
		if from ~= name then
			retintGui(gui, from, name)
		end
	end
	for _, listener in themeListeners do
		listener(name)
	end
end

-- Le thème suit la Fouille en cours (attribut ExpeditionDig écrit par le serveur).
task.spawn(function()
	local player = game:GetService("Players").LocalPlayer
	local function sync()
		local dig = player:GetAttribute("ExpeditionDig")
		if type(dig) == "string" then
			EgyptUI.setTheme(if dig == "Egypt" then "egypt" else "classic")
		end
	end
	player:GetAttributeChangedSignal("ExpeditionDig"):Connect(sync)
	sync()
end)

-- Couleur LISIBLE sur fond sombre : une couleur presque noire (la rareté Secrète) est éclaircie, les autres ne changent pas.
function EgyptUI.readable(color: Color3): Color3
	local luminance = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	if luminance < 0.28 then
		-- Même teinte, très claire : éclaircie vers le blanc, la Secrète devenait le gris des Communes.
		local hue = color:ToHSV()
		return Color3.fromHSV(hue, 0.32, 1)
	end
	return color
end

function EgyptUI.vertical(parent: Instance, top: Color3, bottom: Color3)
	return new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 }, parent)
end

-- Ornement d'un coin : deux traits dorés en équerre et un petit carré (motif de grecque), orienté selon le coin.
function EgyptUI.cornerOrnament(card: Instance, right: boolean, bottom: boolean)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(if right then 1 else 0, if bottom then 1 else 0),
		Position = UDim2.new(
			if right then 1 else 0,
			if right then -12 else 12,
			if bottom then 1 else 0,
			if bottom then -12 else 12
		),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
	}, card)
	local function bar(width: number, height: number, x: number, y: number)
		new("Frame", {
			Position = UDim2.fromOffset(if right then 22 - x - width else x, if bottom then 22 - y - height else y),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = C.GOLD,
			BorderSizePixel = 0,
		}, holder)
	end
	bar(22, 3, 0, 0)
	bar(3, 22, 0, 0)
	bar(6, 6, 7, 7)
end

-- Gemme (fragment) : un losange turquoise bordé d'or avec un reflet.
function EgyptUI.gem(parent: Instance, size: number, position: UDim2, anchor: Vector2?, color: Color3?): Frame
	local holder = new("Frame", {
		AnchorPoint = anchor or Vector2.new(0, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
	}, parent)
	local diamond = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.72, 0.72),
		Rotation = 45,
		BackgroundColor3 = color or C.TURQUOISE,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, diamond)
	new("UIStroke", { Color = C.GOLD, Thickness = 2 }, diamond)
	local base = color or C.TURQUOISE
	new("UIGradient", {
		Color = ColorSequence.new(base:Lerp(Color3.new(1, 1, 1), 0.45), base:Lerp(Color3.new(0, 0, 0), 0.35)),
		Rotation = 45,
	}, diamond)
	return holder
end

-- Soleil ailé : disque doré et deux ailes en plumes étagées (formes simples, lisibles en petit).
function EgyptUI.wingedSun(parent: Instance, tint: Color3, tintLight: Color3): Frame
	local emblem = new("Frame", {
		Name = "Emblem",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(150, 28),
		BackgroundTransparency = 1,
	}, parent)
	for _, side in { -1, 1 } do
		for index = 1, 4 do
			local feather = new("Frame", {
				AnchorPoint = Vector2.new(if side == -1 then 1 else 0, 0),
				Position = UDim2.new(0.5, side * 15, 0, 4 + (index - 1) * 5),
				Size = UDim2.fromOffset(56 - (index - 1) * 11, 4),
				BackgroundColor3 = tint,
				BorderSizePixel = 0,
			}, emblem)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, feather)
			new(
				"UIGradient",
				{ Color = ColorSequence.new(tintLight, tint), Rotation = if side == -1 then 180 else 0 },
				feather
			)
		end
	end
	local disk = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = tint,
	}, emblem)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, disk)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 2 }, disk)
	new("UIGradient", { Color = ColorSequence.new(tintLight, tint), Rotation = 90 }, disk)
	local core = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.25,
	}, disk)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, core)
	return emblem
end

-- Caisse dessinée : coffre doré à bande et serrure en losange.
function EgyptUI.chestIcon(parent: Instance, position: UDim2): Frame
	local holder =
		new("Frame", { Position = position, Size = UDim2.fromOffset(44, 36), BackgroundTransparency = 1 }, parent)
	local body = new("Frame", {
		Position = UDim2.fromOffset(2, 12),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = Color3.fromRGB(164, 108, 40),
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, body)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 2 }, body)
	local lid = new("Frame", {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(44, 14),
		BackgroundColor3 = C.GOLD,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, lid)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 2 }, lid)
	EgyptUI.vertical(lid, C.GOLD_LIGHT, C.GOLD)
	local band = new("Frame", {
		Position = UDim2.fromOffset(18, 2),
		Size = UDim2.fromOffset(8, 32),
		BackgroundColor3 = C.GOLD,
		BorderSizePixel = 0,
	}, holder)
	EgyptUI.vertical(band, C.GOLD_LIGHT, C.GOLD_DARK)
	local lock = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(22, 17),
		Size = UDim2.fromOffset(9, 9),
		Rotation = 45,
		BackgroundColor3 = C.TURQUOISE,
	}, holder)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 1.5 }, lock)
	return holder
end

-- Rayons de lumière derrière la carte : des faisceaux fins dont l'opacité s'efface vers les extrémités, qui tournent lentement.
function EgyptUI.rays(gui: ScreenGui, color: Color3, strength: number): Frame
	local count = 10
	local container = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1400, 1400),
		BackgroundTransparency = 1,
	}, gui)
	for index = 1, count do
		local beam = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if index % 2 == 0 then 46 else 26, 1400),
			Rotation = index * (180 / count),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
		}, container)
		new("UIGradient", {
			Color = ColorSequence.new(color),
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 1 - strength),
				NumberSequenceKeypoint.new(0.5, 1 - strength * 1.4),
				NumberSequenceKeypoint.new(0.65, 1 - strength),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, beam)
	end
	TweenService
		:Create(container, TweenInfo.new(60, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 })
		:Play()
	return container
end

-- Éclats qui montent sur les côtés de la carte (jamais devant le texte), pendant quelques secondes. `fit` = échelle de la carte ; `colors` = couleurs possibles.
function EgyptUI.sparkles(gui: ScreenGui, card: Frame, fit: number, colors: { Color3 }?, amount: number?)
	local palette = colors or { C.GOLD_LIGHT, C.GOLD }
	task.spawn(function()
		local rng = Random.new()
		for _ = 1, amount or 28 do
			if gui.Parent == nil then
				return
			end
			local size = rng:NextInteger(7, 13)
			local shard = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(
					0.5,
					(if rng:NextInteger(0, 1) == 0 then -1 else 1) * rng:NextInteger(205, 300) * fit,
					0.5,
					(card.AbsoluteSize.Y / 2 - rng:NextInteger(10, 120)) * fit
				),
				Size = UDim2.fromOffset(size, size),
				Rotation = 45,
				BackgroundColor3 = palette[rng:NextInteger(1, #palette)],
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 5,
			}, gui)
			local tween = TweenService:Create(
				shard,
				TweenInfo.new(rng:NextNumber(1.3, 2.1), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{
					Position = shard.Position - UDim2.fromOffset(rng:NextInteger(-40, 40), rng:NextInteger(120, 230)),
					BackgroundTransparency = 1,
					Rotation = 45 + rng:NextInteger(-90, 90),
				}
			)
			tween:Play()
			tween.Completed:Once(function()
				shard:Destroy()
			end)
			task.wait(0.14)
		end
	end)
end

-- Un bouton = un cadre qui porte le décor (dégradé, bordure) + un bouton TRANSPARENT par-dessus qui porte le texte. `parent` a en général un UIListLayout horizontal.
function EgyptUI.button(
	parent: Instance,
	label: string,
	primary: boolean,
	order: number,
	widthScale: number
): TextButton
	local face = new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(widthScale, -5, 1, 0),
		BackgroundColor3 = if primary then C.GOLD else C.LAPIS,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, face)
	new("UIStroke", { Color = if primary then C.GOLD_DARK else C.GOLD, Thickness = 2 }, face)
	if primary then
		EgyptUI.vertical(face, C.GOLD_LIGHT, C.GOLD)
	else
		EgyptUI.vertical(face, C.LAPIS_LIGHT, C.LAPIS)
	end
	return new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 19,
		TextColor3 = if primary then C.INK else C.SAND,
		Text = label,
		TextWrapped = true,
	}, face)
end

-- Barre de boutons horizontale en bas de la carte (marges laissant respirer les ornements des coins). Rend le cadre qui reçoit les boutons.
function EgyptUI.buttonBar(card: Instance, height: number): Frame
	local bar = new("Frame", {
		Name = "Buttons",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 34, 1, -24),
		Size = UDim2.new(1, -68, 0, height),
		BackgroundTransparency = 1,
	}, card)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, bar)
	return bar
end

export type CardOptions = {
	width: number,
	height: number,
	accent: Color3,
	accentLight: Color3,
	title: string,
}

-- Carte modale complète : fond assombri + rayons, carte à cadre doré avec ornements, soleil ailé et titre dans un cartouche. Rend (ScreenGui, carte, échelle `fit`).
-- La taille de la carte suit la hauteur de l'écran (1 sur téléphone, jusqu'à 1,7 sur grand écran) ; son apparition « rebondit ».
function EgyptUI.modal(
	name: string,
	playerGui: Instance,
	options: CardOptions,
	raysStrength: number
): (ScreenGui, Frame, number)
	local gui = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if EgyptUI.Theme == "egypt" then Color3.fromRGB(26, 10, 4) else Color3.fromRGB(5, 8, 20),
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	EgyptUI.rays(gui, options.accent, raysStrength)

	local camera = workspace.CurrentCamera
	local screenHeight = if camera ~= nil then camera.ViewportSize.Y else 400
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.width, options.height),
		BackgroundColor3 = C.LAPIS,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, card)
	new("UIStroke", { Color = options.accent, Thickness = 3 }, card)
	new("UISizeConstraint", { MaxSize = Vector2.new(options.width + 40, 460) }, card)
	new("UIGradient", { Color = ColorSequence.new(C.LAPIS, C.NIGHT), Rotation = 90 }, card)
	-- Échelle : 1 sur téléphone, jusqu'à 1,7 sur grand écran ; réduite si la carte ne tiendrait pas dans 92 % de la hauteur (plutôt que de tasser son contenu).
	local fit = math.max(0.5, math.min(math.clamp(screenHeight / 480, 1, 1.7), screenHeight * 0.92 / options.height))
	local pop = new("UIScale", { Scale = 0.8 * fit }, card)
	TweenService:Create(pop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit })
		:Play()

	local inner = new("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 11) }, inner)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	EgyptUI.cornerOrnament(card, false, false)
	EgyptUI.cornerOrnament(card, true, false)
	EgyptUI.cornerOrnament(card, false, true)
	EgyptUI.cornerOrnament(card, true, true)

	EgyptUI.wingedSun(card, options.accent, options.accentLight)
	local cartouche = new("Frame", {
		Name = "Cartouche",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 42),
		Size = UDim2.fromOffset(250, 34),
		BackgroundColor3 = C.SAND,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, cartouche)
	new("UIStroke", { Color = options.accent, Thickness = 2.5 }, cartouche)
	new("UIGradient", { Color = ColorSequence.new(C.SAND_LIGHT, C.SAND_DARK), Rotation = 90 }, cartouche)
	new("TextLabel", {
		Name = "Title",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = C.INK,
		Text = options.title,
	}, cartouche)
	-- DÉCOR ÉGYPTIEN (ligne directrice commune avec le thème Classique : double filet d'or, bandeau-cartouche centré, icône au-dessus) : joints de grès en fond, frises de hiéroglyphes dorées
	-- en haut et en bas, ankh de part et d'autre du cartouche, deux pyramides en silhouette au pied de la carte.
	if EgyptUI.Theme ~= "egypt" then
		return gui, card, fit -- thème Classique : pas de motifs égyptiens
	end
	local sandstone = new("ImageLabel", {
		Name = "Sandstone",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_sandstone"),
		ImageColor3 = C.SAND_DARK,
		ImageTransparency = 0.92,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(64, 64),
		Active = false,
		ZIndex = 0,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, sandstone)
	for _, bottom in { false, true } do
		new("ImageLabel", {
			Name = if bottom then "FriezeBottom" else "FriezeTop",
			AnchorPoint = Vector2.new(0.5, if bottom then 1 else 0),
			Position = UDim2.new(0.5, 0, if bottom then 1 else 0, if bottom then -11 else 11),
			Size = UDim2.new(1, -64, 0, 12),
			BackgroundTransparency = 1,
			Image = Icons.get("tile_hiero"),
			ImageColor3 = C.GOLD,
			ImageTransparency = 0.45,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(48, 12),
			Active = false,
		}, card)
	end
	for _, side in { -1, 1 } do
		new("ImageLabel", {
			Name = "Ankh",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * 150, 0, 59),
			Size = UDim2.fromOffset(34, 34),
			BackgroundTransparency = 1,
			Image = Icons.get("eg_ankh"),
			Rotation = side * 8,
		}, card)
	end
	return gui, card, fit
end

return EgyptUI
