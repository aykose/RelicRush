--!strict

-- Écran de fin d'expédition (module 10) : un panneau centré, lisible à un pouce sur un téléphone en paysage, qui montre le résultat (victoire ou fin de l'expédition),
-- les Fragments gagnés qui « comptent » jusqu'au total, le détail (récompense de base, bonus des coffres trouvés), la caisse obtenue (ou convertie en Fragments si le stock
-- était plein) et deux gros boutons : ouvrir la caisse, continuer. Le client n'invente rien : il affiche ce que le serveur (RewardService) lui envoie par RewardSummary,
-- après avoir déjà versé la récompense. Aucune honte à la défaite : le ton reste encourageant.
--
-- Découpage : carte au centre (largeur 380 au plus, hauteur 92 % de l'écran au plus) sur un fond assombri ; titre en haut, contenu défilant au milieu (pour les très petits
-- écrans), boutons en bas. Rien d'autre n'est affiché en même temps (c'est une fenêtre modale).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CrateUI = require(script.Parent.CrateUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(24, 26, 34)
local COLOR_ROW = Color3.fromRGB(36, 39, 52)
local COLOR_TEXT = Color3.fromRGB(245, 245, 250)
local COLOR_MUTED = Color3.fromRGB(170, 174, 190)
local COLOR_GOLD = Color3.fromRGB(255, 215, 90)
local COLOR_VICTORY = Color3.fromRGB(255, 215, 90)
local COLOR_DEFEAT = Color3.fromRGB(150, 170, 220)
local COLOR_GO = Color3.fromRGB(46, 160, 87)
local COLOR_CRATE = Color3.fromRGB(190, 140, 60)
local COLOR_NEUTRAL = Color3.fromRGB(80, 84, 100)
local COUNT_SECONDS = 1.1 -- durée du comptage des Fragments
local ROW_DELAY = 0.22 -- délai entre l'apparition de deux lignes
local BUTTON_HEIGHT = 52 -- cible tactile ample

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

local function shortenToViewport(): number
	local camera = workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize.Y else 400
end

function EndScreenUI.show(payload: any)
	local summary = readSummary(payload)
	if summary == nil then
		return
	end
	EndScreenUI.close()
	local victory = summary.outcome == "victory"
	local total = summary.base + summary.bonus + summary.converted

	local gui = new("ScreenGui", {
		Name = "EndScreenGui",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	current = gui

	-- Fond assombri : bloque les touches pendant que la fenêtre est ouverte.
	new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		AutoButtonColor = false,
		Text = "",
	}, gui)

	-- Carte : jamais plus haute que 92 % de l'écran (un téléphone en paysage n'a que ~380 pixels de haut).
	local cardHeight = math.min(340, math.floor(shortenToViewport() * 0.92))
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, cardHeight),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.04,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
	new("UIStroke", { Color = if victory then COLOR_VICTORY else COLOR_DEFEAT, Thickness = 3 }, card)
	new("UISizeConstraint", { MaxSize = Vector2.new(420, 420) }, card)
	local scale = new("UIScale", { Scale = 0.85 }, card)
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()

	-- Titre.
	new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 38),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 30,
		TextColor3 = if victory then COLOR_VICTORY else COLOR_DEFEAT,
		Text = if victory then text("end.victory") else text("end.over"),
	}, card)

	-- Boutons en bas (hors du défilement : toujours atteignables).
	local buttons = new("Frame", {
		Name = "Buttons",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, BUTTON_HEIGHT),
		BackgroundTransparency = 1,
	}, card)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, buttons)
	local function button(label: string, color: Color3, order: number, widthScale: number): TextButton
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(widthScale, -5, 1, 0),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextColor3 = COLOR_TEXT,
			Text = label,
			TextWrapped = true,
		}, buttons)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
		return b
	end
	if summary.crate then
		local open = button(text("end.openCrate"), COLOR_GO, 1, 0.5)
		open.Activated:Connect(function()
			EndScreenUI.close()
			CrateUI.open()
		end)
	end
	local continueButton = button(text("end.continue"), COLOR_NEUTRAL, 2, if summary.crate then 0.5 else 1)
	continueButton.Activated:Connect(EndScreenUI.close)

	-- Contenu défilant (les lignes apparaissent l'une après l'autre).
	local scroller = new("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(1, -24, 1, -52 - BUTTON_HEIGHT - 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromScale(0, 0),
	}, card)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroller)

	local rows: { Frame } = {}
	local function row(height: number): Frame
		local frame = new("Frame", {
			LayoutOrder = #rows + 1,
			Size = UDim2.new(1, -6, 0, height),
			BackgroundColor3 = COLOR_ROW,
			BackgroundTransparency = 1,
		}, scroller)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
		table.insert(rows, frame)
		return frame
	end
	local function label(
		parent: Instance,
		textValue: string,
		size: number,
		color: Color3,
		align: Enum.TextXAlignment,
		font: Enum.Font?
	): TextLabel
		return new("TextLabel", {
			Size = UDim2.new(1, -20, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			Font = font or Enum.Font.GothamBold,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = align,
			TextTransparency = 1,
			TextWrapped = true,
			Text = textValue,
		}, parent)
	end

	-- Total des Fragments : le gros chiffre qui compte jusqu'à sa valeur.
	local totalRow = row(60)
	label(totalRow, text("end.fragments"), 20, COLOR_MUTED, Enum.TextXAlignment.Left)
	local totalNumber = label(totalRow, "+0", 38, COLOR_GOLD, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)

	-- Détail : récompense de base, bonus des coffres.
	local function detail(key: string, amount: number)
		local frame = row(34)
		label(frame, text(key), 18, COLOR_TEXT, Enum.TextXAlignment.Left)
		label(frame, "+" .. amount, 20, COLOR_GOLD, Enum.TextXAlignment.Right)
	end
	detail(if victory then "end.baseVictory" else "end.baseOver", summary.base)
	if summary.bonus > 0 then
		detail("end.bonusChests", summary.bonus)
	end

	-- Caisse : obtenue, ou convertie en Fragments.
	if summary.crate then
		local frame = row(52)
		local icon = new("Frame", {
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = COLOR_CRATE,
			BackgroundTransparency = 1,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, icon)
		new("UIStroke", { Color = COLOR_GOLD, Thickness = 2, Transparency = 1 }, icon)
		table.insert(rows, icon)
		local name = label(frame, text("crate.egypt"), 18, COLOR_TEXT, Enum.TextXAlignment.Left)
		name.Position = UDim2.fromOffset(60, 0)
		name.Size = UDim2.new(1, -130, 1, 0)
		label(frame, "+1", 22, COLOR_GOLD, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	elseif summary.converted > 0 then
		local frame = row(46)
		label(frame, text("end.converted", summary.converted), 16, COLOR_MUTED, Enum.TextXAlignment.Left)
	end

	-- Animation : fond des lignes et textes en fondu l'un après l'autre, puis le total compte.
	task.spawn(function()
		task.wait(0.25)
		for index, frame in rows do
			if gui.Parent == nil then
				return
			end
			TweenService:Create(frame, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
			for _, descendant in frame:GetDescendants() do
				if descendant:IsA("TextLabel") then
					TweenService:Create(descendant, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
				elseif descendant:IsA("UIStroke") then
					TweenService:Create(descendant, TweenInfo.new(0.25), { Transparency = 0 }):Play()
				end
			end
			if index == 1 then
				-- Comptage du total pendant que les lignes suivantes apparaissent.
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
				end)
			end
			task.wait(ROW_DELAY)
		end
	end)
end

function EndScreenUI.start()
	Remotes.get(Remotes.Names.RewardSummary).OnClientEvent:Connect(function(payload: any)
		EndScreenUI.show(payload)
	end)
end

return EndScreenUI
