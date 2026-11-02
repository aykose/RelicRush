--!strict

-- Interface du Rebirth, mobile d'abord : un gros bouton dans le HUD ouvre un écran de confirmation qui dit exactement ce qui est
-- perdu et ce qui est gardé, puis un MAINTIEN du bouton de confirmation envoie l'intention RequestRebirth (aucun argument).
-- Tout est affichage : le serveur recalcule le seuil, refuse si besoin et applique le reset. Les chiffres viennent des attributs
-- du joueur (Coins, Rebirths) et des socles de SON musée ; les règles viennent de RebirthRules, partagées avec le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local MuseumLayout = require(ReplicatedStorage.Shared.MuseumLayout)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local HOLD_SECONDS = 1.5 -- maintien du bouton de confirmation

local BaseUI = require(script.Parent.BaseUI)

local COLOR_PANEL = Color3.fromRGB(40, 29, 23)
local COLOR_TEXT = Color3.fromRGB(243, 234, 214)
local COLOR_MUTED = Color3.fromRGB(190, 176, 150)
local COLOR_GOOD = Color3.fromRGB(36, 104, 78) -- fond des boutons positifs (vert de musée)
local COLOR_GOOD_TEXT = Color3.fromRGB(128, 206, 156) -- le même vert, éclairci pour être LISIBLE comme texte sur le noyer sombre
local COLOR_LOCKED = Color3.fromRGB(86, 72, 62)
local COLOR_LOSS = Color3.fromRGB(235, 110, 110)
local COLOR_GOLD = Color3.fromRGB(236, 206, 132)

local RebirthUI = {}

local player = Players.LocalPlayer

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

local function rounded(parent: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Reliques posées dans MON musée (vitrines et coffres), lues sur les socles : { perdues par rareté, nombre gardé }.
local function readMuseum(): ({ { name: string, order: number, count: number } }, number)
	local lostByRarity: { [string]: { name: string, order: number, count: number } } = {}
	local kept = 0
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return {}, 0
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local pedestals = museum:FindFirstChild("Pedestals")
			for _, pedestal in if pedestals then pedestals:GetChildren() else {} do
				local itemId = pedestal:GetAttribute("ItemId")
				if type(itemId) == "string" then
					if RebirthRules.isKept(itemId) then
						kept += 1
					else
						local rarity = RelicInfo.getItemRarity(itemId)
						if rarity ~= nil then
							local entry = lostByRarity[rarity.id]
							if entry == nil then
								entry = { name = text(rarity.nameKey), order = rarity.order, count = 0 }
								lostByRarity[rarity.id] = entry
							end
							entry.count += 1
						end
					end
				end
			end
		end
	end
	local list = {}
	for _, entry in lostByRarity do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return a.order > b.order
	end)
	return list, kept
end

