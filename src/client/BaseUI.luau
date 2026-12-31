--!strict

-- STYLE « CADRE DE TABLEAU » (choisi par le propriétaire le 2026-12-27, planche 2, B) : fenêtres en velours bordeaux, cadre et plaque de titre
-- dorés, boutons émaillés aux couleurs de peinture (vert, or, bordeaux, bleu marine, noyer), police ronde Fredoka One.
-- Palette, boutons, boutons ronds du HUD, aura, messages : tout est ici. Le cadre des fenêtres est dans ClassicUI.
-- Les Fouilles gardent EgyptUI ; ce module offre la même interface (modal, bouton, barre de boutons, gemme, éclats).

local TweenService = game:GetService("TweenService")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local EgyptUI = require(script.Parent.EgyptUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local BaseUI = {}

BaseUI.Colors = {
	WOOD = Color3.fromRGB(61, 12, 23), -- cartes sombres (roulette des caisses...)
	WOOD_LIGHT = Color3.fromRGB(109, 28, 44),
	BRASS = Color3.fromRGB(232, 182, 76), -- or : filets, remplissages (barres, pastilles) ; les contours épais utilisent OUTLINE
	BRASS_LIGHT = Color3.fromRGB(255, 225, 148),
	BRASS_DARK = Color3.fromRGB(138, 85, 22),
	BRONZE = Color3.fromRGB(150, 98, 40), -- boutons secondaires
	CREAM = Color3.fromRGB(255, 244, 216), -- cartels et texte
	CREAM_DARK = Color3.fromRGB(222, 200, 160),
	INK = Color3.fromRGB(58, 28, 8), -- texte SUR les boutons et cartes colorés (or, turquoise) ; sur le fond nuit des fenêtres, le texte est TEXT
	VELVET = Color3.fromRGB(125, 28, 46), -- alertes
	GREEN = Color3.fromRGB(44, 95, 65), -- actions positives
	LOCKED = Color3.fromRGB(104, 74, 66), -- indisponible
	MUTED = Color3.fromRGB(214, 186, 160),
	-- Mêmes noms que EgyptUI.Colors (les écrans partagés écrivent `C.GOLD`, `C.SAND`… sans savoir quel thème est actif) :
	NIGHT = Color3.fromRGB(62, 13, 24),
	LAPIS = Color3.fromRGB(84, 18, 31),
	LAPIS_LIGHT = Color3.fromRGB(125, 34, 51),
	GOLD = Color3.fromRGB(232, 182, 76),
	GOLD_LIGHT = Color3.fromRGB(255, 220, 132),
	GOLD_DARK = Color3.fromRGB(138, 85, 22),
	SAND = Color3.fromRGB(255, 244, 216),
	SAND_LIGHT = Color3.fromRGB(255, 249, 234),
	SAND_DARK = Color3.fromRGB(214, 186, 150),
	TURQUOISE = Color3.fromRGB(79, 138, 95),
	SILVER = Color3.fromRGB(226, 212, 204),
	SILVER_LIGHT = Color3.fromRGB(250, 240, 232),
	TEXT = Color3.fromRGB(255, 244, 216),
	-- Les noms gardent leur RÔLE d'origine (PARCH = fond des fenêtres, PARCH_LIGHT = cartes, BORDEAUX = couleur forte, FOREST = positif).
	PARCH = Color3.fromRGB(84, 18, 31), -- fond des fenêtres (velours)
	PARCH_DARK = Color3.fromRGB(46, 8, 16), -- rails de barres, creux
	PARCH_LIGHT = Color3.fromRGB(100, 26, 40), -- cartes posées sur le fond
	BORDEAUX = Color3.fromRGB(150, 38, 56), -- accent fort, carte VIP
	BORDEAUX_LIGHT = Color3.fromRGB(240, 104, 88), -- alerte, fermeture
	FOREST = Color3.fromRGB(110, 184, 120), -- vert doux : positif, lisible en texte sur le velours
	SEPIA = Color3.fromRGB(244, 204, 128), -- légendes (or doux)
	INK_SOFT = Color3.fromRGB(234, 206, 188), -- texte secondaire
	DISABLED = Color3.fromRGB(118, 86, 76), -- indisponible : bois terne
	BACKDROP = Color3.fromRGB(18, 4, 8), -- fond assombri derrière les fenêtres
	OUTLINE = Color3.fromRGB(42, 10, 16), -- contour de TOUT (panneaux, boutons, pastilles)
	YELLOW = Color3.fromRGB(232, 182, 76), -- or
	BLUE = Color3.fromRGB(59, 101, 156),
	PURPLE = Color3.fromRGB(126, 62, 112),
	ORANGE = Color3.fromRGB(214, 122, 54),
	WHITE = Color3.fromRGB(255, 255, 255),
	GUIDE = Color3.fromRGB(120, 235, 255), -- chevrons du chemin du tutoriel au sol : cyan néon, lisible sur parquet et marbre (le doré s'y perdait)
	HEADER = Color3.fromRGB(100, 26, 41), -- bandeau de titre des fenêtres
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

-- Transforme un titre (TextLabel) en plaque dorée à texte foncé, centrée.
function BaseUI.placard(label: TextLabel)
	label.BackgroundColor3 = C.GOLD
	label.BackgroundTransparency = 0
	label.TextColor3 = C.INK
	label.TextStrokeTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextXAlignment = Enum.TextXAlignment.Center
	if label:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, label)
	end
	BaseUI.brass(label, 1.5)
end

-- BOUTONS : trois tons par couleur (haut et bas du dégradé, épaisseur du bas) et la couleur du texte.
-- Les écrans gardent leurs noms de couleur (« vert », « laiton »...).
local RGB = Color3.fromRGB
type ButtonTheme = { top: Color3, bottom: Color3, lip: Color3, text: Color3, outlined: boolean }
local function theme(top: Color3, bottom: Color3, lip: Color3, textColor: Color3?): ButtonTheme
	return { top = top, bottom = bottom, lip = lip, text = textColor or C.TEXT, outlined = textColor == nil }
end
local THEMES: { [string]: ButtonTheme } = {
	green = theme(RGB(96, 200, 130), RGB(28, 122, 72), RGB(11, 74, 38)),
	gold = theme(RGB(255, 232, 164), RGB(214, 149, 43), RGB(138, 82, 16), RGB(58, 28, 8)),
	red = theme(RGB(224, 66, 92), RGB(140, 24, 48), RGB(78, 8, 24)),
	navy = theme(RGB(75, 135, 224), RGB(29, 63, 143), RGB(14, 32, 78)),
	wood = theme(RGB(160, 98, 56), RGB(92, 48, 25), RGB(54, 26, 12)),
	plum = theme(RGB(150, 80, 134), RGB(96, 42, 84), RGB(54, 20, 48)),
	off = theme(RGB(124, 82, 60), RGB(80, 50, 38), RGB(48, 28, 22), RGB(232, 208, 186)), -- indisponible
}
local KIND_TO_THEME = {
	bordeaux = "gold",
	bronze = "wood",
	laiton = "gold",
	vert = "green",
	velours = "red",
	bleu = "navy",
	violet = "plum",
	orange = "gold",
	creme = "navy",
	noyer = "wood",
	bois = "off",
}
local FONT = Enum.Font.FredokaOne

-- Un Sound par nom, créé une fois et rejoué (aucune instance par événement). Un nom sans identifiant dans Config/Sounds reste silencieux.
local cachedSounds: { [string]: Sound } = {}
local playCount: { [string]: number } = {}
-- Rend le Sound de ce nom (créé une seule fois, ce qui lance son chargement), ou nil. Appelé à l'avance, il évite un retard au premier son.
function BaseUI.loadSound(name: string): Sound?
	local id = (Sounds.Ids :: { [string]: string })[name]
	if id == nil then
		return nil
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
	return sound
end

function BaseUI.play(name: string)
	local ready = BaseUI.loadSound(name)
	if ready == nil then
		return
	end
	ready.TimePosition = 0
	ready.Volume = (Sounds.Volume :: { [string]: number })[name] or 0.5 -- un fondu a pu le baisser
	ready.PlaybackSpeed = (Sounds.Speed :: { [string]: number })[name] or 1
	ready:Play()
	local limit = (Sounds.MaxSeconds :: { [string]: number })[name]
	if limit ~= nil then
		playCount[name] = (playCount[name] or 0) + 1
		local mine = playCount[name]
		task.delay(limit, function()
			if playCount[name] ~= mine then
				return -- un nouveau déclenchement a relancé ce son entre-temps
			end
			local fade = (Sounds.FadeSeconds :: { [string]: number })[name]
			if fade ~= nil then
				TweenService:Create(ready, TweenInfo.new(fade), { Volume = 0 }):Play()
				task.wait(fade)
				if playCount[name] ~= mine then
					return
				end
			end
			ready:Stop()
		end)
	end
end

function BaseUI.playClick()
	BaseUI.play("click")
end

-- Survol : petit « pop » qui rebondit, et la face s'éclaire ; retour quand la souris part. Appui : le bouton s'enfonce.
local JUICE_TWEEN = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FACE_REST = Color3.fromRGB(236, 232, 230) -- la face est un peu voilée au repos pour pouvoir s'éclairer au survol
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
		local wide = button.AbsoluteSize.X > 170 -- un bouton large qui grossit de 10 % déborderait sur ses voisins
		local factor = if pressed then 0.94 elseif hovering then (if wide then 1.05 else 1.1) else 1
		local face = button:FindFirstChild("Face")
		if face ~= nil and face:IsA("GuiObject") then
			face.BackgroundColor3 = if hovering then Color3.new(1, 1, 1) else FACE_REST
		end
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

-- Le même rebond pour un bouton dessiné à la main (boutons de combat, cartes de gains, carte de la Fouille).
BaseUI.juice = addJuice

-- Habille un bouton EXISTANT : contour sombre, épaisseur en bas, face en dégradé. Un enfant est toujours dessiné AU-DESSUS du texte de son
-- parent : le texte est donc recopié dans deux étiquettes (« Ombre » puis « Texte ») et celui du bouton est invisible ; les écrans
-- continuent d'écrire `button.Text = ...`. Rappelable quand l'état change : les couches sont refaites.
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

local BUTTON_RADIUS = 13 -- px : plaque émaillée aux coins doux
function BaseUI.skinButton(button: GuiButton, kind: string)
	addJuice(button)
	local look = THEMES[KIND_TO_THEME[kind] or "gold"]
	for _, name in { "Biseau", "Face" } do
		local old = button:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	for _, child in button:GetChildren() do
		if child:IsA("UIGradient") or child:IsA("UIStroke") then
			child:Destroy()
		end
	end
	button.BackgroundColor3 = C.OUTLINE -- le fond du bouton est son contour
	button.BackgroundTransparency = 0
	button.AutoButtonColor = false
	-- Un bouton déjà rond (rayon en proportion) le reste ; tous les autres prennent l'arrondi du style.
	local corner = button:FindFirstChildOfClass("UICorner") or new("UICorner", {}, button)
	if corner.CornerRadius.Scale == 0 then
		corner.CornerRadius = UDim.new(0, BUTTON_RADIUS)
	end
	-- Un UIPadding du bouton décale aussi ses enfants : les couches compensent pour couvrir tout le bouton.
	local padding = button:FindFirstChildOfClass("UIPadding")
	local padLeft = if padding ~= nil then padding.PaddingLeft.Offset else 0
	local padRight = if padding ~= nil then padding.PaddingRight.Offset else 0
	local padTop = if padding ~= nil then padding.PaddingTop.Offset else 0
	local padBottom = if padding ~= nil then padding.PaddingBottom.Offset else 0
	local function layer(name: string, color: Color3, bottom: number): Frame
		local frame = new("Frame", {
			Name = name,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(3 - padLeft, 3 - padTop),
			Size = UDim2.new(1, padLeft + padRight - 6, 1, padTop + padBottom - 6 - bottom),
			ZIndex = 0, -- sous les icônes ajoutées par les écrans (ZIndex 1 par défaut)
			Active = false,
		}, button)
		new("UICorner", {
			CornerRadius = if corner.CornerRadius.Scale > 0
				then corner.CornerRadius
				else UDim.new(0, corner.CornerRadius.Offset - 3),
		}, frame)
		return frame
	end
	layer("Biseau", look.lip, 0)
	local face = layer("Face", FACE_REST, 5)
	new("UIGradient", { Color = ColorSequence.new(look.top, look.bottom), Rotation = 90 }, face)
	-- Filet clair sur le haut de la face, qui s'efface vers le bas.
	local shine = new("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = 1.5,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, face)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1) }, shine)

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
					Position = UDim2.new(0.5, 0, 0.5, y - 3), -- un UIPadding réduit DÉJÀ la zone des enfants : pas de compensation ici
					Size = UDim2.new(1, -12, 1, -10),
					Font = FONT,
					TextSize = 14,
					TextWrapped = button.TextWrapped,
					Text = button.Text,
					ZIndex = z,
					Active = false,
				}, button)
				new("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, made)
				return made
			end
			ombre = label("Ombre", 3, 2)
			texte = label("Texte", 4, 0)
		end
		local t = texte :: TextLabel
		local o = ombre :: TextLabel
		t.TextColor3 = look.text
		o.TextColor3 = C.OUTLINE
		o.Visible = look.outlined -- texte foncé sur l'or : ni contour ni ombre
		for _, label in { t, o } do
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = C.OUTLINE
				stroke.Enabled = look.outlined
			end
		end
		if created then
			syncLabels(button :: TextButton, t, o)
		end
	end
end

-- AURA : halo doré serré qui respire, réservé à LA chose importante de l'écran. `on` = false l'éteint.
function BaseUI.aura(button: GuiObject, on: boolean)
	local existing = button:FindFirstChild("Aura")
	if existing ~= nil then
		(existing :: any).Enabled = on
		return
	end
	if not on then
		return
	end
	local glow = new("UIShadow", {
		Name = "Aura",
		Color = Color3.fromRGB(255, 179, 38),
		BlurRadius = UDim.new(0, 14),
		Spread = UDim2.fromOffset(3, 3),
		Transparency = 0.05,
	}, button)
	TweenService:Create(
		glow,
		TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.55 }
	):Play()
end

-- BOUTON ROND du HUD : disque cerclé d'or, grande icône, nom dessous, pastille en haut à droite. Case de ROUND_WIDTH x ROUND_HEIGHT
-- (taille de conception : l'écran la réduit avec un UIScale sur le cadre porteur).
BaseUI.ROUND_WIDTH = 78
BaseUI.ROUND_HEIGHT = 92
export type RoundButton = {
	cell: Frame,
	button: TextButton,
	setLabel: (string) -> (),
	setBadge: (string?, Color3?) -> (),
	setKind: (string) -> (),
	setQuiet: (boolean) -> (), -- petit et sans cercle : une information, pas un appel à toucher
}
function BaseUI.roundButton(
	parent: Instance,
	options: { name: string, kind: string, icon: string, label: string, position: UDim2? }
): RoundButton
	local cell = new("Frame", {
		Name = options.name .. "Cell",
		Position = options.position or UDim2.new(),
		Size = UDim2.fromOffset(BaseUI.ROUND_WIDTH, BaseUI.ROUND_HEIGHT),
		BackgroundTransparency = 1,
	}, parent)
	local button = new("TextButton", {
		Name = options.name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 37),
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = C.OUTLINE,
		AutoButtonColor = false,
		Text = "",
	}, cell)
	local function disc(name: string, inset: number, z: number): Frame
		local frame = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -inset, 1, -inset),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = z,
			Active = false,
		}, button)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
		return frame
	end
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, button)
	local rim = disc("Cercle", 5, 0)
	new("UIGradient", { Color = require(script.Parent.ClassicUI).Theme.gilt, Rotation = 70 }, rim)
	local groove = disc("Filet", 15, 0)
	groove.BackgroundColor3 = C.OUTLINE
	local face = disc("Face", 18, 1)
	face.BackgroundColor3 = FACE_REST
	local gradient = new("UIGradient", { Rotation = 90 }, face)
	local picture = BaseUI.icon(button, options.icon, {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(54, 54),
		ZIndex = 2,
	})
	addJuice(button)
	local label = new("TextLabel", {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 16, 0, 24),
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 20,
		TextColor3 = C.TEXT,
		Text = options.label,
		ZIndex = 3,
	}, cell)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2.5 }, label)
	BaseUI.fit(label, 12)
	local badge = new("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -4),
		Size = UDim2.fromOffset(28, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = FONT,
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
		Visible = false,
		ZIndex = 4,
	}, cell)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badge)
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, badge)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)

	local function setKind(kind: string)
		local look = THEMES[KIND_TO_THEME[kind] or "gold"]
		gradient.Color = ColorSequence.new(look.top, look.bottom)
	end
	setKind(options.kind)
	return {
		cell = cell,
		button = button,
		setLabel = function(value: string)
			label.Text = value
		end,
		setBadge = function(value: string?, color: Color3?)
			badge.Visible = value ~= nil
			if value ~= nil then
				badge.Text = value
				badge.BackgroundColor3 = color or Color3.fromRGB(206, 48, 52)
			end
		end,
		setKind = setKind,
		setQuiet = function(quiet: boolean)
			button.BackgroundTransparency = if quiet then 1 else 0
			rim.Visible = not quiet
			groove.Visible = not quiet
			face.Visible = not quiet
			picture.Size = if quiet then UDim2.fromOffset(36, 36) else UDim2.fromOffset(54, 54)
			picture.Position = UDim2.fromScale(0.5, if quiet then 0.66 else 0.48) -- tout près du texte
			picture.ImageTransparency = if quiet then 0.25 else 0
			label.TextTransparency = if quiet then 0.15 else 0
		end,
	}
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

