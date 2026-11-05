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

local EgyptUI = require(script.Parent.EgyptUI)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local BaseUI = {}

BaseUI.Colors = {
	WOOD = Color3.fromRGB(40, 29, 23), -- panneaux : noyer sombre
	WOOD_LIGHT = Color3.fromRGB(68, 50, 39),
	BRASS = Color3.fromRGB(201, 162, 74), -- cadres, filets, bouton principal
	BRASS_LIGHT = Color3.fromRGB(236, 206, 132),
	BRASS_DARK = Color3.fromRGB(118, 86, 34),
	BRONZE = Color3.fromRGB(150, 108, 44), -- boutons secondaires
	CREAM = Color3.fromRGB(243, 234, 214), -- cartels et texte
	CREAM_DARK = Color3.fromRGB(214, 200, 168),
	INK = Color3.fromRGB(38, 27, 19), -- texte sur crème et sur laiton
	VELVET = Color3.fromRGB(128, 38, 52), -- alertes
	GREEN = Color3.fromRGB(36, 104, 78), -- actions positives
	LOCKED = Color3.fromRGB(86, 72, 62), -- indisponible
	MUTED = Color3.fromRGB(190, 176, 150),
	-- Mêmes noms que EgyptUI.Colors (les écrans partagés écrivent `C.GOLD`, `C.SAND`… sans savoir quel thème est actif) :
	NIGHT = Color3.fromRGB(40, 29, 23),
	LAPIS = Color3.fromRGB(86, 72, 62),
	LAPIS_LIGHT = Color3.fromRGB(112, 94, 80),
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
	-- PALETTE « MUSÉE CLASSIQUE » (refonte 2026-11-05, d'après les maquettes de l'utilisateur) : parchemin, bordeaux, vert forêt, filet d'or.
	PARCH = Color3.fromRGB(245, 236, 219), -- fond des fenêtres (papier de cartel)
	PARCH_DARK = Color3.fromRGB(232, 220, 192), -- tuiles, rails de barre
	PARCH_LIGHT = Color3.fromRGB(252, 246, 232), -- cartes posées sur le parchemin
	BORDEAUX = Color3.fromRGB(90, 29, 43), -- bandeaux, boutons principaux
	BORDEAUX_LIGHT = Color3.fromRGB(139, 26, 43), -- alerte, action forte
	FOREST = Color3.fromRGB(31, 74, 62), -- action positive
	SEPIA = Color3.fromRGB(128, 98, 50), -- petites capitales, légendes (lisible sur parchemin)
	INK_SOFT = Color3.fromRGB(86, 66, 48), -- texte courant sur parchemin
	DISABLED = Color3.fromRGB(205, 196, 168),
	BACKDROP = Color3.fromRGB(18, 20, 16), -- fond assombri derrière les fenêtres
}
local C = BaseUI.Colors
local new = EgyptUI.new

BaseUI.new = EgyptUI.new
BaseUI.vertical = EgyptUI.vertical
BaseUI.readable = EgyptUI.readable
BaseUI.gem = EgyptUI.gem
BaseUI.sparkles = EgyptUI.sparkles
BaseUI.buttonBar = EgyptUI.buttonBar

-- Bordure de laiton NETTE sur un élément (le trait suit le bord, jamais le texte : mode Border).
function BaseUI.brass(instance: Instance, thickness: number?, color: Color3?)
	local existing = instance:FindFirstChildOfClass("UIStroke")
	if existing ~= nil then
		existing:Destroy()
	end
	return new("UIStroke", {
		Color = color or C.BRASS,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, instance)
end

-- Transforme un titre (TextLabel) en BANDEAU : plaque bordeaux à texte parchemin, serif, filet d'or, centrée.
function BaseUI.placard(label: TextLabel)
	label.BackgroundColor3 = C.BORDEAUX
	label.BackgroundTransparency = 0
	label.TextColor3 = C.PARCH
	label.Font = Enum.Font.Merriweather
	label.TextXAlignment = Enum.TextXAlignment.Center
	if label:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, label)
	end
	BaseUI.brass(label, 1.5)
end

-- Style de bouton (maquettes « musée classique ») : « bordeaux » (principal), « vert » (positif), « velours » (alerte forte), « creme » (secondaire à contour d'or), « laiton » (or),
-- « bois » (indisponible), « bronze » (= bordeaux, ancien nom). Capitales serif, filet d'or fin.
function BaseUI.skinButton(button: GuiButton, kind: string)
	local fill, text, stroke = C.BORDEAUX, C.BRASS_LIGHT, C.BRASS
	if kind == "laiton" then
		fill, text, stroke = C.BRASS, C.INK, C.BRASS_DARK
	elseif kind == "vert" then
		fill, text = C.FOREST, C.PARCH
	elseif kind == "velours" then
		fill, text = C.BORDEAUX_LIGHT, C.PARCH
	elseif kind == "creme" then
		fill, text = C.PARCH, C.INK
	elseif kind == "bois" then
		fill, text, stroke = C.DISABLED, C.SEPIA, C.BRASS_DARK
	end
	button.BackgroundColor3 = fill
	if button:IsA("TextButton") then
		button.TextColor3 = text
		button.Font = Enum.Font.Merriweather
		button.Text = string.upper(button.Text)
		button:GetPropertyChangedSignal("Text"):Connect(function()
			local upper = string.upper(button.Text)
			if button.Text ~= upper then
				button.Text = upper
			end
		end)
	end
	if button:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, button)
	end
	BaseUI.brass(button, 1.5, stroke)
end

-- Fenêtre « parchemin » : fond de parchemin, bordure d'or et second filet intérieur (cartel de musée). Rend le cadre intérieur (utile pour poser du contenu à 6 px du bord).
function BaseUI.parchment(panel: GuiObject)
	panel.BackgroundColor3 = C.PARCH
	if panel:FindFirstChildOfClass("UICorner") == nil then
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)
	end
	BaseUI.brass(panel, 2.5)
	local inner = new("Frame", {
		Name = "Filet",
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
		Active = false,
	}, panel)
	new("UIStroke", { Color = C.BRASS, Thickness = 1, Transparency = 0.25 }, inner)
end

-- Petite capitale espacée (« CATALOGUE RAISONNÉ », « PRIX »…). Lisible sur parchemin par défaut.
function BaseUI.kicker(parent: Instance, props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.Font = Enum.Font.Merriweather
	props.TextColor3 = props.TextColor3 or C.SEPIA
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = string.upper(props.Text or "")
	return new("TextLabel", props, parent)
end

-- Pastille de rareté (Légendaire = orange, etc.) : capsule pleine, texte clair.
function BaseUI.pill(parent: Instance, props: { [string]: any }, color: Color3, text: string): TextLabel
	props.BackgroundColor3 = color
	props.BackgroundTransparency = 0
	props.Font = Enum.Font.Merriweather
	props.TextColor3 = C.PARCH_LIGHT
	props.Text = string.upper(text)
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
