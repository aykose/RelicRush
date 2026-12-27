--!strict

-- Fenêtre du Rebirth (2026-12-27, demandes du propriétaire : peu de texte, mais on doit comprendre ce qu'il faut et ce qu'on perd).
-- Trois blocs bien séparés : IL TE FAUT à gauche (pièces et reliques dans la même liste, avec « Tu l'as » / « En Réserve » / « À trouver »),
-- TU GAGNES au milieu, en vedette, TU PERDS à droite. Puis le bouton à MAINTENIR qui envoie RequestRebirth.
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
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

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
	-- Un bloc : fond de sa couleur, bord, titre en gélule à cheval sur le haut. Rend la liste (verticale) où poser les lignes.
	local BLOCK_TOP, BLOCK_HEIGHT, GAP = 16, 284, 6
	local LIST_HEIGHT = BLOCK_HEIGHT - 30
	local function block(name: string, x: number, width: number, headKey: string, color: Color3, rim: Color3): Frame
		local frame = new("Frame", {
			Name = name,
			Position = UDim2.fromOffset(x, BLOCK_TOP),
			Size = UDim2.fromOffset(width, BLOCK_HEIGHT),
			BackgroundColor3 = C.WHITE,
		}, content)
		rounded(frame, 20)
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(color:Lerp(C.OUTLINE, 0.25), color:Lerp(C.OUTLINE, 0.6)),
		}, frame)
		new("UIStroke", { Color = rim, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
		local head = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(math.min(width - 30, 160), 32),
			BackgroundColor3 = rim,
			ZIndex = 5,
		}, frame)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, head)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, head)
		outlined(label(head, { Size = UDim2.fromScale(1, 1), TextSize = 20, Text = text(headKey), ZIndex = 6 }))
		local list = new("Frame", {
			Position = UDim2.fromOffset(10, 22),
			Size = UDim2.new(1, -20, 0, LIST_HEIGHT),
			BackgroundTransparency = 1,
		}, frame)
		new("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, GAP),
		}, list)
		return list
	end
	local NEED_WIDTH, GAIN_WIDTH, LOSE_WIDTH = 254, 236, 170
	local needList = block("Need", 20, NEED_WIDTH, "ui.rebirth.needHead", C.BLUE, C.BLUE)
	local gainList = block("Gain", 284, GAIN_WIDTH, "ui.rebirth.gainHead", GREEN, Color3.fromRGB(214, 149, 43))
	local loseList = block("Lose", 530, LOSE_WIDTH, "ui.rebirth.loseHead", RED, RED)
	local function heightFor(count: number, most: number): number
		return math.min(most, (LIST_HEIGHT - GAP * (count - 1)) / math.max(count, 1))
	end
	local function picture3D(parent: Instance, icon: string, item: string?, color: Color3, props: { [string]: any })
		local picture = BaseUI.icon(parent, icon, table.clone(props))
		if item ~= nil then
			ModelView.preview(parent :: GuiObject, item, color, props, function()
				picture:Destroy()
			end)
		end
	end

	-- IL TE FAUT. `share` : 0 à 1, remplit la gélule (pièces, set, mutations) ; `state` : texte de cette gélule.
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
	local shownKey = "" -- les lignes (modèles 3D) ne sont refaites que si les conditions changent ; sinon seules les gélules bougent
	local bands: { { fill: Frame, value: TextLabel } } = {}
	local function drawNeeds(needs: { Need })
		local parts = {}
		for _, need in needs do
			table.insert(parts, `{need.item or need.name}:{need.have}:{need.waiting == true}`)
		end
		local key = table.concat(parts, "|")
		if key ~= shownKey then
			shownKey = key
			clearRow(needList)
			table.clear(bands)
			local height = heightFor(#needs, 78)
			local bandHeight = math.min(26, height * 0.44)
			for index, need in needs do
				local row = new("Frame", {
					Name = "Need" .. index,
					LayoutOrder = index,
					Size = UDim2.new(1, 0, 0, height),
					BackgroundTransparency = 1,
				}, needList)
				-- Vignette de la relique, sur la couleur de sa rareté.
				local tile = new("Frame", {
					Size = UDim2.fromOffset(height, height),
					BackgroundColor3 = need.color:Lerp(C.OUTLINE, 0.15),
				}, row)
				rounded(tile, 14)
				new("UIStroke", {
					Color = if need.have then C.BRASS else C.OUTLINE,
					Thickness = 2.5,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}, tile)
				picture3D(tile, need.icon or "amphora", need.item, need.color, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.94, 0.94),
				})
				if need.have then
					BaseUI.icon(tile, "check", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(1, -6, 0, 8),
						Size = UDim2.fromScale(0.46, 0.46),
						ZIndex = 5,
					})
				end
				local left = height + 10
				BaseUI.fit(
					outlined(label(row, {
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.new(0, left, 0.5, 0),
						Size = UDim2.new(1, -left, 0, 24),
						TextSize = 19,
						TextXAlignment = Enum.TextXAlignment.Left,
						Text = need.name,
					})),
					10
				)
				local band = new("Frame", {
					Position = UDim2.new(0, left, 0.5, 3),
					Size = UDim2.new(1, -left, 0, bandHeight),
					BackgroundColor3 = if need.have
						then GREEN
						elseif need.waiting then Color3.fromRGB(190, 126, 34)
						elseif need.share ~= nil then C.PARCH_DARK
						else RED,
				}, row)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, band)
				local fill = new("Frame", {
					Size = UDim2.fromScale(0, 1),
					BackgroundColor3 = Color3.fromRGB(214, 149, 43),
					Visible = false,
				}, band)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
				local value = BaseUI.fit(
					outlined(label(band, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.new(1, -12, 1, 0),
						TextSize = 17,
						Text = need.state,
						ZIndex = 3,
					})),
					10
				)
				bands[index] = { fill = fill, value = value }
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

	-- TU GAGNES : une ligne par gain, l'image, le chiffre en grand, le nom.
	type Gain = { icon: string, label: string, value: string?, item: string? }
	local gainKey = ""
	local function drawGains(gains: { Gain })
		local parts = {}
		for _, gain in gains do
			table.insert(parts, `{gain.icon}:{gain.label}:{gain.value or ""}`)
		end
		local key = table.concat(parts, "|")
		if key == gainKey then
			return
		end
		gainKey = key
		clearRow(gainList)
		local height = heightFor(#gains, 68)
		for index, gain in gains do
			local row = new("Frame", {
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, height),
				BackgroundColor3 = C.OUTLINE,
				BackgroundTransparency = 0.65,
			}, gainList)
			rounded(row, 14)
			picture3D(row, gain.icon, gain.item, C.BRASS, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 4, 0.5, 0),
				Size = UDim2.fromOffset(height - 4, height - 4),
			})
			local left = height + 8
			if gain.value ~= nil then
				outlined(label(row, {
					Position = UDim2.fromOffset(left, 0),
					Size = UDim2.new(0, 72, 1, 0),
					TextSize = 27,
					TextColor3 = C.BRASS_LIGHT,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = gain.value,
				}))
				left += 76
			end
			local name = outlined(label(row, {
				Position = UDim2.fromOffset(left, 0),
				Size = UDim2.new(1, -left - 4, 1, 0),
				TextSize = if gain.value ~= nil then 19 else 17,
				TextWrapped = gain.value == nil, -- titre, Aile, relique : un nom long passe sur deux lignes
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = gain.label,
			}))
			if gain.value ~= nil then
				BaseUI.fit(name, 10)
			end
		end
	end

	-- TU PERDS : l'image, ce que c'est, et une précision en petit.
	type Loss = { icon: string, label: string, detail: string? }
	local lossKey = ""
	local function drawLosses(losses: { Loss })
		local parts = {}
		for _, loss in losses do
			table.insert(parts, `{loss.label}:{loss.detail or ""}`)
		end
		local key = table.concat(parts, "|")
		if key == lossKey then
			return
		end
		lossKey = key
		clearRow(loseList)
		for index, loss in losses do
			local cell = new("Frame", {
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, if loss.detail ~= nil then 122 else 104),
				BackgroundTransparency = 1,
			}, loseList)
			BaseUI.icon(cell, loss.icon, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(68, 68),
			})
			BaseUI.fit(
				outlined(label(cell, {
					Position = UDim2.fromOffset(0, 70),
					Size = UDim2.new(1, 0, 0, 24),
					TextSize = 19,
					Text = loss.label,
				})),
				10
			)
			if loss.detail ~= nil then
				BaseUI.fit(
					label(cell, {
						Position = UDim2.fromOffset(0, 94),
						Size = UDim2.new(1, 0, 0, 20),
						TextSize = 15,
						TextColor3 = Color3.fromRGB(255, 190, 180),
						Text = loss.detail,
					}),
					10
				)
			end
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

		-- Ce qu'on gagne, le plus tentant d'abord.
		local gains: { Gain } = {}
		local wingReward = RebirthRules.wingUnlockedAt(level + 1)
		if wingReward ~= nil and wingReward.enabled then -- une Aile pas encore sortie n'est pas promise
			table.insert(gains, { icon = "museum", label = text("ui.rebirth.newWing", text(wingReward.nameKey)) })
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
		local bonus =
			math.round((RebirthRules.incomeMultiplier(level + 1) - RebirthRules.incomeMultiplier(level)) * 100)
		table.insert(gains, { icon = "coin", label = text("ui.rebirth.income"), value = `+{bonus} %` })
		local slots = math.min(RebirthRules.slotsFor(level + 1), MuseumLayout.capacity)
			- math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity)
		if slots > 0 then
			table.insert(gains, { icon = "frame", label = text("ui.rebirth.cases"), value = `+{slots}` })
		end
		local power = math.round((ToolRules.renownBonus(level + 1) - ToolRules.renownBonus(level)) * 100)
		if power > 0 then
			table.insert(gains, { icon = "pick", label = text("ui.rebirth.pickaxe"), value = `+{power} %` })
		end
		local reward = RebirthRules.rewardFor(level + 1)
		if reward ~= nil then
			table.insert(gains, { icon = "crown", label = text("ui.rebirth.newTitle", text(reward.nameKey)) })
		end
		drawGains(gains)

		-- Ce qu'on perd : la règle (« Épique et moins ») et le nombre exact, calculé comme le serveur (musée + Réserve).
		local lost = RebirthRules.plan(records, evaluation.protect, level + 1)
		local _, lostReserve = RebirthRules.planReserve(reserve, level + 1)
		local lostCount = #lost + lostReserve
		local losses: { Loss } = { { icon = "coin", label = text("ui.rebirth.allCoins") } }
		local loseKey = RebirthRules.loseRarityKey(level + 1)
		if loseKey ~= nil then
			table.insert(losses, {
				icon = "amphora",
				label = text("ui.rebirth.andBelow", text(loseKey)),
				detail = if lostCount > 0
					then text(if lostCount > 1 then "ui.rebirth.lostRelics" else "ui.rebirth.lostRelic", lostCount)
					elseif #evaluation.items > 0 then text("ui.rebirth.exceptAsked")
					else nil,
			})
		end
		drawLosses(losses)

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
