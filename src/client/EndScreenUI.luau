--!strict

-- Écran de fin d'expédition (module 10), THÈME ÉGYPTE ANTIQUE : nuit de lapis-lazuli, or, sable et turquoise. Un cadre doré à double filet avec ornements aux coins, un soleil ailé en haut, le titre
-- dans un cartouche couleur sable, des rayons de lumière dorés qui tournent lentement derrière la carte et des éclats dorés qui montent quand on gagne. Les Fragments comptent jusqu'au total
-- (chiffre doré qui brille à la fin), le détail suit ligne par ligne, puis la caisse (dessinée en formes) et deux gros boutons : ouvrir la caisse, continuer. Rien n'est une image importée :
-- tout est dessiné en code (cadres, dégradés, formes), donc net à toutes les tailles d'écran. Le client n'invente rien : il affiche ce que RewardService lui envoie par RewardSummary,
-- récompense déjà versée. Aucune honte à la défaite : le ton reste encourageant (soleil argenté, pas de rouge).
--
-- Découpage : carte au centre (380 de large, 340 de haut au plus et jamais plus de 92 % de l'écran), fond assombri ; en haut le soleil ailé et le cartouche, au milieu le contenu défilant
-- (pour les très petits écrans), en bas les boutons. Fenêtre modale : rien d'autre n'est affiché en même temps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CrateUI = require(script.Parent.CrateUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- Palette égyptienne.
local NIGHT = Color3.fromRGB(12, 19, 42)
local LAPIS = Color3.fromRGB(28, 54, 112)
local GOLD = Color3.fromRGB(232, 188, 78)
local GOLD_LIGHT = Color3.fromRGB(255, 232, 150)
local GOLD_DARK = Color3.fromRGB(146, 100, 28)
local SAND = Color3.fromRGB(238, 216, 164)
local SAND_DARK = Color3.fromRGB(205, 175, 112)
local TURQUOISE = Color3.fromRGB(70, 200, 190)
local SILVER = Color3.fromRGB(200, 214, 236)
local INK = Color3.fromRGB(38, 26, 12) -- texte foncé sur le sable et l'or
local TEXT = Color3.fromRGB(246, 240, 224)

local COUNT_SECONDS = 1.1 -- durée du comptage des Fragments
local ROW_DELAY = 0.2 -- délai entre l'apparition de deux lignes
local BUTTON_HEIGHT = 50 -- cible tactile ample
local RAY_COUNT = 10

local EndScreenUI = {}

local player = Players.LocalPlayer
local current: ScreenGui? = nil

export type Summary = {
	outcome: string, -- "victory" ou autre
	base: number, -- Fragments de la fin d'expédition
	bonus: number, -- Fragments des coffres trouvés
	converted: number, -- Fragments reçus à la place d'une caisse (stock plein), 0 sinon
	crate: boolean, -- une caisse a été ajoutée au stock
}

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e9
end

-- Lecture prudente de ce que le serveur envoie : un champ manquant ou absurde ne doit jamais planter l'interface.
local function readSummary(payload: any): Summary?
	if type(payload) ~= "table" then
		return nil
	end
	local function whole(value: any): number
		return if finite(value) then math.max(0, math.floor(value)) else 0
	end
	return {
		outcome = if type(payload.outcome) == "string" then payload.outcome else "defeat",
		base = whole(payload.base),
		bonus = whole(payload.bonus),
		converted = whole(payload.converted),
		crate = payload.crate == true,
	}
end

function EndScreenUI.close()
	if current ~= nil then
		current:Destroy()
		current = nil
	end
end

-- ---------------------------------------------------------------- éléments décoratifs (dessinés en formes)

local function vertical(parent: Instance, top: Color3, bottom: Color3)
	return new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 }, parent)
end

-- Ornement d'un coin : deux traits dorés en équerre et un petit carré (motif de grecque), orienté selon le coin.
local function cornerOrnament(card: Instance, right: boolean, bottom: boolean)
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
		local b = new("Frame", {
			Position = UDim2.fromOffset(if right then 22 - x - width else x, if bottom then 22 - y - height else y),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = GOLD,
			BorderSizePixel = 0,
		}, holder)
		return b
	end
	bar(22, 3, 0, 0)
	bar(3, 22, 0, 0)
	bar(6, 6, 7, 7)
