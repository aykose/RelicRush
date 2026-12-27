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
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local EgyptUI = require(script.Parent.EgyptUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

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
	GUIDE = Color3.fromRGB(120, 235, 255), -- chevrons du chemin du tutoriel au sol : cyan néon, lisible sur parquet et marbre (le doré s'y perdait)
	HEADER = Color3.fromRGB(16, 42, 71), -- bandeau de titre des fenêtres
}
local C = BaseUI.Colors
local new = EgyptUI.new

-- `new` des écrans : identique à EgyptUI.new, sauf que tout cadre posé sur la couleur « carte » (PARCH_LIGHT) reçoit le décor du thème Classique (dégradé lapis, rayures fines, contour franc) :
-- les cartes de tous les écrans suivent la même DA sans que chaque écran appelle le kit. (ClassicUI est chargé à l'appel : il dépend de BaseUI.)
BaseUI.new = function(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = EgyptUI.new(className, props, parent)
	if className == "Frame" and props.BackgroundColor3 == C.PARCH_LIGHT and (props.BackgroundTransparency or 0) < 1 then
		require(script.Parent.ClassicUI).skinCard(instance)
	end
	return instance
end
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

-- STYLE « STUD » (2026-11-09, skill stud-ui-clean-roblox, MIT) : boutons 3D à biseau, reflets en bandes dures, studs en filigrane, texte extrudé (copie sombre 2 px dessous). Chaque thème a
-- 5 couleurs : fond (dégradé clair → saturé), biseau (épaisseur du bas), bord (contour = fond du bouton), texte (contour du texte : teinte sombre, JAMAIS noir pur), reflet (bande sombre).
-- Les noms de couleurs des écrans (« vert », « laiton »…) sont conservés : seuls les rendus changent.
local function seq(...: Color3): ColorSequence
	local colors = { ... }
	local points = {}
	for i, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((i - 1) / math.max(#colors - 1, 1), color))
	end
	return ColorSequence.new(points)
end
local RGB = Color3.fromRGB
local STUD = {
	green = {
		fond = seq(RGB(243, 254, 85), RGB(174, 255, 0), RGB(72, 254, 0), RGB(50, 251, 16)),
		biseau = seq(RGB(8, 131, 6), RGB(16, 133, 7), RGB(22, 102, 10)),
		bord = RGB(15, 51, 4),
		texte = RGB(26, 36, 2),
		reflet = RGB(10, 58, 0),
	},
	red = {
		fond = seq(RGB(253, 2, 122), RGB(255, 0, 77), RGB(239, 2, 14)),
		biseau = seq(RGB(140, 0, 0), RGB(132, 2, 8), RGB(98, 4, 7)),
		bord = RGB(42, 4, 16),
		texte = RGB(38, 2, 10),
		reflet = RGB(0, 0, 0),
	},
	blue = {
		fond = seq(RGB(143, 227, 252), RGB(79, 180, 253), RGB(31, 142, 245), RGB(12, 120, 239)),
		biseau = seq(RGB(2, 68, 125), RGB(1, 72, 130), RGB(9, 58, 90)),
		bord = RGB(1, 46, 51),
		texte = RGB(2, 40, 38),
		reflet = RGB(0, 26, 64),
	},
	yellow = {
		fond = seq(RGB(255, 240, 130), RGB(255, 206, 50), RGB(255, 160, 0)),
		biseau = seq(RGB(170, 100, 0), RGB(120, 60, 0)),
		bord = RGB(60, 32, 0),
		texte = RGB(70, 40, 0),
		reflet = RGB(107, 74, 32),
	},
	purple = {
		fond = seq(RGB(226, 130, 255), RGB(170, 60, 255), RGB(120, 20, 230)),
		biseau = seq(RGB(90, 10, 150), RGB(60, 0, 110)),
		bord = RGB(30, 0, 50),
		texte = RGB(40, 0, 60),
		reflet = RGB(30, 0, 50),
	},
	gray = {
		fond = seq(RGB(230, 234, 240), RGB(190, 196, 206), RGB(150, 160, 176)),
		biseau = seq(RGB(90, 98, 110), RGB(60, 66, 76)),
		bord = RGB(30, 34, 40),
		texte = RGB(40, 44, 52),
		reflet = RGB(30, 34, 40),
	},
	orange = {
		fond = seq(RGB(254, 224, 130), RGB(241, 188, 92), RGB(248, 156, 56), RGB(251, 144, 48)),
		biseau = seq(RGB(183, 122, 8), RGB(122, 70, 0)),
		bord = RGB(77, 41, 0),
		texte = RGB(47, 42, 10),
		reflet = RGB(107, 74, 32),
	},
}
-- Nom de couleur d'un écran → thème Stud.
local KIND_TO_STUD = {
	bordeaux = "yellow",
	bronze = "yellow",
	laiton = "yellow",
	vert = "green",
	velours = "red",
	bleu = "blue",
	violet = "purple",
	orange = "orange",
	creme = "blue",
	bois = "gray",
}
BaseUI.StudThemes = STUD

local FONT_HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

-- Bandes de reflet DURES : un Frame blanc plein + un UIGradient dont la TRANSPARENCE saute de 1 à ~0,75 en un point (pas d'image). bands = { {début, fin, transparence}, ... }, 4 bandes max.
local function stripes(bands: { { number } }): NumberSequence
	local e = 0.001
	local points = { NumberSequenceKeypoint.new(0, 1) }
	for _, band in bands do
		table.insert(points, NumberSequenceKeypoint.new(band[1], 1))
		table.insert(points, NumberSequenceKeypoint.new(band[1] + e, band[3]))
		table.insert(points, NumberSequenceKeypoint.new(band[2], band[3]))
		table.insert(points, NumberSequenceKeypoint.new(band[2] + e, 1))
	end
	table.insert(points, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(points)
end
local STUD_WIDE = stripes({ { 0.326, 0.391, 0.74 }, { 0.538, 0.572, 0.76 }, { 0.641, 0.694, 0.79 } })
local STUD_THIN_DARK = stripes({ { 0.448, 0.494, 0.92 } })

-- Bandeaux de fenêtre (dégradés de la skill) ; la couleur passée par chaque écran choisit le thème.
local HEADER_THEMES = {
	blue = {
		fond = seq(RGB(124, 214, 255), RGB(58, 166, 255), RGB(26, 112, 238)),
		bord = RGB(8, 40, 100),
		texte = RGB(10, 22, 40),
		reflet = RGB(0, 26, 64),
	},
	purple = {
		fond = seq(RGB(206, 120, 255), RGB(150, 60, 240), RGB(105, 30, 200)),
		bord = RGB(40, 10, 90),
		texte = RGB(28, 8, 56),
		reflet = RGB(30, 0, 50),
	},
	gold = {
		fond = seq(RGB(255, 222, 80), RGB(255, 170, 30), RGB(245, 120, 10)),
		bord = RGB(110, 56, 0),
		texte = RGB(60, 30, 4),
		reflet = RGB(107, 74, 32),
	},
	pink = {
		fond = seq(RGB(255, 100, 180), RGB(255, 40, 110), RGB(225, 20, 60)),
		bord = RGB(100, 8, 40),
		texte = RGB(48, 4, 20),
		reflet = RGB(60, 10, 28),
	},
	green = {
		fond = seq(RGB(178, 255, 88), RGB(102, 222, 40), RGB(52, 176, 18)),
		bord = RGB(18, 80, 6),
		texte = RGB(12, 40, 4),
		reflet = RGB(10, 44, 2),
	},
}
local HEADER_BY_COLOR: { [Color3]: string } = {
	[C.BORDEAUX] = "pink",
	[C.BORDEAUX_LIGHT] = "pink",
	[C.FOREST] = "green",
	[C.PURPLE] = "purple",
	[C.YELLOW] = "gold",
	[C.ORANGE] = "gold",
	[C.BLUE] = "blue",
}

local function addReflection(parent: Instance, transparency: NumberSequence, color: Color3, z: number)
	local frame = new("Frame", {
		Name = "Reflets",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = z,
		Active = false,
	}, parent)
	new(
		"UIGradient",
		{ Color = ColorSequence.new(Color3.new(1, 1, 1)), Transparency = transparency, Rotation = 60.57 },
		frame
	)
end

local function innerLine(parent: Instance, name: string, inset: number, transparency: number)
	local frame = new("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -inset, 1, -inset),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 8,
		Active = false,
	}, parent)
	new("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = 1,
		Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, frame)
end

-- Un Sound par nom, créé une fois et rejoué (aucune instance par événement). Un nom sans identifiant dans Config/Sounds reste silencieux.
local cachedSounds: { [string]: Sound } = {}
local playCount: { [string]: number } = {}
function BaseUI.play(name: string)
	local id = (Sounds.Ids :: { [string]: string })[name]
	if id == nil then
		return
	end
	local sound = cachedSounds[name]
	if sound == nil then
		sound = new("Sound", {
			Name = "UI_" .. name,
			SoundId = id,
			Volume = (Sounds.Volume :: { [string]: number })[name] or 0.5,
		}, SoundService)
		cachedSounds[name] = sound :: Sound
	end
	local ready = sound :: Sound
	ready.TimePosition = 0
	ready.PlaybackSpeed = (Sounds.Speed :: { [string]: number })[name] or 1
	ready:Play()
	local limit = (Sounds.MaxSeconds :: { [string]: number })[name]
	if limit ~= nil then
		playCount[name] = (playCount[name] or 0) + 1
		local mine = playCount[name]
		task.delay(limit, function()
			if playCount[name] == mine then
				ready:Stop() -- seulement si aucun nouveau déclenchement n'a relancé ce son entre-temps
			end
		end)
	end
end

function BaseUI.playClick()
	BaseUI.play("click")
end

local JUICE_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function addJuice(button: GuiButton)
	if button:GetAttribute("Juiced") == true then
		return
	end
	button:SetAttribute("Juiced", true)
	-- UIScale grandit autour de l'AnchorPoint : un bouton à (0, 0) ne grossissait que vers la droite et le bas. Dans une liste ou une grille, le
	-- placement ignore l'AnchorPoint (vérifié), donc le centrer ne déplace rien et le bouton grossit des deux côtés.
	if
		button.AnchorPoint == Vector2.zero
		and button.Parent ~= nil
		and button.Parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
	then
		button.AnchorPoint = Vector2.new(0.5, 0.5)
	end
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

-- Habille un bouton EXISTANT en bouton Stud 3D. Un enfant est toujours dessiné AU-DESSUS du texte de son parent : le texte du bouton est donc recopié dans deux étiquettes (« Ombre » puis
-- « Texte », au-dessus des couches) et le texte propre du bouton est rendu invisible ; les écrans continuent d'écrire `button.Text = ...` comme avant. Rappelable : les couches sont refaites.
local function syncLabels(button: TextButton, texte: TextLabel, ombre: TextLabel)
	local function update()
		texte.Text = button.Text
		ombre.Text = button.Text
		texte.TextWrapped = button.TextWrapped
		ombre.TextWrapped = button.TextWrapped
		-- Bouton à texte automatique (TextScaled) : sa TextSize ne veut rien dire, on part du plafond de son UITextSizeConstraint (ou 20).
		local constraint = button:FindFirstChildOfClass("UITextSizeConstraint")
		local maxSize = if button.TextScaled
			then (if constraint ~= nil then constraint.MaxTextSize else 20)
			else math.max(button.TextSize, 8)
		local width = texte.AbsoluteSize.X
		local size = maxSize
		texte.TextSize = size
		if not button.TextWrapped and width > 0 then
			while size > 9 and texte.TextBounds.X > width do
				size -= 1
				texte.TextSize = size
			end
		end
		ombre.TextSize = size
	end
	button:GetPropertyChangedSignal("Text"):Connect(update)
	button:GetPropertyChangedSignal("TextSize"):Connect(update)
	texte:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

function BaseUI.skinButton(button: GuiButton, kind: string)
	addJuice(button)
	local theme = STUD[KIND_TO_STUD[kind] or "yellow"]
	-- anciennes couches (re-skin quand l'état change : « Acheter » → « Possédé »)
	for _, name in { "Shine", "Biseau", "Face", "Texte", "Ombre" } do
		local old = button:FindFirstChild(name)
		if old ~= nil and not (old:IsA("TextLabel") and (name == "Texte" or name == "Ombre")) then
			old:Destroy()
		end
	end
	for _, child in button:GetChildren() do
		if child:IsA("UIGradient") or child:IsA("UIStroke") then
			child:Destroy()
		end
	end
	button.BackgroundColor3 = theme.bord -- le fond du bouton est son contour de 2 px
	button.BackgroundTransparency = 0
	button.AutoButtonColor = false
	if button:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, button)
	end
	-- Un UIPadding du bouton décale aussi ses enfants : les couches compensent pour couvrir tout le bouton.
	local padding = button:FindFirstChildOfClass("UIPadding")
	local padLeft = if padding ~= nil then padding.PaddingLeft.Offset else 0
	local padRight = if padding ~= nil then padding.PaddingRight.Offset else 0
	local padTop = if padding ~= nil then padding.PaddingTop.Offset else 0
	local function cover(extraW: number, extraH: number, x: number, y: number): (UDim2, UDim2)
		return UDim2.new(1, extraW + padLeft + padRight, 1, extraH + padTop), UDim2.fromOffset(x - padLeft, y - padTop)
	end

	local lip = 5
	local biseau = new("Frame", {
		Name = "Biseau",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 0, -- sous les icônes ajoutées par les écrans (ZIndex 1 par défaut)
		Active = false,
	}, button)
	biseau.Size = UDim2.new(1, -4 + padLeft + padRight, 0, lip)
	biseau.Position = UDim2.new(0, 2 - padLeft, 1, -(lip + 2))
	new("UIGradient", { Color = theme.biseau, Rotation = 90 }, biseau)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, biseau)

	local face = new("CanvasGroup", {
		Name = "Face",
		BackgroundTransparency = 1,
		ZIndex = 0,
		Active = false,
	}, button)
	face.Size, face.Position = cover(-4, -9, 2, 2)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, face)
	local fond = new("Frame", {
		Name = "Fond",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
		Active = false,
	}, face)
	new("UIGradient", { Color = theme.fond, Rotation = 90 }, fond)
	addReflection(face, STUD_WIDE, Color3.new(1, 1, 1), 5)
	addReflection(face, STUD_THIN_DARK, theme.reflet, 5)
	innerLine(face, "LisereInterne1", 2, 0.3)
	innerLine(face, "LisereInterne2", 4, 0.72)
	new("Frame", {
		Name = "LueurBas",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		ZIndex = 8,
		Active = false,
	}, face)

	if button:IsA("TextButton") then
		button.TextTransparency = 1
		button.TextStrokeTransparency = 1
		local texte = button:FindFirstChild("Texte") :: TextLabel?
		local ombre = button:FindFirstChild("Ombre") :: TextLabel?
		local created = texte == nil or ombre == nil
		if created then
			local function label(name: string, z: number, y: number): TextLabel
				local made = new("TextLabel", {
					Name = name,
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, y - 3), -- un UIPadding réduit DÉJÀ la zone des enfants : pas de compensation ici (seules les couches du fond la compensent)
					Size = UDim2.new(1, -4, 1, -10),
					FontFace = FONT_HEAVY,
					TextSize = 14,
					TextColor3 = Color3.new(1, 1, 1),
					TextWrapped = button.TextWrapped,
					Text = button.Text,
					ZIndex = z,
					Active = false,
				}, button)
				new("UIStroke", { Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, made)
				return made
			end
			ombre = label("Ombre", 3, 2)
			texte = label("Texte", 4, 0)
		end
		local t = texte :: TextLabel
		local o = ombre :: TextLabel
		-- le texte et son ombre prennent la teinte sombre du thème ; le texte reste blanc
		local tStroke = t:FindFirstChildOfClass("UIStroke")
		local oStroke = o:FindFirstChildOfClass("UIStroke")
		if tStroke ~= nil then
			tStroke.Color = theme.texte
		end
		if oStroke ~= nil then
			oStroke.Color = theme.texte
		end
		o.TextColor3 = theme.texte
		if created then
			syncLabels(button :: TextButton, t, o)
		end
	end
	face.GroupTransparency = if kind == "bois" then 0.45 else 0 -- indisponible : la face s'estompe
end

-- Icône posée sur un bouton, CENTRÉE sur sa face (la face est remontée de 3 px par le biseau du bas : un centre à 0,5 pur la ferait paraître trop basse). `dx` décale à l'horizontale.
function BaseUI.buttonIcon(button: GuiObject, name: string, size: number, dx: number?): ImageLabel
	return BaseUI.icon(button, name, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, dx or 0, 0.5, -3),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 8,
	})
end

-- Décale le texte d'un bouton skinné (pour laisser la place d'une icône à gauche) : `left` px de marge à gauche, texte centré dans le reste.
function BaseUI.insetText(button: GuiObject, left: number)
	for _, name in { "Texte", "Ombre" } do
		local label = button:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			label.Size = UDim2.new(1, -4 - left, 1, -10)
			label.Position = UDim2.new(0.5, left / 2, label.Position.Y.Scale, label.Position.Y.Offset)
		end
	end
end

-- Une icône (image) : ImageLabel carré. `name` vient de Config/Icons.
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
	-- Thème Classique (2026-11-16) : toutes les fenêtres du jeu passent par le kit ClassicUI (cadre or, bandeau-cartel, icône 3D centrée). Chargé ici seulement : ClassicUI dépend de BaseUI.
	local ClassicUI = require(script.Parent.ClassicUI)
	return ClassicUI.window(
		dim,
		{ width = options.width, height = options.height, title = options.title, icon = options.icon, top = 46 }
	)
end

function BaseUI.legacyWindow(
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
	-- Bandeau Stud : dégradé de couleur, reflets durs, studs en filigrane, liseré clair en bas ; le titre est extrudé (copie sombre 2 px dessous).
	local headerTheme = HEADER_THEMES[HEADER_BY_COLOR[options.color] or "blue"]
	local header = new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, header)
	new("UIGradient", { Color = headerTheme.fond, Rotation = 90 }, header)
	addReflection(header, STUD_WIDE, Color3.new(1, 1, 1), 2)
	addReflection(header, STUD_THIN_DARK, headerTheme.reflet, 2)
	local headerStuds = new("ImageLabel", {
		Name = "Studs",
		BackgroundTransparency = 1,
		Image = Icons.get("stud_tile"),
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(56, 56),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Active = false,
	}, header)
	new("UIGradient", {
		Rotation = 55,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.55, 0.9),
			NumberSequenceKeypoint.new(1, 0.45),
		}),
	}, headerStuds)
	new("Frame", {
		Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = headerTheme.bord,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, header)
	local function titleLabel(name: string, y: number, color: Color3, z: number)
		local label = new("TextLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.new(1, -150, 0, 46),
			BackgroundTransparency = 1,
			FontFace = FONT_HEAVY,
			TextSize = 28,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = options.title,
			ZIndex = z,
		}, panel)
		new(
			"UIStroke",
			{ Color = headerTheme.texte, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual },
			label
		)
		return label
	end
	titleLabel("TitleShadow", 4, headerTheme.texte, 5)
	titleLabel("Title", 2, Color3.new(1, 1, 1), 6)
	-- Icône « autocollant » : grande, inclinée de -10°, elle déborde du coin haut gauche (plus de pastille ronde).
	local badge = new("Frame", {
		Name = "Badge",
		Position = UDim2.fromOffset(-20, -22),
		Size = UDim2.fromOffset(78, 78),
		BackgroundTransparency = 1,
		Rotation = -10,
		ZIndex = 7,
	}, panel)
	BaseUI.icon(badge, options.icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
	})
	local close = new("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0, 25),
		Size = UDim2.fromOffset(38, 38),
		TextSize = 24,
		Text = "X",
		ZIndex = 7,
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

-- Panneau « verre sombre » du style Stud : noir à 35 % de transparence, contour franc et un second cadre fin clair à l'intérieur ; le monde reste visible derrière.
function BaseUI.parchment(panel: GuiObject)
	-- Thème Classique : fond nuit rayé et cadre or à double filet (même cadre que les fenêtres).
	local ClassicUI = require(script.Parent.ClassicUI)
	local T = ClassicUI.Theme
	panel.BackgroundColor3 = T.body
	panel.BackgroundTransparency = 0.04
	if panel:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	end
	new("UIGradient", { Color = ColorSequence.new(T.bodyLight, T.body), Rotation = 90 }, panel)
	ClassicUI.pattern(panel, "stripe", T.cardLight, 0.93, 36)
	ClassicUI.frame(panel)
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

-- Couleur de rareté ou de mutation utilisée pour du TEXTE : les fonds sont bleu nuit, une couleur presque noire (Secrète, Du Vide) est éclaircie.
BaseUI.readable = EgyptUI.readable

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
-- Mémoire de défilement d'une liste reconstruite (retour du 2026-12-27 : « ne plus re-scroller depuis le haut à chaque vente »).
-- `redraw(mode, rebuild)` vide et remplit la liste SANS perdre la position ; chaque `mode` (onglet, liste, choix) garde la sienne.
-- `forget()` : repartir du haut (à l'ouverture de la fenêtre).
function BaseUI.scrollMemory(scroller: ScrollingFrame): { redraw: (string, () -> ()) -> (), forget: () -> () }
	local positions: { [string]: number } = {}
	local mode: string? = nil
	local token = 0
	local settling = false -- hauteur pas encore recalculée : la position lue maintenant serait fausse
	local memory = {}
	function memory.redraw(nextMode: string, rebuild: () -> ())
		if mode ~= nil and not settling then
			positions[mode] = scroller.CanvasPosition.Y
		end
		mode = nextMode
		local target = positions[nextMode] or 0
		-- La liste vide un instant ferait remonter la vue : la hauteur est bloquée le temps que la nouvelle soit calculée.
		-- CanvasSize est multiplié par les UIScale des parents, CanvasPosition est en pixels d'écran.
		local scale = 1
		local ancestor: Instance? = scroller
		while ancestor ~= nil and not ancestor:IsA("ScreenGui") do
			local uiScale = ancestor:FindFirstChildOfClass("UIScale")
			if uiScale ~= nil then
				scale *= uiScale.Scale
			end
			ancestor = ancestor.Parent
		end
		local height = math.max(scroller.AbsoluteCanvasSize.Y, target + scroller.AbsoluteWindowSize.Y)
		scroller.CanvasSize = UDim2.fromOffset(0, math.ceil(height / math.max(scale, 0.05)))
		settling = true
		token += 1
		local mine = token
		rebuild()
		scroller.CanvasPosition = Vector2.new(0, target)
		task.spawn(function()
			RunService.Heartbeat:Wait()
			RunService.Heartbeat:Wait()
			if mine == token then
				settling = false
				scroller.CanvasSize = UDim2.new() -- la hauteur automatique reprend ; le moteur ramène la vue si la liste a raccourci
			end
		end)
	end
	function memory.forget()
		positions = {}
		mode = nil
	end
	return memory
end

-- Colle un élément du HUD au bord DROIT de l'écran (2026-12-27, demande du propriétaire). Un iPhone réserve ~60 px des DEUX côtés pour l'encoche,
-- même du côté où elle n'est pas : on entre dans cette bande, plus ou moins selon le côté de l'encoche. `apply` reçoit le décalage X à donner à
-- Position (négatif = marge vers l'intérieur) ; il est rappelé quand l'écran change ou tourne.
local EDGE_MARGIN = 6 -- px, écran sans encoche
local EDGE_CORNER = 20 -- px du vrai bord, encoche à gauche : seulement les coins ronds à éviter
local EDGE_NOTCH = 52 -- px du vrai bord, encoche à droite (ou orientation inconnue)
function BaseUI.hugRight(gui: ScreenGui, apply: (x: number) -> ())
	gui.ClipToDeviceSafeArea = false -- sinon ce qui dépasse dans la bande est coupé
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local full = playerGui:FindFirstChild("FullScreenProbe") :: ScreenGui?
	if full == nil then
		full = new("ScreenGui", {
			Name = "FullScreenProbe", -- vide : sert seulement à mesurer l'écran entier
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.None,
		}, playerGui)
	end
	local probe = full :: ScreenGui
	local function update()
		local inset = (probe.AbsolutePosition.X + probe.AbsoluteSize.X) - (gui.AbsolutePosition.X + gui.AbsoluteSize.X)
		local notchLeft = playerGui.CurrentScreenOrientation == Enum.ScreenOrientation.LandscapeRight
		apply(math.max(-EDGE_MARGIN, inset - (if notchLeft then EDGE_CORNER else EDGE_NOTCH)))
	end
	for _, source in { gui, probe } do
		source:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
		source:GetPropertyChangedSignal("AbsolutePosition"):Connect(update)
	end
	playerGui:GetPropertyChangedSignal("CurrentScreenOrientation"):Connect(update)
	update()
end

function BaseUI.hideInExpedition(gui: ScreenGui)
	local player = Players.LocalPlayer
	local function update()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end
	update()
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(update)
end

-- Tutoriel fini ? Pendant le tutoriel, l'écran ne montre que l'étape en cours : ni Nuit des Voleurs, ni Tombeau, ni alarme, ni dynamite
-- (vu en Play le 2026-12-23 : un débutant lisait « Vole dans les vitrines ouvertes ! » avant d'avoir creusé un bloc).
function BaseUI.tutorialDone(): boolean
	local step = Players.LocalPlayer:GetAttribute("TutorialStep")
	return type(step) == "number" and step > #Tutorial.Steps
end

-- Quand une fenêtre plein écran (boutique, catalogue, saison, Rebirth) est ouverte, les boutons de menu du HUD se cachent : sinon ils la recouvrent (petit écran).
-- `name` identifie la fenêtre ; `dim` est son fond (Visible = ouverte) ; `hudButtons` sont les boutons de menu à cacher (le sien compris).
local panelOpen: { [string]: boolean } = {}
local hudButtonList: { GuiButton } = {}
local panelOpeners: { [string]: () -> () } = {}
local platesMode = Settings.UI.menuMode == "plates"
local panelsChangedEvent = Instance.new("BindableEvent")
-- Une fenêtre s'ouvre ou se ferme (le cadeau du jour s'en sert pour ne jamais s'ouvrir PAR-DESSUS une fenêtre déjà ouverte).
BaseUI.panelsChanged = panelsChangedEvent.Event
-- Bas de la pile de boutons en bas à gauche (Maison, puis Inviter, Cadeaux...). Retour du 2026-12-22 : « bouton Maison un peu plus
-- haut » ; sur téléphone il était sur la zone du joystick. Écran tactile : plus haut ; ailleurs : un peu plus haut qu'avant (-94).
function BaseUI.leftStackBottom(): number
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then -150 else -110
end

-- MANETTE VRAIMENT UTILISÉE (2026-12-27, demande du propriétaire). Roblox annonce « manette » dès qu'elle est BRANCHÉE : les touches
-- s'affichaient sans que personne n'y touche. On attend un appui (ou un stick poussé). Console : toujours vrai, il n'y a rien d'autre.
local inputChanged = Instance.new("BindableEvent")
local padUsed = GuiService:IsTenFootInterface()
local STICK_MIN = 0.4 -- un stick usé bouge un peu tout seul
local function padPreferred(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end
local function notePad(input: InputObject)
	if padUsed or not string.find(input.UserInputType.Name, "^Gamepad") then
		return
	end
	local stick = input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2
	if stick and Vector2.new(input.Position.X, input.Position.Y).Magnitude < STICK_MIN then
		return
	end
	padUsed = true
	inputChanged:Fire()
end
UserInputService.InputBegan:Connect(notePad)
UserInputService.InputChanged:Connect(notePad)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if not padPreferred() and not GuiService:IsTenFootInterface() then
		padUsed = false -- retour au doigt ou à la souris : il faudra rappuyer sur la manette
	end
	inputChanged:Fire()
end)

function BaseUI.usingGamepad(): boolean
	return padUsed and padPreferred()
end

-- Rappelle `callback` quand l'appareil utilisé change (tactile, clavier, manette) : textes, touches affichées, pile en bas à gauche.
function BaseUI.onPreferredInputChanged(callback: () -> ())
	inputChanged.Event:Connect(callback)
end

function BaseUI.anyPanelOpen(): boolean
	for _, open in panelOpen do
		if open then
			return true
		end
	end
	return false
end
local function refreshHudButtons()
	local anyOpen = BaseUI.anyPanelOpen()
	for _, button in hudButtonList do
		button.Visible = not anyOpen and not platesMode -- en mode plaques, ces boutons n'existent plus : on ouvre en marchant sur une plaque
	end
	panelsChangedEvent:Fire()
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
