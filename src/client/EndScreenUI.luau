--!strict

-- Écran de fin d'expédition (module 10), thème ÉGYPTE (briques dans EgyptUI) : le titre dans un cartouche, les Fragments qui comptent jusqu'au total (chiffre doré qui brille à la fin),
-- le détail (récompense de base, bonus des coffres), la caisse obtenue (ou convertie en Fragments si le stock était plein) et deux gros boutons : ouvrir la caisse, continuer. Le client
-- n'invente rien : il affiche ce que RewardService lui envoie par RewardSummary, récompense déjà versée. Aucune honte à la défaite : le ton reste encourageant (soleil argenté, pas de rouge).
-- Carte de 380 de large, hauteur selon le contenu (340 au plus, jamais plus de 92 % de l'écran) ; titre et boutons fixes, contenu défilant pour les très petits écrans.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local CrateUI = require(script.Parent.CrateUI)
local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local EgyptUI = require(script.Parent.EgyptUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = EgyptUI.Colors
local K = BaseUI.Colors -- couleurs du kit (audit de style 2026-12-20) : même nuit, même contour que les autres écrans
local new = EgyptUI.new

local COUNT_SECONDS = 1.1 -- durée du comptage des Fragments
local ROW_DELAY = 0.2 -- délai entre l'apparition de deux lignes
local BUTTON_HEIGHT = 50 -- cible tactile ample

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

function EndScreenUI.show(payload: any)
	local summary = readSummary(payload)
	if summary == nil then
		return
	end
	EndScreenUI.close()
	local victory = summary.outcome == "victory"
	local total = summary.base + summary.bonus + summary.converted
	local accent = if victory then C.GOLD else C.SILVER
	local accentLight = if victory then C.GOLD_LIGHT else C.SILVER_LIGHT
	local title = if victory then text("end.victory") else text("end.over")

	-- Hauteur selon le contenu (total + base + bonus éventuel + caisse ou conversion éventuelle) : pas de grand vide quand il y a peu de lignes.
	local contentHeight = 50
		+ 33
		+ (if summary.bonus > 0 then 33 else 0)
		+ (if summary.crate then 51 elseif summary.converted > 0 then 45 else 0)
	local gui, card, fit = EgyptUI.modal("EndScreenGui", player:WaitForChild("PlayerGui"), {
		width = 380,
		height = math.min(340, 86 + contentHeight + BUTTON_HEIGHT + 40),
		accent = accent,
		accentLight = accentLight,
		title = title,
	}, if victory then 0.12 else 0.05)
	current = gui
	BaseUI.play(if victory then "victory" else "defeat")

	-- Boutons en bas (hors du défilement : toujours atteignables).
	local buttons = EgyptUI.buttonBar(card, BUTTON_HEIGHT)
	if summary.crate then
		EgyptUI.button(buttons, text("end.openCrate"), true, 1, 0.5).Activated:Connect(function()
			EndScreenUI.close()
			CrateUI.open(Crates.Rewards.victoryCrate) -- la caisse qu'on vient de gagner
		end)
	end
	EgyptUI.button(buttons, text("end.continue"), not summary.crate, 2, if summary.crate then 0.5 else 1).Activated
		:Connect(EndScreenUI.close)

	-- Contenu défilant : les lignes apparaissent l'une après l'autre.
	local scroller = new("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(18, 86),
		Size = UDim2.new(1, -36, 1, -86 - BUTTON_HEIGHT - 36),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.GOLD,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromScale(0, 0),
	}, card)
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, scroller)

	-- Tout ce qui doit apparaître en fondu est enregistré avec sa transparence finale (attributs « Final… »).
	local reveals: { { Instance } } = {}
	local function hidden(instance: Instance, property: string, finalValue: number)
		instance:SetAttribute("Final" .. property, finalValue);
		(instance :: any)[property] = 1
	end
	local function hideDecor(group: { Instance }, holder: Instance)
		for _, descendant in holder:GetDescendants() do
			if descendant:IsA("Frame") then
				hidden(descendant, "BackgroundTransparency", 0)
				table.insert(group, descendant)
			elseif descendant:IsA("UIStroke") then
				hidden(descendant, "Transparency", 0)
				table.insert(group, descendant)
			end
		end
	end
	local function row(height: number, panel: boolean): (Frame, { Instance })
		local frame = new("Frame", {
			LayoutOrder = #reveals + 1,
			Size = UDim2.new(1, -4, 0, height),
			BackgroundColor3 = C.NIGHT,
			BackgroundTransparency = 1,
		}, scroller)
		local group: { Instance } = {}
		table.insert(reveals, group)
		if panel then
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
			local stroke = new("UIStroke", { Color = C.GOLD, Thickness = 1.5 }, frame)
			hidden(stroke, "Transparency", 0.35)
			hidden(frame, "BackgroundTransparency", 0.2)
			table.insert(group, frame)
			table.insert(group, stroke)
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
		table.insert(group, l)
		return l
	end

	-- Total des Fragments : le gros chiffre doré qui compte jusqu'à sa valeur, avec une gemme.
	local totalRow, totalGroup = row(50, true)
	hideDecor(totalGroup, EgyptUI.gem(totalRow, 26, UDim2.new(0, 10, 0.5, 0)))
	local totalLabel = label(totalRow, totalGroup, text("end.fragments"), 19, K.SEPIA, Enum.TextXAlignment.Left)
	totalLabel.Position = UDim2.fromOffset(44, 0)
	totalLabel.Size = UDim2.new(0.5, -40, 1, 0)
	local totalNumber =
		label(totalRow, totalGroup, "+0", 36, Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	totalNumber.Size = UDim2.new(0.6, -14, 1, 0)
	totalNumber.Position = UDim2.fromScale(0.4, 0)
	local shine = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.GOLD),
			ColorSequenceKeypoint.new(0.5, C.GOLD_LIGHT),
			ColorSequenceKeypoint.new(1, C.GOLD),
		}),
		Offset = Vector2.new(-1.2, 0),
	}, totalNumber)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 1.5 }, totalNumber)

	-- Détail : récompense de base, bonus des coffres (trait fin doré dessous).
	local function detail(key: string, amount: number)
		local frame, group = row(28, false)
		label(frame, group, text(key), 17, K.SEPIA, Enum.TextXAlignment.Left)
		label(frame, group, "+" .. amount, 20, C.GOLD_LIGHT, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
		local line = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, 0),
			Size = UDim2.new(1, -20, 0, 1),
			BackgroundColor3 = C.GOLD,
			BorderSizePixel = 0,
		}, frame)
		hidden(line, "BackgroundTransparency", 0.65)
		table.insert(group, line)
	end
	detail(if victory then "end.baseVictory" else "end.baseOver", summary.base)
	if summary.bonus > 0 then
		detail("end.bonusChests", summary.bonus)
	end
	-- Relique de la Fouille (« Le Tableau ») : une ligne quand elle vient d'être gagnée (dans une vitrine, ou en Réserve si le musée est plein).
	if summary.painting == "placed" or summary.painting == "reserve" then
		local frame, group = row(28, false)
		label(
			frame,
			group,
			text(
				if type(summary.paintingKey) == "string"
					then summary.paintingKey
					elseif summary.painting == "reserve" then "end.paintingReserve"
					else "end.painting"
			),
			17,
			K.SEPIA,
			Enum.TextXAlignment.Left
		)
		label(frame, group, "+1", 20, C.GOLD_LIGHT, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	end

	-- Caisse : obtenue (coffre doré dessiné), ou convertie en Fragments.
	local chestRow: Frame? = nil
	if summary.crate then
		local frame, group = row(46, true)
		chestRow = frame
		hideDecor(group, EgyptUI.chestIcon(frame, UDim2.fromOffset(8, 5)))
		local victoryCrate = CrateRules.getCrate(Crates.Rewards.victoryCrate)
		local name = label(
			frame,
			group,
			if victoryCrate ~= nil then text(victoryCrate.nameKey) else "",
			18,
			C.TEXT,
			Enum.TextXAlignment.Left
		)
		name.Position = UDim2.fromOffset(62, 0)
		name.Size = UDim2.new(1, -140, 1, 0)
		label(frame, group, "+1", 24, C.GOLD_LIGHT, Enum.TextXAlignment.Right, Enum.Font.GothamBlack)
	elseif summary.converted > 0 then
		local frame, group = row(40, false)
		label(frame, group, text("end.converted", summary.converted), 15, K.INK_SOFT, Enum.TextXAlignment.Left)
	end

	if victory then
		EgyptUI.sparkles(gui, card, fit)
	end

	-- Animation : chaque groupe apparaît en fondu l'un après l'autre ; le total compte pendant ce temps, puis brille.
	task.spawn(function()
		task.wait(0.3)
		for index, group in reveals do
			if gui.Parent == nil then
				return
			end
			for _, instance in group do
				local goal: { [string]: any } = {}
				for _, property in { "BackgroundTransparency", "TextTransparency", "Transparency" } do
					local final = instance:GetAttribute("Final" .. property)
					if final ~= nil then
						goal[property] = final
					end
				end
				if next(goal) ~= nil then
					TweenService:Create(instance, TweenInfo.new(0.25), goal):Play()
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
