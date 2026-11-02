--!strict

-- Briques d'interface du THÈME DE BASE pour les écrans modaux que le thème égyptien ne couvre pas : même interface (mêmes fonctions et mêmes noms de couleurs) qu'EgyptUI, pour
-- qu'un écran comme la roulette d'ouverture des caisses choisisse son thème selon la caisse (caisse d'Égypte = thème égyptien ; caisse universelle = thème de base). Style de base du
-- jeu : panneau sombre arrondi à filet coloré, titre en jaune, boutons plats colorés (vert pour l'action principale, bleu pour le reste), sans ornement ni rayons.
-- Les fonctions neutres (gemme, dégradé, éclats, barre de boutons) sont reprises d'EgyptUI.

local TweenService = game:GetService("TweenService")

local EgyptUI = require(script.Parent.EgyptUI)

local BaseUI = {}

-- Mêmes noms que EgyptUI.Colors, valeurs du thème de base (les écrans écrivent `C.GOLD`, `C.SAND`… sans savoir quel thème est actif).
BaseUI.Colors = {
	NIGHT = Color3.fromRGB(24, 26, 34),
	LAPIS = Color3.fromRGB(80, 84, 100),
	LAPIS_LIGHT = Color3.fromRGB(104, 108, 126),
	GOLD = Color3.fromRGB(255, 215, 90),
	GOLD_LIGHT = Color3.fromRGB(255, 232, 150),
	GOLD_DARK = Color3.fromRGB(190, 150, 40),
	SAND = Color3.fromRGB(245, 245, 250),
	SAND_LIGHT = Color3.fromRGB(255, 255, 255),
	SAND_DARK = Color3.fromRGB(170, 174, 190),
	TURQUOISE = Color3.fromRGB(90, 140, 220),
	SILVER = Color3.fromRGB(200, 214, 236),
	SILVER_LIGHT = Color3.fromRGB(235, 242, 255),
	INK = Color3.fromRGB(24, 26, 34),
	TEXT = Color3.fromRGB(245, 245, 250),
}
local C = BaseUI.Colors
local new = EgyptUI.new

BaseUI.new = EgyptUI.new
BaseUI.vertical = EgyptUI.vertical
BaseUI.gem = EgyptUI.gem
BaseUI.sparkles = EgyptUI.sparkles
BaseUI.buttonBar = EgyptUI.buttonBar

local COLOR_BUY = Color3.fromRGB(46, 160, 87)
local COLOR_OPEN = Color3.fromRGB(90, 140, 220)

-- Un bouton plat arrondi : `primary` = vert, sinon bleu. `parent` a en général un UIListLayout horizontal.
function BaseUI.button(parent: Instance, label: string, primary: boolean, order: number, widthScale: number): TextButton
	local b = new("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(widthScale, -5, 1, 0),
		BackgroundColor3 = if primary then COLOR_BUY else COLOR_OPEN,
		Font = Enum.Font.GothamBlack,
		TextSize = 19,
		TextColor3 = C.TEXT,
		Text = label,
		TextWrapped = true,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
	return b
end

-- Carte modale de base : fond assombri, panneau sombre arrondi à filet de la couleur `accent`, titre jaune en haut. Rend (ScreenGui, carte, échelle). La disposition intérieure
-- (le contenu commence à 86 px du haut) est la même que celle d'EgyptUI.modal.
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
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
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
		BackgroundColor3 = C.NIGHT,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
	new("UIStroke", { Color = options.accent, Thickness = 3 }, card)
	local fit = math.max(0.5, math.min(math.clamp(screenHeight / 480, 1, 1.7), screenHeight * 0.92 / options.height))
	local pop = new("UIScale", { Scale = 0.85 * fit }, card)
	TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit })
		:Play()
	new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(16, 18),
		Size = UDim2.new(1, -32, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = C.GOLD,
		Text = options.title,
	}, card)
	return gui, card, fit
end

return BaseUI