-- Panneau hors fenêtre : même velours et même cadre doré que les fenêtres.
function BaseUI.parchment(panel: GuiObject)
	local ClassicUI = require(script.Parent.ClassicUI)
	local T = ClassicUI.Theme
	panel.BackgroundColor3 = Color3.new(1, 1, 1) -- blanc : le dégradé donne la couleur
	panel.BackgroundTransparency = 0.04
	if panel:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	end
	new("UIGradient", { Color = ColorSequence.new(T.bodyLight, T.body), Rotation = 90 }, panel)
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
	props.Font = Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or C.SEPIA
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = Locale.upper(props.Text or "")
	return new("TextLabel", props, parent)
end

-- Pastille de rareté (Légendaire = orange, etc.) : capsule pleine, texte clair.
function BaseUI.pill(parent: Instance, props: { [string]: any }, color: Color3, text: string): TextLabel
	props.BackgroundColor3 = color
	props.BackgroundTransparency = 0
	props.Font = Enum.Font.FredokaOne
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
		Font = Enum.Font.FredokaOne,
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
		BackgroundColor3 = C.WHITE,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
	new("UIStroke", { Color = options.accent, Thickness = 3 }, card)
	EgyptUI.vertical(card, Color3.fromRGB(128, 34, 52), Color3.fromRGB(84, 17, 33)) -- velours, comme les fenêtres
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

