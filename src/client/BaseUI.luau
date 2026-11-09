--!strict

-- THÈME DE BASE = THÈME « MUSÉE » (décision de l'utilisateur, 2026-11-02 : « c'est censé être un genre de musée, fais un truc dans le thème, un truc beau »). Le jeu est un musée de
-- reliques : on y retrouve du BOIS SOMBRE de noyer pour les panneaux, du LAITON pour les cadres, les filets et les boutons principaux, des CARTELS CRÈME à texte encre pour les titres
-- (comme la plaque d'une vitrine), un VERT de musée pour les actions positives et un VELOURS bordeaux pour les alertes. Simple et lisible sur mobile : des aplats francs, des
-- bordures nettes, pas d'icônes fines. Réservé à tout ce qui n'est PAS le thème égyptien (Fouilles et reliques gardent EgyptUI) : musée, boutons du HUD, portail, écran des caisses,
-- tutoriel, roulette d'une caisse hors Égypte.
--
-- Ce module offre (1) la palette et des petites fonctions de décor (bordure de laiton, cartel) utilisées par chaque écran de base, et (2) la même interface qu'EgyptUI pour les écrans
-- modaux qui changent de thème selon le contexte (modal, bouton, barre de boutons, dégradé, gemme, éclats).

local TweenService = game:GetService("TweenService")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local EgyptUI = require(script.Parent.EgyptUI)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local BaseUI = {}

BaseUI.Colors = {
	WOOD = Color3.fromRGB(14, 32, 56), -- cartes sombres (roulette des caisses...) : bleu nuit
	WOOD_LIGHT = Color3.fromRGB(24, 56, 94),
	BRASS = Color3.fromRGB(217, 162, 74), -- or : filets, remplissages (barres, pastilles) ; les contours épais utilisent OUTLINE
	BRASS_LIGHT = Color3.fromRGB(246, 207, 124),
	BRASS_DARK = Color3.fromRGB(168, 119, 20),
	BRONZE = Color3.fromRGB(150, 108, 44), -- boutons secondaires
	CREAM = Color3.fromRGB(243, 234, 214), -- cartels et texte
	CREAM_DARK = Color3.fromRGB(214, 200, 168),
	INK = Color3.fromRGB(5, 16, 28), -- texte SUR les boutons et cartes colorés (or, turquoise) ; sur le fond nuit des fenêtres, le texte est TEXT
	VELVET = Color3.fromRGB(128, 38, 52), -- alertes
	GREEN = Color3.fromRGB(36, 104, 78), -- actions positives
	LOCKED = Color3.fromRGB(86, 72, 62), -- indisponible
	MUTED = Color3.fromRGB(190, 176, 150),
	-- Mêmes noms que EgyptUI.Colors (les écrans partagés écrivent `C.GOLD`, `C.SAND`… sans savoir quel thème est actif) :
	NIGHT = Color3.fromRGB(14, 32, 56),
	LAPIS = Color3.fromRGB(24, 56, 94),
	LAPIS_LIGHT = Color3.fromRGB(40, 84, 130),
	GOLD = Color3.fromRGB(201, 162, 74),
	GOLD_LIGHT = Color3.fromRGB(236, 206, 132),
	GOLD_DARK = Color3.fromRGB(118, 86, 34),
	SAND = Color3.fromRGB(243, 234, 214),
	SAND_LIGHT = Color3.fromRGB(252, 247, 232),
	SAND_DARK = Color3.fromRGB(190, 176, 150),
	TURQUOISE = Color3.fromRGB(52, 128, 98),
	SILVER = Color3.fromRGB(200, 214, 236),
	SILVER_LIGHT = Color3.fromRGB(235, 242, 255),
	TEXT = Color3.fromRGB(243, 234, 214),
	-- PALETTE « MUSÉE CARTOON » (refonte 2026-11-06, d'après le PDF « UI Musée Roblox » de l'utilisateur) : panneaux crème-jaune, contours violet très foncé, boutons « bonbon » brillants.
	-- Les NOMS de la refonte précédente (PARCH, BORDEAUX, FOREST...) sont conservés : seuls les tons changent, pour que tous les écrans suivent d'un coup.
	-- MAQUETTE D « DÉCO COSTAUD » (2026-11-08, choisie par l'utilisateur) : fond de fenêtre bleu nuit, filets d'or, boutons épais or / turquoise / cornaline. Les noms de couleur gardent leur
	-- RÔLE (PARCH = fond des fenêtres, PARCH_LIGHT = cartes posées dessus, BORDEAUX = couleur forte, FOREST = positif) : seuls les tons changent.
	PARCH = Color3.fromRGB(11, 26, 46), -- fond des fenêtres (bleu nuit)
	PARCH_DARK = Color3.fromRGB(6, 15, 28), -- rails de barres, creux
	PARCH_LIGHT = Color3.fromRGB(16, 42, 71), -- cartes posées sur le fond
	BORDEAUX = Color3.fromRGB(192, 64, 42), -- cornaline : accent fort, carte VIP
	BORDEAUX_LIGHT = Color3.fromRGB(226, 80, 60), -- alerte, fermeture
	FOREST = Color3.fromRGB(31, 160, 144), -- turquoise : action positive
	SEPIA = Color3.fromRGB(214, 176, 108), -- légendes (or doux, lisible sur nuit)
	INK_SOFT = Color3.fromRGB(184, 200, 222), -- texte secondaire sur le fond nuit
	DISABLED = Color3.fromRGB(78, 98, 124), -- indisponible : acier
	BACKDROP = Color3.fromRGB(2, 8, 16), -- fond assombri derrière les fenêtres
	OUTLINE = Color3.fromRGB(5, 16, 28), -- contour de TOUT (panneaux, boutons, pastilles)
	YELLOW = Color3.fromRGB(217, 162, 74), -- or
	BLUE = Color3.fromRGB(70, 140, 220),
	PURPLE = Color3.fromRGB(110, 92, 200),
	ORANGE = Color3.fromRGB(240, 134, 56),
	WHITE = Color3.fromRGB(255, 255, 255),
	HEADER = Color3.fromRGB(16, 42, 71), -- bandeau de titre des fenêtres
}
local C = BaseUI.Colors
local new = EgyptUI.new

BaseUI.new = EgyptUI.new
BaseUI.vertical = EgyptUI.vertical
BaseUI.readable = EgyptUI.readable
BaseUI.gem = EgyptUI.gem
BaseUI.sparkles = EgyptUI.sparkles
BaseUI.buttonBar = EgyptUI.buttonBar

-- Contour NET d'un élément (le trait suit le bord, jamais le texte : mode Border). Style cartoon : le contour est TOUJOURS le violet très foncé (C.OUTLINE), épais ; une couleur
-- explicite autre que l'or (ex. vert d'un état « réclamable ») est respectée.
function BaseUI.brass(instance: Instance, thickness: number?, color: Color3?)
	local existing = instance:FindFirstChildOfClass("UIStroke")
	if existing ~= nil then
		existing:Destroy()
	end
	local tint = color
	if tint == nil or tint == C.BRASS or tint == C.BRASS_DARK or tint == C.BRASS_LIGHT then
		tint = C.OUTLINE
	end
	return new("UIStroke", {
		Color = tint,
		Thickness = math.max(2.5, (thickness or 2) * 1.3),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, instance)
end

-- Transforme un titre (TextLabel) en BANDEAU : plaque rose bonbon à texte blanc cerné de foncé, centrée.
function BaseUI.placard(label: TextLabel)
	label.BackgroundColor3 = C.BORDEAUX
	label.BackgroundTransparency = 0
	label.TextColor3 = C.WHITE
	label.TextStrokeColor3 = C.OUTLINE
	label.TextStrokeTransparency = 0.2
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Center
	if label:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, label)
	end
	BaseUI.brass(label, 1.5)
end

-- Boutons « bonbon » : aplat vif, reflet clair en haut (dégradé), contour foncé épais. Couleurs : « bordeaux »/« bronze » (rose, principal), « vert » (positif), « velours » (rouge, alerte),
-- « laiton » (jaune), « bleu », « violet », « orange », « creme » (secondaire clair), « bois » (indisponible). Les textes clairs sont cernés de foncé ; les textes sur jaune/crème sont foncés.
local CANDY = {
	bordeaux = { fill = Color3.fromRGB(232, 184, 96), light = true },
	bronze = { fill = Color3.fromRGB(232, 184, 96), light = true },
	laiton = { fill = Color3.fromRGB(232, 184, 96), light = true },
	vert = { fill = Color3.fromRGB(46, 192, 172), light = true },
	velours = { fill = Color3.fromRGB(226, 80, 60), light = false },
	bleu = { fill = Color3.fromRGB(70, 140, 220), light = false },
	violet = { fill = Color3.fromRGB(110, 92, 200), light = false },
	orange = { fill = Color3.fromRGB(240, 134, 56), light = true },
	creme = { fill = Color3.fromRGB(34, 70, 112), light = false },
	bois = { fill = Color3.fromRGB(78, 98, 124), light = false },
}
-- « Juice » des boutons (guide de style §3) : survol à la souris x1,05, appui x0,92 puis retour en 0,12 s. Passe par un UIScale (celui du bouton s'il en a déjà un : on part de son
-- échelle de base) ; posé UNE seule fois par bouton même si skinButton est rappelé. Les zones tactiles ne changent pas : seul l'affichage bouge.
local clickSound: Sound? = nil
function BaseUI.playClick()
	if clickSound == nil then
		clickSound = new("Sound", {
			Name = "UIClick",
			SoundId = Sounds.Ids.click,
			Volume = Sounds.Volume.click,
		}, SoundService)
	end
	local sound = clickSound :: Sound
	sound.TimePosition = 0
	sound:Play()
end

local JUICE_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function addJuice(button: GuiButton)
	if button:GetAttribute("Juiced") == true then
		return
	end
	button:SetAttribute("Juiced", true)
	local scale = button:FindFirstChildOfClass("UIScale") or new("UIScale", { Name = "Juice" }, button)
	local base = scale.Scale
	local hovering = false
	local pressed = false
	local function apply()
		local factor = if pressed then 0.92 elseif hovering then 1.05 else 1
		TweenService:Create(scale, JUICE_TWEEN, { Scale = base * factor }):Play()
	end
	button.MouseEnter:Connect(function()
		hovering = true
		apply()
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		pressed = false
		apply()
	end)
	button.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
		then
			pressed = true
			apply()
		end
	end)
	button.InputEnded:Connect(function()
		if pressed then
			pressed = false
			apply()
		end
	end)
	-- Son court à chaque clic (un seul Sound partagé, rejoué : pas d'instance créée par clic).
	button.Activated:Connect(function()
		BaseUI.playClick()
	end)
end

function BaseUI.skinButton(button: GuiButton, kind: string)
	addJuice(button)
	local def = CANDY[kind] or CANDY.bordeaux
	-- Un UIGradient teinterait AUSSI le texte du bouton : le reflet clair est un petit cadre translucide en haut (il ne reçoit pas les clics).
	button.BackgroundColor3 = def.fill
	for _, child in button:GetChildren() do
		if child.Name == "Shine" or child:IsA("UIGradient") then
			child:Destroy()
		end
	end
	-- Un UIPadding du bouton décale aussi ses enfants : le reflet compense pour couvrir toute la largeur.
	local padding = button:FindFirstChildOfClass("UIPadding")
	local padLeft = if padding ~= nil then padding.PaddingLeft.Offset else 0
	local padRight = if padding ~= nil then padding.PaddingRight.Offset else 0
	local shine = new("Frame", {
		Name = "Shine",
		Position = UDim2.fromOffset(5 - padLeft, 3),
		Size = UDim2.new(1, -10 + padLeft + padRight, 0.34, 0),
		BackgroundColor3 = C.WHITE,
		BackgroundTransparency = 0.8,
		Active = false,
		ZIndex = 0,
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, shine)
	if button:IsA("TextButton") then
		button.Font = Enum.Font.GothamBold
		if def.light then
			button.TextColor3 = C.INK
			button.TextStrokeTransparency = 1
		else
			button.TextColor3 = C.WHITE
			button.TextStrokeColor3 = C.OUTLINE
			button.TextStrokeTransparency = 0.25
		end
	end
	if button:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
	end
	BaseUI.brass(button, 1.5)
end

-- Une icône (image) : ImageLabel carré. `name` vient de Config/Icons.
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
function BaseUI.icon(parent: Instance, name: string, props: { [string]: any }?): ImageLabel
	local options = props or {}
	options.BackgroundTransparency = 1
	options.Image = Icons.get(name)
	options.ScaleType = options.ScaleType or Enum.ScaleType.Fit
	return new("ImageLabel", options, parent)
end

-- Fenêtre cartoon complète : panneau crème centré (mis à l'échelle de l'écran), bandeau de titre COLORÉ, pastille ronde d'icône qui déborde à gauche, bouton X rouge. Rend (panneau,
-- contenu, bouton X) ; le contenu commence sous le bandeau (y = 56). `dim` est le fond assombri cliquable déjà créé par l'écran (le panneau est posé dedans).
function BaseUI.window(
	dim: GuiObject,
	options: { width: number, height: number, title: string, icon: string, color: Color3 }
): (Frame, Frame, TextButton)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.width, options.height),
	}, dim)
	BaseUI.parchment(panel)
	local scale = new("UIScale", {}, panel)
	local function fit()
		local gui = dim:FindFirstAncestorOfClass("ScreenGui")
		local size = if gui ~= nil then gui.AbsoluteSize else Vector2.new(800, 400)
		-- marge pour la pastille d'icône qui déborde de 16 px en haut et à gauche
		scale.Scale = math.clamp(math.min(size.X * 0.92 / options.width, size.Y * 0.84 / options.height), 0.4, 2)
	end
	fit()
	local gui = dim:FindFirstAncestorOfClass("ScreenGui")
	if gui ~= nil then
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	end
	-- Ouverture « pop » (guide §3) : la fenêtre grandit de x0,85 à x1 en 0,22 s (Back) à chaque affichage du fond. Pas d'animation à la fermeture (immédiate, donc plus rapide que 0,15 s).
	dim:GetPropertyChangedSignal("Visible"):Connect(function()
		if dim.Visible then
			local target = scale.Scale
			scale.Scale = target * 0.85
			TweenService
				:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target })
				:Play()
		end
	end)
	local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.WHITE }, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, header)
	new("UIGradient", {
		Color = ColorSequence.new(C.HEADER:Lerp(Color3.new(1, 1, 1), 0.12), C.HEADER),
		Rotation = 90,
	}, header)
	local filler = new("Frame", {
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = C.WHITE,
		BorderSizePixel = 0,
	}, panel)
	new("UIGradient", {
		Color = ColorSequence.new(C.HEADER:Lerp(Color3.new(1, 1, 1), 0.12), C.HEADER),
		Rotation = 90,
		Offset = Vector2.new(0, -0.5),
	}, filler)
	new("Frame", {
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = C.BRASS,
		BorderSizePixel = 0,
	}, panel)
	new("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, -140, 0, 50),
		BackgroundTransparency = 1,
		Font = Enum.Font.Bodoni,
		TextSize = 28,
		TextColor3 = C.BRASS_LIGHT,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = options.title,
	}, panel)
	local badge = new("Frame", {
		Name = "Badge",
		Position = UDim2.fromOffset(-16, -16),
		Size = UDim2.fromOffset(62, 62),
		BackgroundColor3 = C.HEADER,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badge)
	BaseUI.brass(badge, 2)
	new(
		"UIStroke",
		{ Color = C.BRASS, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Name = "Ring" },
		badge
	)
	BaseUI.icon(badge, options.icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.68, 0.68),
	})
	local close = new("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0, 25),
		Size = UDim2.fromOffset(34, 34),
		TextSize = 20,
		Text = "X",
	}, panel)
	BaseUI.skinButton(close, "velours")
	local content = new("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 1, -56),
		BackgroundTransparency = 1,
	}, panel)
	return panel, content, close
