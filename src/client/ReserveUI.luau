--!strict

-- RÉSERVE du musée (2026-12-22, ReserveRules) : stockage ILLIMITÉ de reliques hors vitrine (pas de revenu, jamais volé).
-- La liste vient de l'attribut ReserveItems écrit par le serveur (ReserveRules.encode). Le client n'envoie que des intentions :
-- ReserveExpose(entrée, vitrine?) et ReserveSell(entrée, item) ; le serveur revalide tout. « Exposer » ouvre un choix : la première
-- vitrine libre, ou un ÉCHANGE avec une relique posée (liste de MyRelicsUI). Vendre demande deux appuis (« Vendre » puis « Confirmer »).
-- Un petit bouton rond avec le nombre d'entrées apparaît à droite de l'écran tant que la Réserve n'est pas vide ; « Mes reliques » y mène aussi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ConveyorView = require(script.Parent.ConveyorView)
local MyRelicsUI = require(script.Parent.MyRelicsUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local ROW_HEIGHT = 54
local CONFIRM_SECONDS = 4

local ReserveUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

type Entry = {
	id: string,
	itemId: string,
	mutationId: string?,
	kept: boolean,
	name: string,
	color: Color3,
	income: number,
	sellPrice: number?,
	duplicate: boolean,
}

local function collect(): { Entry }
	local list: { Entry } = {}
	local raws = ReserveRules.decode(player:GetAttribute("ReserveItems"))
	local displayed: { string } = {}
	for _, relic in MyRelicsUI.collect() do
		table.insert(displayed, relic.itemId)
	end
	local duplicates = ReserveRules.duplicates(raws, displayed)
	for _, raw in raws do
		local description = ConveyorView.describe({ itemId = raw.item, mutationId = raw.mutation })
		if description ~= nil and raw.id ~= nil then
			table.insert(list, {
				id = raw.id,
				itemId = raw.item,
				mutationId = raw.mutation,
				kept = raw.kept == true,
				name = description.name,
				color = description.color,
				income = description.income,
				sellPrice = RelicInfo.getSellPrice(raw.item, raw.mutation),
				duplicate = duplicates[raw.item] == true,
			})
		end
	end
	return list
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in props do
		base[key] = value
	end
	return new("TextLabel", base, parent)
end

local function rowFrame(parent: Instance, order: number, color: Color3): Frame
	local row = new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		BackgroundColor3 = C.PARCH_LIGHT,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
	new("UIStroke", { Color = color, Thickness = 2 }, row)
	return row
end

local function rowButton(row: Instance, x: number, width: number, caption: string, skin: string): TextButton
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, x, 0.5, 0),
		Size = UDim2.fromOffset(width, 40),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextWrapped = true,
		Text = caption,
	}, row)
	BaseUI.skinButton(button, skin)
	return button
end