function RebirthUI.start()
	local gui = new("ScreenGui", {
		Name = "RebirthGui",
		ResetOnSpawn = false,
		DisplayOrder = 9,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Pendant une expédition, le HUD du musée (Rebirth, Maison, alarme, achat) disparaît : il recouvrait la mini-carte et les boutons de combat.
	RunService.Heartbeat:Connect(function()
		gui.Enabled = player:GetAttribute("ExpeditionState") ~= "inExpedition"
	end)

	-- Bouton du HUD : colonne droite, tout en haut (loin du saut en bas à droite ; le filet vient dessous pendant un vol).
	local openButton = new("TextButton", {
		Name = "RebirthButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(150, 46),
		BackgroundColor3 = COLOR_LOCKED,
		Font = Enum.Font.GothamBold,
		TextSize = 24,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.rebirth"),
	}, gui)
	rounded(openButton, 14)
	BaseUI.brass(openButton)

	-- Écran de confirmation.
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	-- Défilable : sur un petit téléphone en paysage, tout le contenu reste accessible.
	local panel = new("ScrollingFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.92),
		BackgroundColor3 = COLOR_PANEL,
		Active = true,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		BorderSizePixel = 0,
	}, dim)
	rounded(panel, 18)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	new("UISizeConstraint", { MaxSize = Vector2.new(440, 540) }, panel)

	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, panel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 16),
		PaddingRight = UDim.new(0, 16),
	}, panel)

	local order = 0
	local function line(size: number, font: Enum.Font, color: Color3, height: number): TextLabel
		order += 1
		return new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundTransparency = 1,
			Font = font,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
	end

	local titleLabel = line(28, Enum.Font.GothamBlack, COLOR_GOLD, 36)
	local needLabel = line(20, Enum.Font.GothamBold, COLOR_TEXT, 28)
	local incomeLabel = line(19, Enum.Font.GothamMedium, COLOR_TEXT, 26)
	local slotsLabel = line(19, Enum.Font.GothamMedium, COLOR_TEXT, 26)
	local rewardLabel = line(19, Enum.Font.GothamMedium, COLOR_TEXT, 26)
	local coinsLabel = line(17, Enum.Font.GothamMedium, COLOR_MUTED, 24)
	local lostLabel = line(19, Enum.Font.GothamBold, COLOR_LOSS, 84)
	lostLabel.TextYAlignment = Enum.TextYAlignment.Top
	local keptLabel = line(19, Enum.Font.GothamBold, COLOR_GOOD_TEXT, 48)
	keptLabel.TextYAlignment = Enum.TextYAlignment.Top

	order += 1
	local confirm = new("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundColor3 = COLOR_LOCKED,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.rebirth.hold"),
		ClipsDescendants = true,
	}, panel)
	rounded(confirm, 14)
	BaseUI.brass(confirm)
	local progress = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = COLOR_GOOD,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, confirm)
	confirm.ZIndex = 2

	order += 1
	local cancel = new("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = COLOR_PANEL,
		Font = Enum.Font.GothamBold,
		TextSize = 22,
		TextColor3 = COLOR_MUTED,
		Text = text("ui.rebirth.cancel"),
	}, panel)
	rounded(cancel, 14)
	new("UIStroke", { Color = COLOR_MUTED, Thickness = 1.5 }, cancel)

	local canConfirm = false
	local holdingSince: number? = nil

	local function refresh()
		local level = number("Rebirths")
		local threshold = RebirthRules.threshold(level)
		local coins = number("Coins")
		canConfirm = coins >= threshold and level < Settings.Rebirth.maxLevel

		openButton.BackgroundColor3 = if canConfirm then COLOR_GOOD else COLOR_LOCKED
		titleLabel.Text = text("ui.rebirth.title", level + 1)
		needLabel.Text = text("ui.rebirth.need", Format.number(threshold))
		needLabel.TextColor3 = if canConfirm then COLOR_GOOD_TEXT else COLOR_LOSS
		coinsLabel.Text = text("ui.rebirth.have", Format.number(coins), Format.number(Settings.Economy.startingCoins))
		incomeLabel.Text = text(
			"ui.rebirth.income",
			string.format("%g", RebirthRules.incomeMultiplier(level)),
			string.format("%g", RebirthRules.incomeMultiplier(level + 1))
		)
		slotsLabel.Text = text(
			"ui.rebirth.slots",
			math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity),
			math.min(RebirthRules.slotsFor(level + 1), MuseumLayout.capacity)
		)
		local reward = RebirthRules.rewardFor(level + 1)
		rewardLabel.Text = if reward ~= nil then text("ui.rebirth.reward", text(reward.nameKey)) else ""
		rewardLabel.Visible = reward ~= nil

		local lost, kept = readMuseum()
		local parts = {}
		for _, entry in lost do
			table.insert(parts, `{entry.count} {entry.name}`)
		end
		lostLabel.Text =
			text("ui.rebirth.lost", if #parts > 0 then table.concat(parts, ", ") else text("ui.rebirth.nothing"))
		keptLabel.Text = text("ui.rebirth.kept", kept)
		confirm.BackgroundColor3 = if canConfirm then COLOR_PANEL else COLOR_LOCKED
		confirm.Active = canConfirm
	end

	local function stopHold()
		holdingSince = nil
		progress.Size = UDim2.fromScale(0, 1)
	end

	local function close()
		stopHold()
		dim.Visible = false
	end

	openButton.Activated:Connect(function()
		refresh()
		dim.Visible = true
	end)
	cancel.Activated:Connect(close)

	-- Maintien : la barre se remplit pendant HOLD_SECONDS ; relâcher avant la fin annule. Le serveur re-vérifie tout.
	confirm.InputBegan:Connect(function(input)
		if
			canConfirm
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			holdingSince = os.clock()
		end
	end)
	confirm.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			stopHold()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local since = holdingSince
		if since == nil then
			return
		end
		local fraction = (os.clock() - since) / HOLD_SECONDS
		if fraction >= 1 then
			close()
			Remotes.get(Remotes.Names.RequestRebirth):FireServer()
		else
			progress.Size = UDim2.fromScale(fraction, 1)
		end
	end)

	-- Le bouton du HUD reflète l'état (vert quand le seuil est atteint) ; l'écran se rafraîchit s'il est ouvert.
	local function onChange()
		if dim.Visible then
			refresh()
		else
			local level = number("Rebirths")
			openButton.BackgroundColor3 = if number("Coins") >= RebirthRules.threshold(level)
					and level < Settings.Rebirth.maxLevel
				then COLOR_GOOD
				else COLOR_LOCKED
		end
	end
	player:GetAttributeChangedSignal("Coins"):Connect(onChange)
	player:GetAttributeChangedSignal("Rebirths"):Connect(onChange)
	refresh()
end

return RebirthUI
