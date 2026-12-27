--!strict

-- Ce que donne un Rebirth, en IMAGES (2026-12-27) : la même liste sert à la fenêtre du Rebirth (avant) et à l'écran de fête (après).
-- Affichage seulement ; les données viennent de Config/Rebirth, le versement est fait par RebirthService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local MuseumLayout = require(ReplicatedStorage.Shared.MuseumLayout)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local BaseUI = require(script.Parent.BaseUI)
local ModelView = require(script.Parent.ModelView)

local C = BaseUI.Colors
local new = BaseUI.new

local RebirthGains = {}

export type Gain = { icon: string, label: string, value: string?, item: string? }

local function text(key: string, ...: any): string
	return Locale.get(Players.LocalPlayer.LocaleId, key, ...)
end

-- Gains du Rebirth qui fait ARRIVER au niveau `level`, le plus tentant d'abord.
function RebirthGains.list(level: number): { Gain }
	local gains: { Gain } = {}
	local wing = RebirthRules.wingUnlockedAt(level)
	if wing ~= nil and wing.enabled then -- une Aile pas encore sortie n'est pas promise
		table.insert(gains, { icon = "museum", label = text("ui.rebirth.newWing", text(wing.nameKey)) })
	end
	local relic = RebirthRules.bonusRelicAt(level)
	if relic ~= nil then
		local info = RelicInfo.getItem(relic.item)
		table.insert(gains, {
			icon = "amphora",
			item = relic.item,
			label = if info ~= nil then text(info.nameKey) else relic.item,
		})
	end
	local gift = RebirthRules.giftAt(level)
	if gift ~= nil then
		if gift.gangues ~= nil then
			table.insert(gains, {
				icon = "gangue",
				label = text("ui.rebirth.gangue." .. gift.gangues.size),
				value = "×" .. gift.gangues.count,
			})
		end
		if gift.crate ~= nil then
			local crate = CrateRules.getCrate(gift.crate.id)
			table.insert(gains, {
				icon = if gift.crate.id == "choice" then "chest_choice" else "chest",
				label = if crate ~= nil then text(crate.nameKey) else gift.crate.id,
				value = "×" .. gift.crate.count,
			})
		end
		if gift.dynamite ~= nil then
			table.insert(gains, { icon = "bolt", label = text("hud.dynamite"), value = "×" .. gift.dynamite })
		end
		if gift.luckMinutes ~= nil then
			table.insert(gains, {
				icon = "flask",
				label = text("ui.rebirth.luck"),
				value = text("daily.short.minutes", gift.luckMinutes),
			})
		end
		if gift.fragments ~= nil then
			table.insert(gains, { icon = "gem", label = text("ui.rebirth.fragments"), value = "+" .. gift.fragments })
		end
	end
	local bonus = math.round((RebirthRules.incomeMultiplier(level) - RebirthRules.incomeMultiplier(level - 1)) * 100)
	table.insert(gains, { icon = "coin", label = text("ui.rebirth.income"), value = `+{bonus} %` })
	local slots = math.min(RebirthRules.slotsFor(level), MuseumLayout.capacity)
		- math.min(RebirthRules.slotsFor(level - 1), MuseumLayout.capacity)
	if slots > 0 then
		table.insert(gains, { icon = "frame", label = text("ui.rebirth.cases"), value = "+" .. slots })
	end
	local power = math.round((ToolRules.renownBonus(level) - ToolRules.renownBonus(level - 1)) * 100)
	if power > 0 then
		table.insert(gains, { icon = "pick", label = text("ui.rebirth.pickaxe"), value = `+{power} %` })
	end
	local title = RebirthRules.rewardFor(level)
	if title ~= nil then
		table.insert(gains, { icon = "crown", label = text("ui.rebirth.newTitle", text(title.nameKey)) })
	end
	return gains
end

-- Pose les cases (image, chiffre dessus, nom dessous) dans `parent` : `columns` colonnes, lignes centrées, le tout dans `width` x `height`.
function RebirthGains.draw(parent: Frame, gains: { Gain }, columns: number, width: number, height: number)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
	local GAP = 6
	local rows = math.ceil(#gains / columns)
	local cellWidth = (width - GAP * (columns - 1)) / columns
	local cellHeight = math.min(96, (height - GAP * (rows - 1)) / math.max(rows, 1))
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cellWidth, cellHeight),
		CellPadding = UDim2.fromOffset(GAP, GAP),
		FillDirectionMaxCells = columns,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
	for index, gain in gains do
		local cell = new("Frame", {
			LayoutOrder = index,
			BackgroundColor3 = C.OUTLINE,
			BackgroundTransparency = 0.6,
		}, parent)
		new("UICorner", { CornerRadius = UDim.new(0, 14) }, cell)
		local named = gain.value == nil -- titre, Aile, relique : pas de chiffre, un nom parfois long
		local labelHeight = if named then 32 else 20
		local side = cellHeight - labelHeight - 2
		local props = {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(if named then 0.5 else 0.3, 0, 0, 2),
			Size = UDim2.fromOffset(side, side),
		}
		local picture = BaseUI.icon(cell, gain.icon, table.clone(props))
		if gain.item ~= nil then
			ModelView.preview(cell, gain.item, C.BRASS, props, function()
				picture:Destroy()
			end)
		end
		if gain.value ~= nil then
			local value = new("TextLabel", {
				Position = UDim2.new(0.52, 0, 0, 2),
				Size = UDim2.new(0.48, -4, 0, side),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 25,
				TextColor3 = C.BRASS_LIGHT,
				Text = gain.value,
			}, cell)
			new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, value)
			BaseUI.fit(value, 12)
		end
		local label = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, -8, 0, labelHeight),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = if named then 14 else 16,
			TextWrapped = named,
			TextColor3 = C.TEXT,
			Text = gain.label,
		}, cell)
		if not named then
			BaseUI.fit(label, 10)
		end
	end
end

return RebirthGains