end

-- Gemme (fragment) : un losange turquoise bordé d'or avec un reflet.
local function gem(parent: Instance, size: number, position: UDim2, anchor: Vector2?): Frame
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
		BackgroundColor3 = TURQUOISE,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, diamond)
	new("UIStroke", { Color = GOLD, Thickness = 2 }, diamond)
	new(
		"UIGradient",
		{ Color = ColorSequence.new(Color3.fromRGB(150, 245, 235), Color3.fromRGB(30, 140, 150)), Rotation = 45 },
		diamond
	)
	return holder
end

-- Soleil ailé : disque doré et deux ailes en plumes étagées (formes simples, lisibles en petit).
local function wingedSun(parent: Instance, tint: Color3, tintLight: Color3)
	local emblem = new("Frame", {
		Name = "Emblem",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(150, 28),
		BackgroundTransparency = 1,
	}, parent)
	for _, side in { -1, 1 } do
		for index = 1, 4 do
			local width = 56 - (index - 1) * 11
			local feather = new("Frame", {
				AnchorPoint = Vector2.new(if side == -1 then 1 else 0, 0),
				Position = UDim2.new(0.5, side * 15, 0, 4 + (index - 1) * 5),
				Size = UDim2.fromOffset(width, 4),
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
	new("UIStroke", { Color = GOLD_DARK, Thickness = 2 }, disk)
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
local function chestIcon(parent: Instance, position: UDim2): Frame
	local holder =
		new("Frame", { Position = position, Size = UDim2.fromOffset(44, 36), BackgroundTransparency = 1 }, parent)
	local body = new("Frame", {
		Position = UDim2.fromOffset(2, 12),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = Color3.fromRGB(164, 108, 40),
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, body)
	new("UIStroke", { Color = GOLD_DARK, Thickness = 2 }, body)
	local lid = new("Frame", {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(44, 14),
		BackgroundColor3 = GOLD,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, lid)
	new("UIStroke", { Color = GOLD_DARK, Thickness = 2 }, lid)
	vertical(lid, GOLD_LIGHT, GOLD)
	local band = new("Frame", {
		Position = UDim2.fromOffset(18, 2),
		Size = UDim2.fromOffset(8, 32),
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
	}, holder)
	vertical(band, GOLD_LIGHT, GOLD_DARK)
	local lock = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(22, 17),
		Size = UDim2.fromOffset(9, 9),
		Rotation = 45,
		BackgroundColor3 = TURQUOISE,
	}, holder)
	new("UIStroke", { Color = GOLD_DARK, Thickness = 1.5 }, lock)
	return holder
end

-- Rayons de lumière dorés derrière la carte : des faisceaux fins dont l'opacité s'efface vers les extrémités, qui tournent lentement.
local function rays(gui: ScreenGui, color: Color3, strength: number)
	local container = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1400, 1400),
		BackgroundTransparency = 1,
	}, gui)
	for index = 1, RAY_COUNT do
		local beam = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if index % 2 == 0 then 46 else 26, 1400),
			Rotation = index * (180 / RAY_COUNT),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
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
	local spin = TweenService:Create(
		container,
		TweenInfo.new(60, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = 360 }
	)
	spin:Play()
	return container
end

