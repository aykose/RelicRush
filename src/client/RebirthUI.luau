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
local COLOR_GOOD_TEXT = Color3.fromRGB(128, 206, 156) -- le même vert, éclairci pour être LISIBLE comme texte sur le noyer sombre
local COLOR_LOCKED_FILL = Color3.fromRGB(50, 64, 58) -- bouton de confirmation encore indisponible (vert éteint)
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

-- Reliques posées dans MON musée (vitrines et coffres), lues sur les socles : identifiant de socle -> { item, mutation }.
local function readRecords(): { [string]: RebirthRules.Record }
	local records: { [string]: RebirthRules.Record } = {}
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return records
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local pedestals = museum:FindFirstChild("Pedestals")
			for _, pedestal in if pedestals then pedestals:GetChildren() else {} do
				local itemId = pedestal:GetAttribute("ItemId")
				if type(itemId) == "string" then
					local mutation = pedestal:GetAttribute("MutationId")
					records[pedestal.Name] = {
						item = itemId,
						mutation = if type(mutation) == "string" then mutation else nil,
					}
				end
			end
		end
	end
	return records
end

-- Ce qui sera perdu (par rareté) et le nombre de reliques gardées, en tenant compte des reliques exigées (protégées).
local function readMuseum(
	records: { [string]: RebirthRules.Record },
	protected: { [string]: boolean }
): ({ { name: string, order: number, count: number } }, number)
	local lostByRarity: { [string]: { name: string, order: number, count: number } } = {}
	local lostIds, kept = RebirthRules.plan(records, protected)
	for _, id in lostIds do
		local rarity = RelicInfo.getItemRarity(records[id].item)
		if rarity ~= nil then
			local entry = lostByRarity[rarity.id]
			if entry == nil then
				entry = { name = text(rarity.nameKey), order = rarity.order, count = 0 }
				lostByRarity[rarity.id] = entry
			end
			entry.count += 1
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
		DisplayOrder = 17, -- au-dessus de tout le HUD (alarme, filet, boutons de menu)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Pendant une expédition, le HUD du musée (Rebirth, Maison, alarme, achat) disparaît : il recouvrait la mini-carte et les boutons de combat.
	BaseUI.hideInExpedition(gui)

	-- Bouton du HUD : colonne droite, tout en haut (loin du saut en bas à droite ; le filet vient dessous pendant un vol).
	local openButton = new("TextButton", {
		Name = "RebirthButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(126, 38),
		Font = Enum.Font.GothamBlack,
		TextSize = 19,
		Text = text("ui.rebirth"),
	}, gui)
	BaseUI.skinButton(openButton, "bois")

	-- Écran de confirmation : carte de 540 x 376 (conception), mise à l'échelle de l'écran.
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(14, 9, 6),
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.57), -- un peu plus bas : laisse libres les boutons Roblox en haut à gauche
		Size = UDim2.fromOffset(540, 394),
		BackgroundColor3 = COLOR_PANEL,
	}, dim)
	rounded(panel, 18)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 3 }, panel)
	local inner = new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
	}, panel)
	rounded(inner, 13)
	new("UIStroke", { Color = BaseUI.Colors.BRASS_DARK, Thickness = 1.5, Transparency = 0.2 }, inner)
	local fitScale = new("UIScale", {}, panel)
	local function fit()
		local size = gui.AbsoluteSize
		fitScale.Scale = math.clamp(math.min(size.X * 0.96 / 540, size.Y * 0.8 / 394), 0.4, 2)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function label(props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center
		return new("TextLabel", props, panel)
	end

	local captionLabel = label({
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 13,
		TextColor3 = BaseUI.Colors.BRASS,
		Text = text("ui.rebirth.caption"),
	})
	local titleLabel = label({
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 36),
		Font = Enum.Font.Merriweather,
		TextSize = 30,
		TextColor3 = BaseUI.Colors.CREAM,
	})

	-- Multiplicateur : actuel -> après le Rebirth (flèche dessinée avec deux traits).
	label({
		Position = UDim2.fromOffset(110, 68),
		Size = UDim2.fromOffset(120, 14),
		TextSize = 12,
		TextColor3 = COLOR_MUTED,
		Text = text("ui.rebirth.current"),
	})
	local currentLabel = label({
		Position = UDim2.fromOffset(110, 80),
		Size = UDim2.fromOffset(120, 36),
		Font = Enum.Font.Merriweather,
		TextSize = 30,
		TextColor3 = COLOR_MUTED,
	})
	label({
		Position = UDim2.fromOffset(310, 68),
		Size = UDim2.fromOffset(120, 14),
		TextSize = 12,
		TextColor3 = COLOR_MUTED,
		Text = text("ui.rebirth.after"),
	})
	local nextLabel = label({
		Position = UDim2.fromOffset(310, 80),
		Size = UDim2.fromOffset(120, 36),
		Font = Enum.Font.Merriweather,
		TextSize = 30,
		TextColor3 = COLOR_GOLD,
	})
	new("Frame", {
		Position = UDim2.fromOffset(244, 96),
		Size = UDim2.fromOffset(42, 3),
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, panel)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(286, 97.5),
		Size = UDim2.fromOffset(11, 11),
		Rotation = 45,
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, panel)

	-- Objectif : barre de progression des pièces vers le seuil.
	local goalLabel = label({
		Position = UDim2.fromOffset(24, 124),
		Size = UDim2.fromOffset(300, 16),
		TextSize = 13,
		TextColor3 = COLOR_MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local goalValue = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(516, 124),
		Size = UDim2.fromOffset(200, 16),
		TextSize = 13,
		TextColor3 = COLOR_GOLD,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = new("Frame", {
		Position = UDim2.fromOffset(24, 144),
		Size = UDim2.fromOffset(492, 12),
		BackgroundColor3 = Color3.fromRGB(22, 15, 11),
		BorderSizePixel = 0,
	}, panel)
	rounded(track, 6)
	new(
		"UIStroke",
		{ Color = BaseUI.Colors.BRASS_DARK, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		track
	)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BaseUI.Colors.BRASS,
		BorderSizePixel = 0,
	}, track)
	rounded(fill, 6)

	-- Bonus de ce Rebirth : vitrines et récompense.
	local bonusLabel = label({
		Position = UDim2.fromOffset(24, 160),
		Size = UDim2.fromOffset(492, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = COLOR_GOOD_TEXT,
	})

	-- Reliques EXIGÉES (précises, gardées après le Rebirth) : une pastille par relique, cochée si on la possède ; puis mutations et set d'Aile si demandés.
	label({
		Position = UDim2.fromOffset(24, 184),
		Size = UDim2.fromOffset(492, 16),
		TextSize = 13,
		TextColor3 = COLOR_GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text("ui.rebirth.requiredHead"),
	})
	local CHIP_COUNT = 8
	local chips: { { frame: Frame, label: TextLabel } } = {}
	for index = 1, CHIP_COUNT do
		local column = (index - 1) % 4
		local row = (index - 1) // 4
		local chip = new("Frame", {
			Position = UDim2.fromOffset(24 + column * 125, 202 + row * 28),
			Size = UDim2.fromOffset(117, 24),
			BackgroundColor3 = Color3.fromRGB(22, 15, 11),
			Visible = false,
		}, panel)
		rounded(chip, 8)
		new("UIStroke", { Color = BaseUI.Colors.BRASS_DARK, Thickness = 1.5 }, chip)
		local chipLabel = new("TextLabel", {
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = COLOR_TEXT,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, chip)
		chips[index] = { frame = chip, label = chipLabel }
	end
	local function setChip(index: number, caption: string?, done: boolean, color: Color3?)
		local chip = chips[index]
		if chip == nil then
			return
		end
		chip.frame.Visible = caption ~= nil
		if caption ~= nil then
			chip.label.Text = (if done then "+ " else "x ") .. caption
			chip.label.TextColor3 = if done then COLOR_GOOD_TEXT else COLOR_LOSS
			local stroke = chip.frame:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = if done then (color or BaseUI.Colors.BRASS) else COLOR_LOSS
			end
		end
	end

	-- Deux colonnes : ce qu'on garde, ce qui repart à zéro.
	local function column(x: number, head: string, headColor: Color3, mark: string): ({ TextLabel }, { TextLabel })
		label({
			Position = UDim2.fromOffset(x, 262),
			Size = UDim2.fromOffset(240, 16),
			TextSize = 13,
			TextColor3 = headColor,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = head,
		})
		local rows: { TextLabel } = {}
		local marks: { TextLabel } = {}
		for index = 1, 2 do
			local y = 280 + (index - 1) * 24
			marks[index] = label({
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(20, 22),
				TextSize = 16,
				TextColor3 = headColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = mark,
			})
			rows[index] = label({
				Position = UDim2.fromOffset(x + 20, y),
				Size = UDim2.fromOffset(222, 22),
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			new("Frame", {
				Position = UDim2.fromOffset(x, y + 22),
				Size = UDim2.fromOffset(240, 1),
				BackgroundColor3 = BaseUI.Colors.BRASS_DARK,
				BackgroundTransparency = 0.5,
				BorderSizePixel = 0,
			}, panel)
		end
		return rows, marks
	end
	local keepRows = column(24, text("ui.rebirth.keepHead"), COLOR_GOOD_TEXT, "+")
	local loseRows = column(276, text("ui.rebirth.loseHead"), COLOR_LOSS, "x")

	-- Boutons : « Plus tard » et le bouton de confirmation à MAINTENIR (la barre se remplit dessus).
	local cancel = new("TextButton", {
		Position = UDim2.fromOffset(24, 340),
		Size = UDim2.fromOffset(190, 44),
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		Text = text("ui.rebirth.cancel"),
	}, panel)
	BaseUI.skinButton(cancel, "bronze")
	local confirmFace = new("Frame", {
		Position = UDim2.fromOffset(226, 340),
		Size = UDim2.fromOffset(290, 44),
		BackgroundColor3 = COLOR_LOCKED_FILL,
		ClipsDescendants = true,
	}, panel)
	rounded(confirmFace, 12)
	BaseUI.brass(confirmFace, 2, BaseUI.Colors.BRASS_DARK)
	local progress = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BaseUI.Colors.GREEN,
		BorderSizePixel = 0,
	}, confirmFace)
	local confirm = new("TextButton", {
		Position = confirmFace.Position,
		Size = confirmFace.Size,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
		Text = text("ui.rebirth.hold"),
	}, panel)

	local canConfirm = false
	local holdingSince: number? = nil

	local function refresh()
		local level = number("Rebirths")
		local threshold = RebirthRules.threshold(level)
		local coins = number("Coins")
		local records = readRecords()
		local evaluation = RebirthRules.evaluate(records, level)
		canConfirm = coins >= threshold and level < Settings.Rebirth.maxLevel and evaluation.available and evaluation.ok

		BaseUI.skinButton(openButton, if canConfirm then "vert" else "bois")
		titleLabel.Text = text("ui.rebirth.title", level + 1)
		local chapter, indexInChapter, chapterSize = RebirthRules.chapterOf(level + 1)
		captionLabel.Text = if chapter ~= nil
			then text("ui.rebirth.chapter", text(chapter.nameKey), indexInChapter, chapterSize)
			else text("ui.rebirth.caption")
		currentLabel.Text = "x" .. string.format("%g", RebirthRules.incomeMultiplier(level))
		nextLabel.Text = "x" .. string.format("%g", RebirthRules.incomeMultiplier(level + 1))
		goalLabel.Text = text("ui.rebirth.goal", Format.number(threshold))
		goalValue.Text = Format.number(coins) .. " / " .. Format.number(threshold)
		fill.Size = UDim2.fromScale(math.clamp(coins / math.max(1, threshold), 0, 1), 1)

		local slotsNow = math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity)
		local slotsNext = math.min(RebirthRules.slotsFor(level + 1), MuseumLayout.capacity)
		local reward = RebirthRules.rewardFor(level + 1)
		local bonus = text("ui.rebirth.slots", slotsNow, slotsNext)
		if reward ~= nil then
			bonus ..= "   ·   " .. text("ui.rebirth.reward", text(reward.nameKey))
		end
		local wingReward = RebirthRules.wingUnlockedAt(level + 1)
		if wingReward ~= nil then
			bonus ..= "   ·   " .. text("ui.rebirth.rewardWing", text(wingReward.nameKey))
		end
		local relicReward = RebirthRules.bonusRelicAt(level + 1)
		if relicReward ~= nil then
			local info = RelicInfo.getItem(relicReward.item)
			bonus ..= "   ·   " .. text(
				"ui.rebirth.rewardRelic",
				if info then text(info.nameKey) else relicReward.item
			)
		end
		bonusLabel.Text = bonus

		-- Pastilles des reliques exigées.
		local chipIndex = 0
		for _, entry in evaluation.items do
			chipIndex += 1
			local caption: string
			local color: Color3? = nil
			if entry.item ~= nil then
				local item = RelicInfo.getItem(entry.item)
				local rarity = RelicInfo.getItemRarity(entry.item)
				caption = if item then text(item.nameKey) else entry.item
				color = if rarity then rarity.color else nil
			else
				local rarity = RelicInfo.getRarity(entry.rarity or "")
				caption = text("ui.rebirth.rarityOrBetter", if rarity then text(rarity.nameKey) else "?")
				color = if rarity then rarity.color else nil
			end
			setChip(chipIndex, caption, entry.have, color)
		end
		if evaluation.mutatedNeed > 0 then
			chipIndex += 1
			setChip(
				chipIndex,
				text("ui.rebirth.requiredMutated", evaluation.mutatedHave, evaluation.mutatedNeed),
				evaluation.mutatedHave >= evaluation.mutatedNeed
			)
		end
		if evaluation.setWing ~= nil then
			chipIndex += 1
			setChip(
				chipIndex,
				text(
					"ui.rebirth.requiredSet",
					text("wing." .. string.lower(evaluation.setWing)),
					evaluation.setHave,
					evaluation.setNeed
				),
				evaluation.setHave >= evaluation.setNeed
			)
		end
		for index = chipIndex + 1, CHIP_COUNT do
			setChip(index, nil, false)
		end

		local lost, kept = readMuseum(records, evaluation.protect)
		local parts = {}
		for _, entry in lost do
			table.insert(parts, `{entry.count} {entry.name}`)
		end
		keepRows[1].Text = text("ui.rebirth.keepRelics", kept)
		keepRows[2].Text = text("ui.rebirth.keepCodex")
		loseRows[1].Text = text("ui.rebirth.loseCoins")
		loseRows[2].Text = text("ui.rebirth.loseRelics", if #parts > 0 then table.concat(parts, ", ") else "0")

		confirmFace.BackgroundColor3 = if canConfirm then Color3.fromRGB(38, 62, 46) else COLOR_LOCKED_FILL -- vert sombre : la barre de maintien (vert vif) reste visible par-dessus
		confirm.TextColor3 = if canConfirm then COLOR_TEXT else COLOR_MUTED
		confirm.Text = if canConfirm
			then text("ui.rebirth.hold")
			elseif not evaluation.available then text("ui.rebirth.soon")
			elseif coins >= threshold then text("ui.rebirth.needRelics")
			else text("ui.rebirth.remaining", Format.number(math.max(0, threshold - coins)))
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

	local function open()
		refresh()
		dim.Visible = true
	end
	openButton.Activated:Connect(open)
	BaseUI.bindPanel("rebirth", dim, openButton, open)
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
		elseif openButton.Visible then -- en mode plaques le bouton est caché : inutile de le re-habiller à chaque variation de pièces
			local level = number("Rebirths")
			BaseUI.skinButton(
				openButton,
				if number("Coins") >= RebirthRules.threshold(level) and level < Settings.Rebirth.maxLevel
					then "vert"
					else "bois"
			)
		end
	end
	player:GetAttributeChangedSignal("Coins"):Connect(onChange)
	player:GetAttributeChangedSignal("Rebirths"):Connect(onChange)
	refresh()
end

return RebirthUI