function ReserveUI.start()
	local gui = new("ScreenGui", {
		Name = "ReserveGui",
		ResetOnSpawn = false,
		DisplayOrder = 17,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Petit bouton rond (un sac) avec le nombre d'entrées. Visible seulement quand la Réserve n'est pas vide et que la fenêtre est fermée.
	local button = new("TextButton", {
		Name = "ReserveButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -84, 0, 288),
		Size = UDim2.fromOffset(56, 56),
		Text = "",
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, button) -- avant skinButton : il garde ce coin rond
	BaseUI.skinButton(button, "bronze")
	BaseUI.icon(button, "bag", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
	})
	local badge = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -4),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = C.BORDEAUX_LIGHT,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = C.TEXT,
		Text = "0",
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badge)
	BaseUI.brass(badge, 1)

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = 620,
		height = 372,
		title = text("ui.reserve"),
		icon = "bag",
		color = C.FOREST,
	})
	local hint = label(content, {
		Name = "Hint",
		Position = UDim2.fromOffset(20, 6),
		Size = UDim2.new(1, -40, 0, 22),
		TextSize = 14,
		TextColor3 = C.SEPIA,
		Text = text("ui.reserve.hint2"),
	})
	BaseUI.fit(hint, 10)
	local list = new("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(16, 32),
		Size = UDim2.new(1, -32, 1, -44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.OUTLINE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local scroll = BaseUI.scrollMemory(list)
	local empty = label(content, {
		Position = UDim2.fromOffset(20, 100),
		Size = UDim2.new(1, -40, 0, 40),
		TextSize = 18,
		TextColor3 = C.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("ui.reserve.empty"),
		Visible = false,
	})

	local picking: Entry? = nil -- entrée à exposer : la liste montre alors les vitrines possibles
	local armedId: string? = nil -- entrée dont le bouton affiche « Confirmer »
	local armedAt = -math.huge
	local lockedUntil = -math.huge
	local signature = ""
	local render: () -> ()

	local function ready(): boolean
		if os.clock() < lockedUntil then
			return false
		end
		lockedUntil = os.clock() + Settings.Reserve.actionCooldown + 0.1
		return true
	end

	local function clear()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	-- Choix de la vitrine : la première libre, ou un échange avec une relique posée.
	local function renderPicker(entry: Entry)
		hint.Text = text("ui.reserve.pick", entry.name)
		empty.Visible = false
		local top = rowFrame(list, 0, C.GOLD)
		local back = rowButton(top, -8, 110, text("ui.reserve.back"), "bronze")
		back.Activated:Connect(function()
			picking = nil
			signature = ""
			render()
		end)
		local free = rowButton(top, -126, 260, text("ui.reserve.freeCase"), "vert")
		free.Activated:Connect(function()
			if ready() then
				Remotes.get(Remotes.Names.ReserveExpose):FireServer(entry.id, nil)
				picking = nil
				signature = ""
				render()
			end
		end)
		for index, relic in MyRelicsUI.collect() do
			local row = rowFrame(list, index, relic.color)
			label(row, {
				Position = UDim2.fromOffset(10, 4),
				Size = UDim2.new(1, -150, 0, 24),
				TextSize = 17,
				TextColor3 = BaseUI.readable(relic.color),
				Text = relic.name,
			})
			label(row, {
				Position = UDim2.fromOffset(10, 29),
				Size = UDim2.new(1, -150, 0, 20),
				Font = Enum.Font.GothamMedium,
				TextSize = 14,
				TextColor3 = C.INK_SOFT,
				Text = text("ui.perSecond", Format.number(relic.income))
					.. "  ·  "
					.. text(if relic.vault then "ui.myRelics.vault" else "ui.myRelics.case", relic.slot),
			})
			local swap = rowButton(row, -8, 126, text("ui.reserve.swap"), "violet")
			swap.Activated:Connect(function()
				if ready() then
					Remotes.get(Remotes.Names.ReserveExpose):FireServer(entry.id, relic.slot)
					picking = nil
					signature = ""
					render()
				end
			end)
		end
	end

	local function renderList(entries: { Entry })
		hint.Text = text("ui.reserve.hint2")
		empty.Visible = #entries == 0
		for index, entry in entries do
			local row = rowFrame(list, index, entry.color)
			label(row, {
				Position = UDim2.fromOffset(10, 4),
				Size = UDim2.new(1, -290, 0, 24),
				TextSize = 17,
				TextColor3 = BaseUI.readable(entry.color),
				Text = entry.name,
			})
			label(row, {
				Position = UDim2.fromOffset(10, 29),
				Size = UDim2.new(1, -290, 0, 20),
				Font = Enum.Font.GothamMedium,
				TextSize = 14,
				TextColor3 = if entry.duplicate then C.GOLD_LIGHT else C.INK_SOFT,
				Text = text("ui.perSecond", Format.number(entry.income)) .. "  ·  " .. text(
					if entry.duplicate
						then "ui.reserve.duplicate"
						elseif entry.kept then "ui.reserve.kept"
						else "ui.reserve.waiting"
				),
			})
			local expose = rowButton(row, -150, 120, text("ui.reserve.expose"), "vert")
			expose.Activated:Connect(function()
				BaseUI.playClick()
				picking = entry
				armedId = nil
				signature = ""
				render()
			end)
			local price = entry.sellPrice
			if price ~= nil and price > 0 then
				local armed = armedId == entry.id
				local sell = rowButton(
					row,
					-8,
					136,
					if armed
						then text("ui.myRelics.confirm", Format.number(price))
						else text("ui.myRelics.sell", Format.number(price)),
					if armed then "velours" else "bronze"
				)
				sell.Activated:Connect(function()
					if armedId == entry.id and os.clock() - armedAt <= CONFIRM_SECONDS then
						if ready() then
							armedId = nil
							Remotes.get(Remotes.Names.ReserveSell):FireServer(entry.id, entry.itemId)
						end
					else
						armedId, armedAt = entry.id, os.clock()
					end
					signature = ""
					render()
				end)
			end
		end
	end

	render = function()
		local entries = collect()
		local parts: { string } = { tostring(armedId), if picking then "pick:" .. picking.id else "" }
		for _, entry in entries do
			table.insert(parts, entry.id .. (if entry.duplicate then "+" else ""))
		end
		if picking ~= nil then
			for _, relic in MyRelicsUI.collect() do
				table.insert(parts, `{relic.slot}:{relic.itemId}`)
			end
		end
		local now = table.concat(parts, "|")
		if now == signature then
			return
		end
		signature = now
		-- L'entrée choisie a disparu (vendue, posée toute seule) : retour à la liste.
		if picking ~= nil then
			local still = false
			for _, entry in entries do
				if entry.id == picking.id then
					still = true
				end
			end
			if not still then
				picking = nil
			end
		end
		local chosen = picking
		scroll.redraw(if chosen ~= nil then "pick:" .. chosen.id else "list", function()
			clear()
			if chosen ~= nil then
				renderPicker(chosen)
			else
				renderList(entries)
			end
		end)
	end

	local function refreshButton()
		local count = tonumber(player:GetAttribute("ReserveCount")) or 0
		badge.Text = tostring(count)
		button.Visible = count > 0 and not dim.Visible
	end

	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local function open()
		picking, armedId, signature = nil, nil, ""
		scroll.forget()
		dim.Visible = true
		render()
		refreshButton()
	end
	button.Activated:Connect(open)
	-- Enregistrement auprès de BaseUI (la fenêtre se ferme avec les autres panneaux) ; bouton FANTÔME : le vrai bouton se cache tout seul quand la Réserve est vide.
	local hudProxy =
		new("TextButton", { Name = "ReserveHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("reserve", dim, hudProxy, open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshButton)
	for _, name in { "ReserveCount", "ReserveItems" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dim.Visible then
				render()
			end
			refreshButton()
		end)
	end
	-- Le « Confirmer » retombe après quelques secondes ; la liste des vitrines suit les changements du musée.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if dim.Visible then
				if armedId ~= nil and os.clock() - armedAt > CONFIRM_SECONDS then
					armedId = nil
					signature = ""
				end
				render()
			end
		end
	end)
	refreshButton()
end

return ReserveUI