-- Éclats dorés qui montent depuis le bas de la carte (victoire seulement), pendant quelques secondes.
local function sparkles(gui: ScreenGui, card: Frame, fit: number)
	task.spawn(function()
		local rng = Random.new()
		for _ = 1, 28 do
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
				BackgroundColor3 = if rng:NextInteger(0, 2) == 0 then GOLD_LIGHT else GOLD,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 5,
			}, gui)
			local rise = rng:NextInteger(120, 230)
			local tween = TweenService:Create(
				shard,
				TweenInfo.new(rng:NextNumber(1.3, 2.1), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{
					Position = shard.Position - UDim2.fromOffset(rng:NextInteger(-40, 40), rise),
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

-- ---------------------------------------------------------------- l'écran

function EndScreenUI.show(payload: any)
	local summary = readSummary(payload)
	if summary == nil then
		return
	end
	EndScreenUI.close()
	local victory = summary.outcome == "victory"
	local total = summary.base + summary.bonus + summary.converted
	local accent = if victory then GOLD else SILVER
	local accentLight = if victory then GOLD_LIGHT else Color3.fromRGB(235, 242, 255)

	local gui = new("ScreenGui", {
		Name = "EndScreenGui",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, -- un enfant est toujours dessiné AU-DESSUS de son parent ; ne jamais donner à un parent un ZIndex plus haut que ses enfants
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	current = gui

	-- Fond assombri teinté de nuit : bloque aussi les touches pendant que la fenêtre est ouverte.
	new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(5, 8, 20),
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	rays(gui, accent, if victory then 0.12 else 0.05)

	-- Carte : jamais plus haute que 92 % de l'écran (un téléphone en paysage n'a que ~380 pixels de haut).
	local camera = workspace.CurrentCamera
	-- Hauteur selon le contenu (total + base + bonus éventuel + caisse ou conversion éventuelle), plafonnée à 340 et à 92 % de l'écran : pas de grand vide quand il y a peu de lignes.
	local contentHeight = 50
		+ 33
		+ (if summary.bonus > 0 then 33 else 0)
		+ (if summary.crate then 51 elseif summary.converted > 0 then 45 else 0)
	local wanted = 86 + contentHeight + BUTTON_HEIGHT + 40
	local cardHeight = math.min(340, wanted, math.floor((if camera ~= nil then camera.ViewportSize.Y else 400) * 0.92))
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, cardHeight),
		BackgroundColor3 = LAPIS,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, card)
	new("UIStroke", { Color = accent, Thickness = 3 }, card)
	new("UISizeConstraint", { MaxSize = Vector2.new(420, 420) }, card)
	new("UIGradient", { Color = ColorSequence.new(LAPIS, NIGHT), Rotation = 90 }, card)
	local screenHeight = if camera ~= nil then camera.ViewportSize.Y else 400
	local fit = math.clamp(screenHeight / 480, 1, 1.7) -- téléphone en paysage : 1 ; grand écran : jusqu'à 1,7
	local pop = new("UIScale", { Scale = 0.8 * fit }, card)
	TweenService:Create(pop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit })
		:Play()

	-- Second filet intérieur et ornements des quatre coins.
	local inner = new("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 11) }, inner)
	new("UIStroke", { Color = GOLD_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	cornerOrnament(card, false, false)
	cornerOrnament(card, true, false)
	cornerOrnament(card, false, true)
	cornerOrnament(card, true, true)

	-- Soleil ailé et titre dans un cartouche couleur sable.
	wingedSun(card, accent, accentLight)
	local cartouche = new("Frame", {
		Name = "Cartouche",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 42),
		Size = UDim2.fromOffset(250, 34),
		BackgroundColor3 = SAND,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, cartouche)
	new("UIStroke", { Color = accent, Thickness = 2.5 }, cartouche)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(250, 236, 196), SAND_DARK), Rotation = 90 }, cartouche)
	new("TextLabel", {
		Name = "Title",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.Antique,
		TextSize = 26,
		TextColor3 = INK,
		Text = if victory then text("end.victory") else text("end.over"),
	}, cartouche)
	-- Le titre est lu par les tests sous card.Title : un alias vers le même texte.
	card:SetAttribute("TitleText", if victory then text("end.victory") else text("end.over"))

	-- Boutons en bas (hors du défilement : toujours atteignables).
	local buttons = new("Frame", {
		Name = "Buttons",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 34, 1, -24),
		Size = UDim2.new(1, -68, 0, BUTTON_HEIGHT),
		BackgroundTransparency = 1,
	}, card)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, buttons)
	-- Un bouton = un cadre qui porte le décor (dégradé, bordure) + un bouton TRANSPARENT par-dessus qui porte le texte : un dégradé posé sur le bouton lui-même
	-- teinterait aussi son texte (il devenait terne).
	local function button(label: string, primary: boolean, order: number, widthScale: number): TextButton
		local face = new("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(widthScale, -5, 1, 0),
			BackgroundColor3 = if primary then GOLD else LAPIS,
		}, buttons)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, face)
		new("UIStroke", { Color = if primary then GOLD_DARK else GOLD, Thickness = 2 }, face)
		if primary then
			vertical(face, GOLD_LIGHT, GOLD)
		else
			vertical(face, Color3.fromRGB(46, 78, 150), LAPIS)
		end
		return new("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextSize = 19,
			TextColor3 = if primary then INK else SAND,
			Text = label,
			TextWrapped = true,
		}, face)
	end
	if summary.crate then
		local open = button(text("end.openCrate"), true, 1, 0.5)
		open.Activated:Connect(function()
			EndScreenUI.close()
			CrateUI.open()
		end)
	end
	local continueButton = button(text("end.continue"), not summary.crate, 2, if summary.crate then 0.5 else 1)
	continueButton.Activated:Connect(EndScreenUI.close)

	-- Contenu défilant : les lignes apparaissent l'une après l'autre.
	local scroller = new("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(18, 86),
		Size = UDim2.new(1, -36, 1, -86 - BUTTON_HEIGHT - 36),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = GOLD,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromScale(0, 0),
	}, card)
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, scroller)

	-- Tout ce qui doit apparaître en fondu est enregistré avec sa transparence finale.
	local reveals: { { Instance } } = {}
	local function fadeIn(group: { Instance }, ...: Instance)
		for _, instance in { ... } do
			table.insert(group, instance)
		end
	end
	local function hidden(instance: Instance, property: string, finalValue: number)
		instance:SetAttribute("Final" .. property, finalValue);
		(instance :: any)[property] = 1
	end
	local function row(height: number, panel: boolean): (Frame, { Instance })
		local frame = new("Frame", {
			LayoutOrder = #reveals + 1,
			Size = UDim2.new(1, -4, 0, height),
			BackgroundColor3 = NIGHT,
			BackgroundTransparency = 1,
		}, scroller)
		local group: { Instance } = {}
		table.insert(reveals, group)
		if panel then
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
			local stroke = new("UIStroke", { Color = GOLD, Thickness = 1.5, Transparency = 1 }, frame)
			stroke:SetAttribute("FinalTransparency", 0.35)
			hidden(frame, "BackgroundTransparency", 0.2)
			fadeIn(group, frame, stroke)
		end
		return frame, group
	end
	local function label(
		parent: Instance,
		group: { Instance },
		textValue: string,
		size: number,
		color: Color3,
		align: Enum.TextXAlignment,
		font: Enum.Font?
	): TextLabel
		local l = new("TextLabel", {
			Size = UDim2.new(1, -20, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			Font = font or Enum.Font.GothamBold,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = align,
			TextWrapped = true,
			Text = textValue,
		}, parent)
		hidden(l, "TextTransparency", 0)
		fadeIn(group, l)
		return l
	end

	-- Total des Fragments : le gros chiffre doré qui compte jusqu'à sa valeur, avec une gemme.
	local totalRow, totalGroup = row(50, true)
	local icon = gem(totalRow, 26, UDim2.new(0, 10, 0.5, 0))
	for _, d in icon:GetDescendants() do
		if d:IsA("Frame") then
			d:SetAttribute("FinalBackgroundTransparency", 0)
			d.BackgroundTransparency = 1
			fadeIn(totalGroup, d)
		elseif d:IsA("UIStroke") then
			d:SetAttribute("FinalTransparency", 0)
			d.Transparency = 1
			fadeIn(totalGroup, d)
		end
	end
	local totalLabel = label(totalRow, totalGroup, text("end.fragments"), 19, SAND, Enum.TextXAlignment.Left)
	totalLabel.Position = UDim2.fromOffset(44, 0)
	totalLabel.Size = UDim2.new(0.5, -40, 1, 0)
	local totalNumber =
		label(totalRow, totalGroup, "+0", 36, Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	totalNumber.Size = UDim2.new(0.6, -14, 1, 0)
	totalNumber.Position = UDim2.fromScale(0.4, 0)
	local shine = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD),
			ColorSequenceKeypoint.new(0.5, GOLD_LIGHT),
			ColorSequenceKeypoint.new(1, GOLD),
		}),
		Offset = Vector2.new(-1.2, 0),
	}, totalNumber)
	new("UIStroke", { Color = GOLD_DARK, Thickness = 1.5 }, totalNumber)

	-- Détail : récompense de base, bonus des coffres (trait fin doré dessous).
	local function detail(key: string, amount: number)
		local frame, group = row(28, false)
		label(frame, group, text(key), 17, SAND, Enum.TextXAlignment.Left)
		label(frame, group, "+" .. amount, 20, GOLD_LIGHT, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
		local line = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, 0),
			Size = UDim2.new(1, -20, 0, 1),
			BackgroundColor3 = GOLD,
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
		}, frame)
		line:SetAttribute("FinalBackgroundTransparency", 0.65)
		fadeIn(group, line)
	end
	detail(if victory then "end.baseVictory" else "end.baseOver", summary.base)
	if summary.bonus > 0 then
		detail("end.bonusChests", summary.bonus)
	end

	-- Caisse : obtenue (coffre doré dessiné), ou convertie en Fragments.
	local chestRow: Frame? = nil
	if summary.crate then
		local frame, group = row(46, true)
		chestRow = frame
		local chest = chestIcon(frame, UDim2.fromOffset(8, 5))
		for _, d in chest:GetDescendants() do
			if d:IsA("Frame") then
				d:SetAttribute("FinalBackgroundTransparency", 0)
				d.BackgroundTransparency = 1
				fadeIn(group, d)
			elseif d:IsA("UIStroke") then
				d:SetAttribute("FinalTransparency", 0)
				d.Transparency = 1
				fadeIn(group, d)
			end
		end
		local name = label(frame, group, text("crate.egypt"), 18, TEXT, Enum.TextXAlignment.Left)
		name.Position = UDim2.fromOffset(62, 0)
		name.Size = UDim2.new(1, -140, 1, 0)
		label(frame, group, "+1", 24, GOLD_LIGHT, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	elseif summary.converted > 0 then
		local frame, group = row(40, false)
		label(frame, group, text("end.converted", summary.converted), 15, SAND_DARK, Enum.TextXAlignment.Left)
	end

	if victory then
		sparkles(gui, card, fit)
	end

	-- Animation : chaque groupe apparaît en fondu l'un après l'autre ; le total compte pendant ce temps, puis brille.
	task.spawn(function()
		task.wait(0.3)
		for index, group in reveals do
			if gui.Parent == nil then
				return
			end
			for _, instance in group do
				local info = TweenInfo.new(0.25)
				local goal: { [string]: any } = {}
				for _, property in { "BackgroundTransparency", "TextTransparency", "Transparency" } do
					local final = instance:GetAttribute("Final" .. property)
					if final ~= nil then
						goal[property] = final
					end
				end
				if next(goal) ~= nil then
					TweenService:Create(instance, info, goal):Play()
				end
			end
			if index == 1 then
				task.spawn(function()
					local startedAt = os.clock()
					while gui.Parent ~= nil do
						local fraction = math.clamp((os.clock() - startedAt) / COUNT_SECONDS, 0, 1)
						local eased = 1 - (1 - fraction) * (1 - fraction)
						totalNumber.Text = "+" .. math.floor(total * eased + 0.5)
						if fraction >= 1 then
							break
						end
						task.wait()
					end
					if gui.Parent ~= nil then
						-- Reflet qui traverse le chiffre une fois le total atteint.
						TweenService
							:Create(shine, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Offset = Vector2.new(1.2, 0) })
							:Play()
					end
				end)
			end
			task.wait(ROW_DELAY)
		end
		if chestRow ~= nil and gui.Parent ~= nil then
			-- La ligne de la caisse « pulse » une fois pour attirer l'oeil vers le bouton.
			local pulse = new("UIScale", { Scale = 1 }, chestRow)
			TweenService:Create(
				pulse,
				TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true),
				{ Scale = 1.05 }
			):Play()
		end
	end)
end

function EndScreenUI.start()
	Remotes.get(Remotes.Names.RewardSummary).OnClientEvent:Connect(function(payload: any)
		EndScreenUI.show(payload)
	end)
end

return EndScreenUI