-- Colle un élément du HUD au bord droit (hugRight) ou gauche (hugLeft) de l'écran (2026-12-27, demande du propriétaire). Un iPhone réserve ~60 px des DEUX côtés pour l'encoche,
-- même du côté où elle n'est pas : on entre dans cette bande, plus ou moins selon le côté de l'encoche. `apply` reçoit le décalage X à donner à
-- Position (négatif = marge vers l'intérieur) ; il est rappelé quand l'écran change ou tourne.
local EDGE_MARGIN = 6 -- px, écran sans encoche
local EDGE_CORNER = 20 -- px du vrai bord, encoche à gauche : seulement les coins ronds à éviter
local EDGE_NOTCH = 52 -- px du vrai bord, encoche à droite (ou orientation inconnue)
local function hugEdge(gui: ScreenGui, right: boolean, apply: (x: number) -> ())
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
		local orientation = playerGui.CurrentScreenOrientation
		if right then
			local inset = (probe.AbsolutePosition.X + probe.AbsoluteSize.X)
				- (gui.AbsolutePosition.X + gui.AbsoluteSize.X)
			local free = orientation == Enum.ScreenOrientation.LandscapeRight -- encoche à gauche
			apply(math.max(-EDGE_MARGIN, inset - (if free then EDGE_CORNER else EDGE_NOTCH)))
		else
			local inset = gui.AbsolutePosition.X - probe.AbsolutePosition.X
			local free = orientation == Enum.ScreenOrientation.LandscapeLeft -- encoche à droite
			apply(math.min(EDGE_MARGIN, (if free then EDGE_CORNER else EDGE_NOTCH) - inset))
		end
	end
	for _, source in { gui, probe } do
		source:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
		source:GetPropertyChangedSignal("AbsolutePosition"):Connect(update)
	end
	playerGui:GetPropertyChangedSignal("CurrentScreenOrientation"):Connect(update)
	update()
end

function BaseUI.hugRight(gui: ScreenGui, apply: (x: number) -> ())
	hugEdge(gui, true, apply)
end
function BaseUI.hugLeft(gui: ScreenGui, apply: (x: number) -> ())
	hugEdge(gui, false, apply)
end

-- Échelle des boutons ronds du HUD : la même à gauche et à droite.
function BaseUI.hudScale(gui: ScreenGui): number
	return math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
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

-- PILE DE GAUCHE : boutons ronds rangés du bas vers le haut, puis colonne suivante vers la droite quand la hauteur manque (téléphone).
-- Musée, Amis et Cadeaux de jeu (ordres 1 à 3) ont leur place à eux. Les autres (cadeau du jour, caisses, alarme) prennent la première place libre quand ils
-- apparaissent et la GARDENT tant qu'ils sont affichés : aucun bouton ne bouge quand un autre arrive ou part (retour du 2026-12-27).
local LEFT_FIXED = 3
type LeftCell = { holder: Frame, order: number, gui: ScreenGui, scale: UIScale, x: number, slot: number? }
local leftCells: { LeftCell } = {}
local LEFT_TOP = 58 -- px gardés en haut pour les boutons Roblox
-- Au-dessus du joystick, la MÊME hauteur sur tous les appareils : elle dépendait de la dernière entrée (doigt ou clavier) et la pile sautait.
local LEFT_BOTTOM = 138
local LEFT_GAP = 6
local function layoutLeft()
	-- Fenêtre ouverte : les cadeaux se cachent un moment, les autres boutons ne prennent pas leur place.
	if BaseUI.anyPanelOpen() then
		return
	end
	local taken: { [number]: boolean } = {}
	for _, cell in leftCells do
		if cell.order <= LEFT_FIXED then
			cell.slot = cell.order - 1
		elseif not cell.holder.Visible then
			cell.slot = nil
		end
		if cell.slot ~= nil then
			taken[cell.slot] = true
		end
	end
	for _, cell in leftCells do
		if not cell.holder.Visible then
			continue
		end
		local slot = cell.slot
		if slot == nil then
			slot = LEFT_FIXED
			while taken[slot] do
				slot += 1
			end
			taken[slot] = true
			cell.slot = slot
		end
		local scale = BaseUI.hudScale(cell.gui)
		cell.scale.Scale = scale
		local width, height = (BaseUI.ROUND_WIDTH + LEFT_GAP) * scale, (BaseUI.ROUND_HEIGHT + LEFT_GAP) * scale
		local rows = math.clamp(math.floor((cell.gui.AbsoluteSize.Y - LEFT_BOTTOM - LEFT_TOP) / height), 2, 4)
		cell.holder.Position = UDim2.new(0, cell.x + (slot // rows) * width, 1, -LEFT_BOTTOM - (slot % rows) * height)
	end
end
function BaseUI.stackLeft(gui: ScreenGui, name: string, order: number): Frame
	local holder = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(BaseUI.ROUND_WIDTH, BaseUI.ROUND_HEIGHT),
		BackgroundTransparency = 1,
	}, gui)
	local cell: LeftCell = { holder = holder, order = order, gui = gui, scale = new("UIScale", {}, holder), x = 6 }
	table.insert(leftCells, cell)
	table.sort(leftCells, function(a, c)
		return a.order < c.order
	end)
	BaseUI.hugLeft(gui, function(x)
		cell.x = x
		layoutLeft()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutLeft)
	-- Différé : un bouton caché puis remontré dans la même image garde sa place.
	holder:GetPropertyChangedSignal("Visible"):Connect(function()
		task.defer(layoutLeft)
	end)
	BaseUI.panelsChanged:Connect(function()
		task.defer(layoutLeft)
	end)
	return holder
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