end

-- Fenêtre cartoon : fond crème-jaune, gros contour foncé. Rend rien (le contenu se pose directement dans le panneau).
function BaseUI.parchment(panel: GuiObject)
	panel.BackgroundColor3 = C.PARCH
	if panel:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	end
	BaseUI.brass(panel, 2.5)
	-- Filet d'or franc à l'intérieur du contour : le « double filet » déco de la maquette D.
	local filet = new("Frame", {
		Name = "Filet",
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 1, -10),
		BackgroundTransparency = 1,
		Active = false,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, filet)
	new("UIStroke", { Color = C.BRASS, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, filet)
end

-- Texte qui RÉTRÉCIT pour tenir dans son cadre au lieu d'être coupé par « … » (noms longs en français, petits écrans). La taille actuelle du texte devient la taille maximale ; on ne
-- réduit QUE si le texte dépasse (TextScaled réduisait trop, même quand tout tenait).
function BaseUI.fit<T>(target: T, minSize: number?): T
	local label = target :: any
	local maxSize: number = label.TextSize
	local floor = minSize or 8
	label.TextTruncate = Enum.TextTruncate.None
	local function update()
		local width = label.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local size = maxSize
		label.TextSize = size
		while size > floor and label.TextBounds.X > width do
			size -= 1
			label.TextSize = size
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(update)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	return target
end

-- Petite capitale espacée (« CATALOGUE RAISONNÉ », « PRIX »…). Lisible sur parchemin par défaut.
function BaseUI.kicker(parent: Instance, props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.Font = Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or C.SEPIA
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = string.upper(props.Text or "")
	return new("TextLabel", props, parent)
end

-- Pastille de rareté (Légendaire = orange, etc.) : capsule pleine, texte clair.
function BaseUI.pill(parent: Instance, props: { [string]: any }, color: Color3, text: string): TextLabel
	props.BackgroundColor3 = color
	props.BackgroundTransparency = 0
	props.Font = Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or C.PARCH_LIGHT
	props.Text = text -- pas de string.upper : il ne met pas les accents en capitales (« LéGENDAIRE »)
	local label = new("TextLabel", props, parent)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, label)
	return label
end

-- Couleur de rareté lisible SUR PARCHEMIN : les teintes claires (Commune grise, Divine dorée…) sont assombries, les foncées restent telles quelles.
function BaseUI.onParchment(color: Color3): Color3
	local luminance = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	if luminance > 0.4 then
		return color:Lerp(Color3.new(0, 0, 0), math.clamp((luminance - 0.3) * 0.9, 0, 0.6))
	end
	return color
end

-- Filet fin d'or (séparateur de cartel). `props.Size` doit avoir une hauteur de 1.
function BaseUI.rule(parent: Instance, props: { [string]: any }): Frame
	props.BackgroundColor3 = C.BRASS
	props.BackgroundTransparency = props.BackgroundTransparency or 0.35
	props.BorderSizePixel = 0
	return new("Frame", props, parent)
end

-- Un bouton de modal (même signature qu'EgyptUI.button) : `primary` = laiton, sinon bronze. `parent` a en général un UIListLayout horizontal.
function BaseUI.button(parent: Instance, label: string, primary: boolean, order: number, widthScale: number): TextButton
	local b = new("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(widthScale, -5, 1, 0),
		Font = Enum.Font.GothamBlack,
		TextSize = 19,
		Text = label,
		TextWrapped = true,
	}, parent)
	BaseUI.skinButton(b, if primary then "laiton" else "bronze")
	return b
end

-- Carte modale du musée : fond assombri, panneau de noyer cerclé de laiton avec un second filet intérieur, titre sur un cartel crème centré. Rend (ScreenGui, carte, échelle).
-- Même disposition intérieure qu'EgyptUI.modal (le contenu commence à 86 px du haut).
function BaseUI.modal(
	name: string,
	playerGui: Instance,
	options: EgyptUI.CardOptions,
	_raysStrength: number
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
		BackgroundColor3 = Color3.fromRGB(14, 9, 6),
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	local camera = workspace.CurrentCamera
	local screenHeight = if camera ~= nil then camera.ViewportSize.Y else 400
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(options.width, options.height),
		BackgroundColor3 = C.WOOD,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
	new("UIStroke", { Color = options.accent, Thickness = 3 }, card)
	EgyptUI.vertical(card, C.WOOD_LIGHT, C.WOOD)
	local fit = math.max(0.5, math.min(math.clamp(screenHeight / 480, 1, 1.7), screenHeight * 0.92 / options.height))
	local pop = new("UIScale", { Scale = 0.85 * fit }, card)
	TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit })
		:Play()
	local inner = new("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, inner)
	new("UIStroke", { Color = C.BRASS_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	local title = new("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(280, 38),
		TextSize = 22,
		Text = options.title,
	}, card)
	BaseUI.placard(title)
	return gui, card, fit
end

-- Cache une interface pendant une expédition : UN signal d'attribut au lieu d'une boucle par image (audit performance 2026-11-05).
function BaseUI.hideInExpedition(gui: ScreenGui)
	local player = Players.LocalPlayer
	local function update()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end
	update()
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(update)
end

-- Quand une fenêtre plein écran (boutique, catalogue, saison, Rebirth) est ouverte, les boutons de menu du HUD se cachent : sinon ils la recouvrent (petit écran).
-- `name` identifie la fenêtre ; `dim` est son fond (Visible = ouverte) ; `hudButtons` sont les boutons de menu à cacher (le sien compris).
local panelOpen: { [string]: boolean } = {}
local hudButtonList: { GuiButton } = {}
local panelOpeners: { [string]: () -> () } = {}
local platesMode = Settings.UI.menuMode == "plates"
local function refreshHudButtons()
	local anyOpen = false
	for _, open in panelOpen do
		anyOpen = anyOpen or open
	end
	for _, button in hudButtonList do
		button.Visible = not anyOpen and not platesMode -- en mode plaques, ces boutons n'existent plus : on ouvre en marchant sur une plaque
	end
end
-- Écouteurs « une fenêtre vient de s'ouvrir » (le tutoriel s'en sert). `notifyPanelOpened` est aussi appelé par les écrans qui ne passent pas par bindPanel (la Faille).
local openedListeners: { (string) -> () } = {}
function BaseUI.onPanelOpened(listener: (string) -> ())
	table.insert(openedListeners, listener)
end
function BaseUI.notifyPanelOpened(name: string)
	for _, listener in openedListeners do
		task.spawn(listener, name)
	end
end

function BaseUI.bindPanel(name: string, dim: GuiObject, openButton: GuiButton, openFn: (() -> ())?)
	if openFn ~= nil then
		panelOpeners[name] = openFn
	end
	table.insert(hudButtonList, openButton)
	panelOpen[name] = dim.Visible
	dim:GetPropertyChangedSignal("Visible"):Connect(function()
		panelOpen[name] = dim.Visible
		refreshHudButtons()
		if dim.Visible then
			BaseUI.notifyPanelOpened(name)
		end
	end)
	refreshHudButtons()
end

-- Ouvre une fenêtre enregistrée (utilisé par les plaques au sol).
function BaseUI.openPanel(name: string)
	local open = panelOpeners[name]
	if open ~= nil then
		open()
	end
end

return BaseUI
