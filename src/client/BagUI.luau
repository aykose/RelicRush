--!strict
-- Contenu du SAC du Gouffre (retour du propriétaire, 2026-12-22 : « voir ce qu'il y a dans le sac, combien de Gangues petites, moyennes... »).
-- Toucher « Sac 3/5 » (colonne du Gouffre, PitUI) ouvre cette fenêtre : une tuile par taille de Gangue avec le nombre. Seule la TAILLE est
-- montrée : le serveur n'envoie jamais la rareté avant la fin du raffinage (PitData.publicView). Affichage seulement : aucune action serveur.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitData = require(ReplicatedStorage.Shared.PitData)
local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)

local C = BaseUI.Colors
local player = Players.LocalPlayer

local BagUI = {}

local WIDTH, HEIGHT = 560, 260
local TILE_W, TILE_H, GAP = 118, 160, 12
-- Taille de la pierre dessinée sur la tuile, de la petite à l'énorme.
local STONE = { small = 34, medium = 46, large = 58, huge = 70 }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local counts: { [string]: number } = {}
local countLabels: { [string]: TextLabel } = {}
local dim: TextButton? = nil

local function render()
	for _, size in PitData.Sizes do
		local label = countLabels[size]
		if label ~= nil then
			label.Text = text("bag.count", counts[size] or 0)
			label.TextColor3 = if (counts[size] or 0) > 0 then C.TEXT else C.INK_SOFT
		end
	end
end

-- Appelé par PitUI à chaque état du Gouffre reçu (vue publique des Gangues).
function BagUI.update(list: { PitData.PublicGangue })
	counts = PitData.sizeCounts(list, "bag")
	render()
end

function BagUI.open()
	if dim ~= nil then
		dim.Visible = true
		render()
	end
end

function BagUI.start()
	local gui = new("ScreenGui", {
		Name = "BagGui",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 16,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local backdrop = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	dim = backdrop
	local _, content, closeButton = ClassicUI.window(backdrop, {
		width = WIDTH,
		height = HEIGHT,
		title = text("bag.caption"),
		icon = "bag",
	})
	local left = (WIDTH - (#PitData.Sizes * TILE_W + (#PitData.Sizes - 1) * GAP)) / 2
	for index, size in PitData.Sizes do
		local tile = new("Frame", {
			Name = "Tile_" .. size,
			Position = UDim2.fromOffset(left + (index - 1) * (TILE_W + GAP), 22),
			Size = UDim2.fromOffset(TILE_W, TILE_H),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, tile)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tile)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.LAPIS_LIGHT, C.PARCH_LIGHT) }, tile)
		-- La pierre : un bloc arrondi, plus gros pour une plus grosse Gangue (aucune image : le kit suffit).
		local stoneSize = STONE[size] or 40
		local stone = new("Frame", {
			Name = "Stone",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 52),
			Size = UDim2.fromOffset(stoneSize, stoneSize * 0.82),
			Rotation = -8,
			BackgroundColor3 = C.CREAM_DARK,
		}, tile)
		new("UICorner", { CornerRadius = UDim.new(0.35, 0) }, stone)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, stone)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.CREAM_DARK, C.BRONZE) }, stone)
		local name = new("TextLabel", {
			Name = "Size",
			Position = UDim2.fromOffset(6, 92),
			Size = UDim2.new(1, -12, 0, 24),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextScaled = true,
			TextColor3 = C.SEPIA,
			Text = text("bag.size." .. size),
		}, tile)
		new("UITextSizeConstraint", { MaxTextSize = 18 }, name)
		local count = new("TextLabel", {
			Name = "Count",
			Position = UDim2.fromOffset(6, 118),
			Size = UDim2.new(1, -12, 0, 34),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextScaled = true,
			TextColor3 = C.TEXT,
			Text = text("bag.count", 0),
		}, tile)
		new("UITextSizeConstraint", { MaxTextSize = 30 }, count)
		countLabels[size] = count
	end
	local footer = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -32, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = C.INK_SOFT,
		Text = text("bag.footer"),
	}, content)
	BaseUI.fit(footer, 10)

	closeButton.Activated:Connect(function()
		backdrop.Visible = false
	end)
	-- Bouton FANTÔME pour BaseUI (comme PlayGiftUI) : une seule fenêtre ouverte à la fois.
	local hudProxy = new("TextButton", { Name = "BagHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("bag", backdrop, hudProxy, BagUI.open)
	render()
end

return BagUI
