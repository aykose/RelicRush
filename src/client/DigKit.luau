--!strict

-- Briques communes de l'interface des Fouilles (2026-12-27) : la scène mise à l'échelle, les textes blancs à contour, les barres de vie, et la Fouille en cours.
-- Les écrans sont dessinés dans un repère de 1000 × 490 (celui de la maquette validée) ; `stage` l'adapte à la taille réelle de l'écran.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local BaseUI = require(script.Parent.BaseUI)

local new = BaseUI.new

local DigKit = {}

local player = Players.LocalPlayer
local WIDTH, HEIGHT = 1000, 490
local SCALE_MIN, SCALE_MAX = 0.6, 1.25

local digId = "Classic"
local listeners: { () -> () } = {}

-- La Fouille en cours, ou la dernière jouée (l'écran de fin s'affiche après la sortie).
function DigKit.digId(): string
	return digId
end

function DigKit.look(): DigLooks.DigLook
	return DigLooks.get(digId)
end

-- `listener` est appelé tout de suite, puis à chaque changement de Fouille.
function DigKit.onLook(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

local function sync()
	local value = player:GetAttribute("ExpeditionDig")
	if type(value) == "string" and value ~= digId then
		digId = value
		for _, listener in listeners do
			listener()
		end
	end
end
player:GetAttributeChangedSignal("ExpeditionDig"):Connect(sync)
sync()

-- Images des Fouilles chargées à l'avance, en arrière-plan : l'écran de départ ne reste que quelques secondes (vu vide en Play le 2026-12-27).
task.spawn(function()
	local images: { any } = {}
	for _, look in DigLooks.List do
		for _, name in { look.relic, look.boss, look.power, look.dodge } do
			table.insert(images, Icons.get(name))
		end
	end
	for _, name in { "question", "person", "gangue", "chest", "gem", "lock", "check", "tile_stripe" } do
		table.insert(images, Icons.get(name))
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, images)
end)

-- Cadre qui couvre tout `parent`, dont le contenu est mis à l'échelle de l'écran. Rend (cadre, échelle actuelle).
function DigKit.stage(gui: ScreenGui, parent: GuiObject?): (Frame, () -> number)
	local root =
		new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent or gui)
	local scale = new("UIScale", {}, root)
	local function fit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		scale.Scale = math.clamp(math.min(size.X / WIDTH, size.Y / HEIGHT), SCALE_MIN, SCALE_MAX)
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale) -- une fois réduit, le cadre fait exactement l'écran
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return root, function(): number
		return scale.Scale
	end
end

-- Texte blanc à contour sombre, lisible sans cadre derrière.
function DigKit.text(parent: Instance, props: { [string]: any }, outline: number?): (TextLabel, UIStroke)
	props.BackgroundTransparency = 1
	props.Font = Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	local label = new("TextLabel", props, parent)
	local stroke = new("UIStroke", { Color = DigKit.look().outline, Thickness = outline or 3 }, label)
	return label, stroke
end

export type Bar = { frame: Frame, set: (number) -> (), stroke: UIStroke }

DigKit.GOLD = Color3.fromRGB(255, 216, 96) -- titres
DigKit.RED = { Color3.fromRGB(255, 130, 115), Color3.fromRGB(199, 31, 43) }
DigKit.PURPLE = { Color3.fromRGB(192, 139, 240), Color3.fromRGB(107, 51, 176) }

-- Barre de vie simple : fond sombre, remplissage en dégradé, contour. `set` reçoit une part de 0 à 1.
function DigKit.bar(parent: Instance, props: { [string]: any }, colors: { Color3 }): Bar
	props.BackgroundColor3 = Color3.fromRGB(29, 8, 6)
	props.BorderSizePixel = 0
	local frame = new("Frame", props, parent)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, frame)
	local stroke = new("UIStroke", { Color = DigKit.look().outline, Thickness = 4 }, frame)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, frame)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	new("UIGradient", { Color = ColorSequence.new(colors[1], colors[2]), Rotation = 90 }, fill)
	return {
		frame = frame,
		stroke = stroke,
		set = function(fraction: number)
			local value = math.clamp(fraction, 0, 1)
			fill.Visible = value > 0
			fill.Size = UDim2.fromScale(value, 1)
		end,
	}
end

return DigKit
