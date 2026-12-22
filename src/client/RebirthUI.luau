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
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local HOLD_SECONDS = 1.5 -- maintien du bouton de confirmation

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)

local COLOR_TEXT = BaseUI.Colors.TEXT
local COLOR_GOOD_TEXT = BaseUI.Colors.FOREST
local COLOR_LOCKED_FILL = BaseUI.Colors.DISABLED -- bouton de confirmation encore indisponible
local COLOR_LOSS = BaseUI.Colors.BORDEAUX_LIGHT
local COLOR_GOLD = BaseUI.Colors.SEPIA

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
-- Aussi utilisé par l'objectif du HUD (FeedbackUI) : « Rebirth disponible » seulement si les reliques exigées sont là.
function RebirthUI.readRecords(): { [string]: RebirthRules.Record }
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
	protected: { [string]: boolean },
	level: number
): ({ { name: string, order: number, count: number } }, number)
	local lostByRarity: { [string]: { name: string, order: number, count: number } } = {}
	local lostIds, kept = RebirthRules.plan(records, protected, level)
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
		Font = Enum.Font.GothamBold,
		TextSize = 19,
		Text = text("ui.rebirth"),
	}, gui)
	BaseUI.skinButton(openButton, "bois")

	-- Écran de confirmation : carte de 540 x 376 (conception), mise à l'échelle de l'écran.
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BaseUI.Colors.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel, _, closeX = BaseUI.window(dim, {
		width = 540,
		height = 420,
		title = "Rebirth",
		icon = "rebirth",
		color = BaseUI.Colors.BORDEAUX_LIGHT,
	})
	local titleLabel: TextLabel = panel.Title
	local C = BaseUI.Colors

	local function label(props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center
		return new("TextLabel", props, panel)
	end

	-- Chapitre : petit texte blanc à droite du bandeau.
	local captionLabel = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 28), -- sous le bandeau, centrée
		Size = UDim2.fromOffset(420, 20),
		TextSize = 14,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- Deux lignes « avant -> après » : revenu (jaune) et vitrines (violet). Une icône, un nombre, une flèche : pas de phrase.
	local function compareRow(y: number, color: Color3, iconName: string): (TextLabel, TextLabel)
		local function pill(x: number): TextLabel
			local frame = new("Frame", {
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(212, 40),
				BackgroundColor3 = C.WHITE,
			}, panel)
			new("UIGradient", { Color = ColorSequence.new(color:Lerp(C.WHITE, 0.35), color), Rotation = 90 }, frame)
			rounded(frame, 9)
			ClassicUI.pattern(frame, if x > 100 then "diamond" else "stripe", C.WHITE, 0.88, 30)
			BaseUI.brass(frame, 1.5)
			BaseUI.icon(frame, iconName, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				Size = UDim2.fromOffset(28, 28),
			})
			return new("TextLabel", {
				Position = UDim2.fromOffset(44, 0),
				Size = UDim2.new(1, -52, 1, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextSize = 24,
				TextColor3 = C.WHITE,
				TextStrokeColor3 = C.OUTLINE,
				TextStrokeTransparency = 0.2,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, frame)
		end
		local before = pill(24)
		local after = pill(304)
		BaseUI.icon(panel, "arrow_up", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(270, y + 20),
			Size = UDim2.fromOffset(30, 30),
			Rotation = 90,
		})
		return before, after
	end
	local currentLabel, nextLabel = compareRow(64, C.YELLOW, "coin")
	local slotsCurrent, slotsNext = compareRow(112, C.PURPLE, "frame")

	-- Récompense du niveau (une ligne courte, verte).
	local bonusLabel = label({
		Position = UDim2.fromOffset(24, 158),
		Size = UDim2.fromOffset(492, 18),
		TextSize = 14,
		TextColor3 = COLOR_GOOD_TEXT,
	})

	-- Objectif : barre de progression des pièces vers le seuil, le chiffre DANS la barre, une pièce à gauche.
	local track = new("Frame", {
		Position = UDim2.fromOffset(48, 182),
		Size = UDim2.fromOffset(468, 24),
		BackgroundColor3 = C.OUTLINE,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, panel)
	rounded(track, 8)
	BaseUI.brass(track, 1.5)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.FOREST,
		BorderSizePixel = 0,
	}, track)
	rounded(fill, 8)
	local goalValue = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
	}, track)
	BaseUI.icon(panel, "coin", {
		Position = UDim2.fromOffset(20, 178),
		Size = UDim2.fromOffset(32, 32),
	})

	-- Reliques EXIGÉES (précises, gardées après le Rebirth) : une pastille par relique, cochée si on la possède ; puis mutations et set d'Aile si demandés.
	label({
		Position = UDim2.fromOffset(24, 214),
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
			Position = UDim2.fromOffset(24 + column * 125, 232 + row * 28),
			Size = UDim2.fromOffset(117, 24),
			BackgroundColor3 = C.PARCH_LIGHT,
			Visible = false,
		}, panel)
		rounded(chip, 8)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, chip)
		local chipLabel = BaseUI.fit(new("TextLabel", {
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = COLOR_TEXT,
		}, chip))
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
				stroke.Color = if done then (color or C.OUTLINE) else COLOR_LOSS
			end
		end
	end

	-- Deux colonnes : ce qu'on garde, ce qui repart à zéro.
	local function column(x: number, head: string, headColor: Color3, mark: string): ({ TextLabel }, { TextLabel })
		label({
			Position = UDim2.fromOffset(x, 292),
			Size = UDim2.fromOffset(240, 16),
			TextSize = 14,
			TextColor3 = headColor,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = head,
		})
		local rows: { TextLabel } = {}
		local marks: { TextLabel } = {}
		for index = 1, 2 do
			local y = 310 + (index - 1) * 24
			marks[index] = label({
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(20, 22),
				TextSize = 16,
				TextColor3 = headColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = mark,
			})
			rows[index] = BaseUI.fit(label({
				Position = UDim2.fromOffset(x + 20, y),
				Size = UDim2.fromOffset(222, 22),
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
			}))
			new("Frame", {
				Position = UDim2.fromOffset(x, y + 22),
				Size = UDim2.fromOffset(240, 2),
				BackgroundColor3 = C.OUTLINE,
				BackgroundTransparency = 0.7,
				BorderSizePixel = 0,
			}, panel)
		end
		return rows, marks
	end
	local keepRows = column(24, text("ui.rebirth.keepHead"), COLOR_GOOD_TEXT, "+")
	local loseRows = column(276, text("ui.rebirth.loseHead"), COLOR_LOSS, "x")

	-- Boutons : « Plus tard » et le bouton de confirmation à MAINTENIR (la barre se remplit dessus).
	local cancel = new("TextButton", {
		Position = UDim2.fromOffset(24, 362),
		Size = UDim2.fromOffset(190, 44),
		TextSize = 18,
		Text = text("ui.rebirth.cancel"),
	}, panel)
	BaseUI.skinButton(cancel, "creme")
	local confirmFace = new("Frame", {
		Position = UDim2.fromOffset(226, 362),
		Size = UDim2.fromOffset(290, 44),
		BackgroundColor3 = COLOR_LOCKED_FILL,
		ClipsDescendants = true,
	}, panel)
	rounded(confirmFace, 9)
	BaseUI.brass(confirmFace, 1.5)
	local progress = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.YELLOW,
		BorderSizePixel = 0,
	}, confirmFace)
	local confirm = new("TextButton", {
		Position = confirmFace.Position,
		Size = confirmFace.Size,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.25,
		TextWrapped = true,
		Text = text("ui.rebirth.hold"),
	}, panel)
	closeX.Activated:Connect(function()
		dim.Visible = false
	end)

	local canConfirm = false
	local holdingSince: number? = nil

	local function refresh()
		local level = number("Rebirths")
		local threshold = RebirthRules.threshold(level)
		local coins = number("Coins")
		local records = RebirthUI.readRecords()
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
		slotsCurrent.Text = tostring(math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity))
		slotsNext.Text = tostring(math.min(RebirthRules.slotsFor(level + 1), MuseumLayout.capacity))
		goalValue.Text = Format.number(coins) .. " / " .. Format.number(threshold)
		fill.Size = UDim2.fromScale(math.clamp(coins / math.max(1, threshold), 0, 1), 1)

		local reward = RebirthRules.rewardFor(level + 1)
		local bonus = ""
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
		bonusLabel.Text = string.gsub(bonus, "^%s*·%s*", "")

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

		-- Ce qui survit dépend du Rebirth qu'on fait (Settings.Rebirth.keepByLevel) ; la Réserve suit la même règle.
		local nextLevel = level + 1
		local lost, kept = readMuseum(records, evaluation.protect, nextLevel)
		local reserveKept, reserveLost =
			RebirthRules.planReserve(ReserveRules.decode(player:GetAttribute("ReserveItems")), nextLevel)
		local parts = {}
		for _, entry in lost do
			table.insert(parts, `{entry.count} {entry.name}`)
		end
		if reserveLost > 0 then
			table.insert(parts, text("ui.rebirth.loseReserve", reserveLost))
		end
		local keepRarity = nil
		for _, rarity in Relics.Rarities do
			if rarity.order == RebirthRules.keepOrderFor(nextLevel) then
				keepRarity = text(rarity.nameKey)
			end
		end
		keepRows[1].Text = text("ui.rebirth.keepRelicsFrom", keepRarity or "?", kept + #reserveKept)
		keepRows[2].Text = text("ui.rebirth.keepCodex")
		loseRows[1].Text = text("ui.rebirth.loseCoins")
		loseRows[2].Text = text("ui.rebirth.loseRelics", if #parts > 0 then table.concat(parts, ", ") else "0")

		confirmFace.BackgroundColor3 = if canConfirm then BaseUI.Colors.FOREST else COLOR_LOCKED_FILL -- vert sombre : la barre de maintien (vert vif) reste visible par-dessus
		confirm.TextColor3 = if canConfirm then BaseUI.Colors.WHITE else BaseUI.Colors.INK_SOFT
		confirm.TextStrokeTransparency = if canConfirm then 0.25 else 1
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
	-- À la manette : A (ou R2) maintenu sur le bouton choisi.
	local function holds(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
			or input.KeyCode == Enum.KeyCode.ButtonR2
	end
	confirm.InputBegan:Connect(function(input)
		if canConfirm and holds(input) then
			holdingSince = os.clock()
		end
	end)
	confirm.InputEnded:Connect(function(input)
		if holds(input) then
			stopHold()
		end
	end)
	confirm.SelectionLost:Connect(stopHold)
	dim:GetPropertyChangedSignal("Visible"):Connect(stopHold)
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
