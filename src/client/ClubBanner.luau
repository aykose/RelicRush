--!strict

-- BANNIÈRE d'un Club : étendard à pointe, couleur et emblème tirés de son nom et de son tag. Rien à choisir ni à sauvegarder : le même Club a
-- la même bannière chez tout le monde, et elle change en direct pendant qu'on écrit le nom (ClubUI).

local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local LocaleFont = require(script.Parent.LocaleFont)

local new = BaseUI.new
local C = BaseUI.Colors

local ClubBanner = {}

local COLORS = { -- couleurs de peinture à l'huile
	Color3.fromRGB(38, 74, 158), -- bleu roi
	Color3.fromRGB(36, 110, 74), -- vert musée
	Color3.fromRGB(122, 52, 140), -- prune
	Color3.fromRGB(176, 76, 30), -- terre cuite
	Color3.fromRGB(22, 104, 120), -- bleu canard
	Color3.fromRGB(170, 36, 62), -- rubis
	Color3.fromRGB(64, 58, 78), -- ardoise
	Color3.fromRGB(150, 112, 28), -- vieil or
}
local EMBLEMS = { "crown", "amphora", "sword", "star", "gem", "pick", "bolt", "flask", "museum" }

local function pick(name: string, tag: string): (Color3, string)
	local hash = 7
	for _, byte in { string.byte(name .. "|" .. tag, 1, -1) } do
		hash = (hash * 31 + byte) % 1000003
	end
	return COLORS[hash % #COLORS + 1], EMBLEMS[hash // #COLORS % #EMBLEMS + 1]
end

-- Couleur claire du Club, lisible en texte (tag au-dessus de la tête).
function ClubBanner.textColor(name: string, tag: string): Color3
	return pick(name, tag):Lerp(Color3.new(1, 1, 1), 0.55)
end

-- `top` : milieu du haut de la bannière. Hauteur totale : 1,75 × `width`.
function ClubBanner.draw(parent: Instance, name: string, tag: string, top: UDim2, width: number): Frame
	local color, emblem = pick(name, tag)
	local height = width * 1.2
	local holder = new("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = top,
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, parent)
	-- Étendard : un rectangle, et un carré tourné dont la moitié basse fait la pointe. Trois fois : contour, dorure, tissu.
	local function cloth(grow: number, fill: Color3, z: number): (Frame, Frame)
		local side = (width + grow * 2) / math.sqrt(2)
		local point = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(side, side),
			Rotation = 45,
			BackgroundColor3 = fill,
			BorderSizePixel = 0,
			ZIndex = z,
		}, holder)
		local body = new("Frame", {
			Position = UDim2.fromOffset(-grow, -grow),
			Size = UDim2.new(1, grow * 2, 1, grow),
			BackgroundColor3 = fill,
			BorderSizePixel = 0,
			ZIndex = z,
		}, holder)
		return body, point
	end
	local line = math.max(2, width * 0.035)
	cloth(line + 2.5, C.OUTLINE, 1)
	cloth(line, C.BRASS, 2)
	local body = cloth(0, color, 3)
	body.BackgroundColor3 = Color3.new(1, 1, 1)
	new("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.22), color), Rotation = 90 }, body)
	ClassicUI.pattern(body, "diamond", Color3.new(1, 1, 1), 0.88, math.round(width * 0.25)).ZIndex = 4
	-- Hampe dorée, une boule à chaque bout.
	local rod = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, width * 0.22, 0, width * 0.09),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 6,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rod)
	new("UIGradient", { Color = ClassicUI.Theme.plate, Rotation = 90 }, rod)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, rod)
	for _, x in { 0, 1 } do
		local ball = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.5),
			Size = UDim2.fromOffset(width * 0.15, width * 0.15),
			BackgroundColor3 = C.BRASS_LIGHT,
			ZIndex = 7,
		}, rod)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ball)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, ball)
	end
	BaseUI.icon(holder, emblem, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.66, 0.55),
		ZIndex = 6,
	})
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.93),
		Size = UDim2.fromOffset(width * 0.9, width * 0.34),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = math.round(width * 0.3),
		TextColor3 = C.GOLD_LIGHT,
		Text = tag,
		ZIndex = 7,
	}, holder)
	new("UIStroke", { Color = C.OUTLINE, Thickness = math.max(1.5, width * 0.022) }, label)
	LocaleFont.playerText(label)
	if width >= 80 then -- seules les grandes bougent, comme au vent
		holder.Rotation = -1.2
		TweenService:Create(
			holder,
			TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Rotation = 1.2 }
		):Play()
	end
	return holder
end

return ClubBanner
