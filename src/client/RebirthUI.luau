--!strict

-- Fenêtre du Rebirth (2026-12-27, demandes du propriétaire : peu de texte, mais on doit comprendre ce qu'il faut et ce qu'on perd).
-- En haut IL TE FAUT : une carte par condition (pièces, reliques en couleur avec leur nom, et « Tu l'as » / « En Réserve » / « À trouver »).
-- En bas TU GAGNES / TU PERDS / TU GARDES en images, puis le bouton à MAINTENIR qui envoie RequestRebirth.
-- Affichage seulement : le serveur recalcule tout et refuse si besoin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local MuseumLayout = require(ReplicatedStorage.Shared.MuseumLayout)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local HOLD_SECONDS = 1.5 -- maintien du bouton de confirmation

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local ModelView = require(script.Parent.ModelView)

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
		Font = Enum.Font.FredokaOne,
		TextSize = 19,
		Text = text("ui.rebirth"),
	}, gui)
	BaseUI.skinButton(openButton, "bois")

	local C = BaseUI.Colors
	local WIDTH, HEIGHT = 720, 404
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local panel, content, closeX = ClassicUI.window(dim, {
		width = WIDTH,
		height = HEIGHT,
		title = "Rebirth",
		icon = "rebirth",
	})
	local titleLabel: TextLabel = (panel :: any).Title
	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = 1
		props.Font = Enum.Font.FredokaOne
		props.TextColor3 = props.TextColor3 or C.TEXT
		return new("TextLabel", props, parent)
	end

	local GREEN, RED = Color3.fromRGB(58, 138, 84), Color3.fromRGB(178, 38, 52)
	local function outlined(target: TextLabel): TextLabel
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, target)
		return target
	end
	local function clearRow(row: Instance)
		for _, child in row:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end
	local function rowOf(parent: Instance, y: number, height: number, gap: number): Frame
		local row = new("Frame", {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, height),
			BackgroundTransparency = 1,
		}, parent)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}, row)
		return row
	end

	-- IL TE FAUT : une carte par condition.
	label(content, {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 20,
		TextColor3 = C.BRASS_LIGHT,
		Text = text("ui.rebirth.needHead"),
	})
	local CARD_HEIGHT = 158
	local needRow = rowOf(content, 28, CARD_HEIGHT, 10)

	-- `share` : 0 à 1, remplit le bandeau du bas (pièces, set, mutations) ; `state` : texte de ce bandeau.
	type Need = {
		item: string?,
		name: string,
		color: Color3,
		have: boolean,
		icon: string?,
		state: string,
		share: number?,
		waiting: boolean?, -- possédée mais en Réserve : il reste à l'exposer
	}
	local shownKey = "" -- les cartes (modèles 3D) ne sont refaites que si les conditions changent ; sinon seuls les bandeaux bougent
	local bands: { { fill: Frame, value: TextLabel } } = {}
	local function drawNeeds(needs: { Need })
		local parts = {}
		for _, need in needs do
			table.insert(parts, `{need.item or need.name}:{need.have}:{need.waiting == true}`)
		end
		local key = table.concat(parts, "|")
		if key ~= shownKey then
			shownKey = key
			clearRow(needRow)
			table.clear(bands)
			local width = math.min(150, (WIDTH - 40 - 10 * (#needs - 1)) / math.max(#needs, 1))
			for index, need in needs do
				local card = new("Frame", {
					Name = "Need" .. index,
					LayoutOrder = index,
					Size = UDim2.fromOffset(width, CARD_HEIGHT - 8),
					BackgroundColor3 = C.WHITE,
				}, needRow)
				rounded(card, 18)
				new("UIGradient", {
					Rotation = 90,
					Color = ColorSequence.new(need.color:Lerp(C.WHITE, 0.15), need.color:Lerp(C.OUTLINE, 0.55)),
				}, card)
				new("UIStroke", {
					Color = if need.have then C.BRASS else C.OUTLINE,
					Thickness = 3,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}, card)
				local pictureProps = {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 6),
					Size = UDim2.fromOffset(84, 84),
				}
				local picture = BaseUI.icon(card, need.icon or "amphora", table.clone(pictureProps))
				if need.item ~= nil then
					ModelView.preview(card, need.item, need.color, pictureProps, function()
						picture:Destroy()
					end)
				end
				BaseUI.fit(
					outlined(label(card, {
						Position = UDim2.fromOffset(6, 92),
						Size = UDim2.new(1, -12, 0, 24),
						TextSize = 18,
						Text = need.name,
						ZIndex = 3,
					})),
					11
				)
				local band = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -6),
					Size = UDim2.new(1, -14, 0, 26),
					BackgroundColor3 = if need.have
						then GREEN
						elseif need.waiting then C.BRASS
						elseif need.share ~= nil then C.PARCH_DARK
						else RED,
					ZIndex = 3,
				}, card)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, band)
				local fill = new("Frame", {
					Size = UDim2.fromScale(0, 1),
					BackgroundColor3 = Color3.fromRGB(214, 149, 43),
					Visible = false,
					ZIndex = 3,
				}, band)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
				local value = BaseUI.fit(
					outlined(label(band, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.new(1, -12, 1, 0),
						TextSize = 17,
						Text = need.state,
						ZIndex = 4,
					})),
					10
				)
				bands[index] = { fill = fill, value = value }
				if need.have then
					BaseUI.icon(card, "check", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(1, -12, 0, 12),
						Size = UDim2.fromOffset(38, 38),
						ZIndex = 5,
					})
				end
			end
		end
		for index, need in needs do
			local band = bands[index]
			band.value.Text = need.state
			local share = if need.have then 0 else math.clamp(need.share or 0, 0, 1)
			band.fill.Size = UDim2.fromScale(share, 1)
			band.fill.Visible = share > 0.08
		end
	end

	-- TU GAGNES / TU PERDS / TU GARDES : trois cadres, des images et un ou deux mots.
	type Chip = { icon: string, label: string, value: string?, item: string? }
	local BOX_HEIGHT = 104
	local function box(x: number, width: number, headKey: string, color: Color3): Frame
		local frame = new("Frame", {
			Position = UDim2.fromOffset(x, 194),
			Size = UDim2.fromOffset(width, BOX_HEIGHT),
			BackgroundColor3 = color:Lerp(C.OUTLINE, 0.6),
		}, content)
		rounded(frame, 18)
		new("UIStroke", { Color = color, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
		label(frame, {
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 17,
			TextColor3 = color:Lerp(C.WHITE, 0.55),
			Text = text(headKey),
		})
		return rowOf(frame, 24, BOX_HEIGHT - 26, 4)
	end
	local gainRow = box(20, 240, "ui.rebirth.gainHead", GREEN)
	local loseRow = box(270, 205, "ui.rebirth.loseHead", RED)
	local keepRow = box(485, 215, "ui.rebirth.keepHead", C.BRASS)
	local chipKeys: { [Instance]: string } = {}
	local function drawChips(row: Frame, width: number, chips: { Chip })
		local parts = {}
		for _, chip in chips do
			table.insert(parts, `{chip.icon}:{chip.label}:{chip.value or ""}`)
		end
		local key = table.concat(parts, "|")
		if chipKeys[row] == key then
			return
		end
		chipKeys[row] = key
		clearRow(row)
		local each = math.min(104, (width - 12 - 4 * (#chips - 1)) / math.max(#chips, 1))
		for index, chip in chips do
			local cell = new("Frame", {
				LayoutOrder = index,
				Size = UDim2.new(0, each, 1, 0),
				BackgroundTransparency = 1,
			}, row)
			local pictureProps = {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(52, 52),
			}
			local picture = BaseUI.icon(cell, chip.icon, table.clone(pictureProps))
			if chip.item ~= nil then
				ModelView.preview(cell, chip.item, C.BRASS, pictureProps, function()
					picture:Destroy()
				end)
			end
			if chip.value ~= nil then
				outlined(label(cell, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 30),
					Size = UDim2.new(1, 0, 0, 22),
					TextSize = 20,
					Text = chip.value,
					ZIndex = 4,
				}))
			end
			BaseUI.fit(
				label(cell, {
					Position = UDim2.fromOffset(0, 53),
					Size = UDim2.new(1, 0, 0, 20),
					TextSize = 16,
					Text = chip.label,
				}),
				10
			)
		end
	end

	-- Bouton à maintenir : une bande claire le remplit.
	local confirm = new("TextButton", {
		Name = "Confirm",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(340, 52),
		TextSize = 24,
		Text = "",
	}, content)
	local confirmKind = "bois"
	BaseUI.skinButton(confirm, confirmKind)
	local holdArea = new("Frame", {
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -11),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Active = false,
	}, confirm)
	local progress = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.WHITE,
		BackgroundTransparency = 0.5,
		Active = false,
	}, holdArea)
	rounded(progress, 19)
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
		-- Conditions.
		local inReserve: { [string]: boolean } = {}
		local reserve = ReserveRules.decode(player:GetAttribute("ReserveItems"))
		for _, entry in reserve do
			inReserve[entry.item] = true
		end
		local function stateOf(have: boolean, waiting: boolean): string
			return text(
				if have
					then "ui.rebirth.stateHave"
					elseif waiting then "ui.rebirth.stateReserve"
					else "ui.rebirth.stateMissing"
			)
		end
		local needs: { Need } = {
			{
				name = text("ui.rebirth.coins"),
				color = Color3.fromRGB(150, 92, 34),
				have = coins >= threshold,
				icon = "coin",
				state = if coins >= threshold
					then Format.number(threshold)
					else Format.number(coins) .. " / " .. Format.number(threshold),
				share = coins / math.max(1, threshold),
			},
		}
		for _, entry in evaluation.items do
			local item = if entry.item ~= nil then RelicInfo.getItem(entry.item) else nil
			local rarity = if entry.item ~= nil
				then RelicInfo.getItemRarity(entry.item)
				else RelicInfo.getRarity(entry.rarity or "")
			local waiting = not entry.have and entry.item ~= nil and inReserve[entry.item] == true
			table.insert(needs, {
				item = entry.item,
				name = if item ~= nil
					then text(item.nameKey)
					elseif rarity ~= nil then text("ui.rebirth.rarityOrBetter", text(rarity.nameKey))
					else entry.item or "?",
				color = if rarity then rarity.color else C.BRASS,
				have = entry.have,
				waiting = waiting,
				state = stateOf(entry.have, waiting),
			})
		end
		if evaluation.mutatedNeed > 0 then
			table.insert(needs, {
				name = text("ui.rebirth.mutated"),
				color = C.PURPLE,
				have = evaluation.mutatedHave >= evaluation.mutatedNeed,
				icon = "star",
				state = `{evaluation.mutatedHave} / {evaluation.mutatedNeed}`,
				share = evaluation.mutatedHave / evaluation.mutatedNeed,
			})
		end
		if evaluation.setWing ~= nil then
			table.insert(needs, {
				name = text("ui.rebirth.set", text("wing." .. string.lower(evaluation.setWing))),
				color = C.BLUE,
				have = evaluation.setHave >= evaluation.setNeed,
				icon = "book",
				state = `{evaluation.setHave} / {evaluation.setNeed}`,
				share = evaluation.setHave / math.max(1, evaluation.setNeed),
			})
		end
		drawNeeds(needs)

		-- Ce qu'on gagne.
		local bonus =
			math.round((RebirthRules.incomeMultiplier(level + 1) - RebirthRules.incomeMultiplier(level)) * 100)
		local gains: { Chip } = { { icon = "coin", label = text("ui.rebirth.income"), value = `+{bonus} %` } }
		local slots = math.min(RebirthRules.slotsFor(level + 1), MuseumLayout.capacity)
			- math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity)
		if slots > 0 then
			table.insert(gains, { icon = "frame", label = text("ui.rebirth.cases"), value = `+{slots}` })
		end
		local reward = RebirthRules.rewardFor(level + 1)
		if reward ~= nil then
			table.insert(gains, { icon = "crown", label = text(reward.nameKey) })
		end
		local wingReward = RebirthRules.wingUnlockedAt(level + 1)
		if wingReward ~= nil then
			table.insert(gains, { icon = "museum", label = text(wingReward.nameKey) })
		end
		local relicReward = RebirthRules.bonusRelicAt(level + 1)
		if relicReward ~= nil then
			local info = RelicInfo.getItem(relicReward.item)
			table.insert(gains, {
				icon = "amphora",
				item = relicReward.item,
				label = if info ~= nil then text(info.nameKey) else relicReward.item,
			})
		end
		drawChips(gainRow, 240, gains)

		-- Ce qu'on perd et ce qu'on garde : le même calcul que le serveur (musée + Réserve).
		local lost = RebirthRules.plan(records, evaluation.protect, level + 1)
		local _, lostReserve = RebirthRules.planReserve(reserve, level + 1)
		local lostCount = #lost + lostReserve
		local losses: { Chip } = { { icon = "coin", label = text("ui.rebirth.allCoins") } }
		if lostCount > 0 then
			table.insert(losses, {
				icon = "amphora",
				label = text(if lostCount > 1 then "ui.rebirth.lostRelics" else "ui.rebirth.lostRelic", lostCount),
			})
		end
		drawChips(loseRow, 205, losses)
		local keepKey = RebirthRules.keepRarityKey(level + 1)
		local kept: { Chip } = {}
		if keepKey ~= nil then
			table.insert(kept, { icon = "gem", label = text("ui.rebirth.andUp", text(keepKey)) })
		end
		if #evaluation.items > 0 then
			table.insert(kept, { icon = "check", label = text("ui.rebirth.asked") })
		end
		drawChips(keepRow, 215, kept)

		confirm.Text = if canConfirm
			then text("ui.rebirth.go", bonus)
			elseif not evaluation.available then text("ui.rebirth.soon")
			elseif coins < threshold then text("ui.missing", Format.number(threshold - coins))
			else text("ui.rebirth.needRelics")
		local kind = if canConfirm then "laiton" else "bois"
		if kind ~= confirmKind then
			confirmKind = kind
			BaseUI.skinButton(confirm, kind)
		end
		BaseUI.aura(confirm, canConfirm)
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
	player:GetAttributeChangedSignal("ReserveItems"):Connect(onChange)
	refresh()
end

return RebirthUI
