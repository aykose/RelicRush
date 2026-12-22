--!strict

-- « Acheter et remplacer » : quand le musée est plein, le serveur répond err.museumFull à l'achat. Ce module ouvre alors une liste
-- des reliques que le joueur peut sacrifier (vendues à 50 %), il en choisit une, et le client renvoie BuyRelic(id, vitrine, item).
-- Ou bien « Mettre en Réserve » : BuyRelic(id, "reserve") achète sans rien vendre, la relique va dans la Réserve (2026-12-22).
-- La liste n'est qu'une AIDE d'affichage (lue sur les attributs des socles) : le serveur revalide tout (protections, prix, fonds).
-- Toutes les reliques du musée sont proposées, quelles que soient la rareté et la mutation (décision du propriétaire, 2026-12-22) ; seulement
-- hors coffres et hors vol. Les moins rentables viennent en premier.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ConveyorView = require(script.Parent.ConveyorView)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)

local C = BaseUI.Colors
local new = BaseUI.new

local PENDING_SECONDS = 1.5 -- l'erreur « musée plein » doit suivre de près l'appui sur Acheter
local ROW_HEIGHT = 56
local MAX_ROWS = 30
local CARD_WIDTH = 400
local CARD_HEIGHT = 400
local BUTTON_HEIGHT = 46

local ReplaceUI = {}

local player = Players.LocalPlayer
local current: ScreenGui? = nil
local pending: ConveyorView.ViewRelic? = nil
local pendingAt = -math.huge

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

type Candidate = { slot: number, itemId: string, name: string, color: Color3, income: number, sellPrice: number }

local function collectCandidates(): { Candidate }
	local list: { Candidate } = {}
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return list
	end
	for _, pedestal in museums:GetDescendants() do
		local slot = pedestal:GetAttribute("Slot")
		local itemId = pedestal:GetAttribute("ItemId")
		if
			type(slot) == "number"
			and type(itemId) == "string"
			and pedestal:GetAttribute("OwnerUserId") == player.UserId
			and pedestal:GetAttribute("Stolen") ~= true
			and not VaultRules.isVaultSlot(slot)
		then
			local rawMutation = pedestal:GetAttribute("MutationId")
			local mutation = if type(rawMutation) == "string" then rawMutation else nil
			local description = ConveyorView.describe({ itemId = itemId, mutationId = mutation })
			local sellPrice = RelicInfo.getSellPrice(itemId, mutation)
			if description ~= nil and sellPrice ~= nil then
				table.insert(list, {
					slot = slot,
					itemId = itemId,
					name = description.name,
					color = description.color,
					income = description.income,
					sellPrice = sellPrice,
				})
			end
		end
	end
	table.sort(list, function(a, b)
		if a.income ~= b.income then
			return a.income < b.income -- les moins rentables d'abord
		end
		return a.slot < b.slot
	end)
	return list
end

function ReplaceUI.close()
	if current ~= nil then
		current:Destroy()
		current = nil
	end
end

local function open(relic: ConveyorView.ViewRelic)
	local incoming = ConveyorView.describe(relic)
	if incoming == nil then
		return
	end
	ReplaceUI.close()
	local candidates = collectCandidates()
	local gui, card = BaseUI.modal("ReplaceGui", player:WaitForChild("PlayerGui"), {
		width = CARD_WIDTH,
		height = CARD_HEIGHT,
		accent = C.GOLD,
		accentLight = C.GOLD_LIGHT,
		title = text("ui.replace.title"),
	}, 0.08)
	current = gui

	local buttons = BaseUI.buttonBar(card, BUTTON_HEIGHT)
	BaseUI.button(buttons, text("ui.replace.cancel"), false, 1, 0.4).Activated:Connect(ReplaceUI.close)
	-- Deuxième choix (2026-12-22) : acheter sans rien vendre, la relique va dans la Réserve (sans revenu tant qu'elle n'est pas exposée).
	BaseUI.button(buttons, text("ui.replace.reserve"), true, 2, 0.6).Activated:Connect(function()
		ReplaceUI.close()
		Remotes.get(Remotes.Names.BuyRelic):FireServer(relic.id, "reserve", nil)
	end)

	new("TextLabel", {
		Position = UDim2.fromOffset(18, 80),
		Size = UDim2.new(1, -36, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = C.TEXT,
		Text = text("ui.replace.intro", incoming.name, Format.number(incoming.price)),
	}, card)

	local scroller = new("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(18, 126),
		Size = UDim2.new(1, -36, 1, -126 - BUTTON_HEIGHT - 36),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.GOLD,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromScale(0, 0),
	}, card)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroller)

	if #candidates == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, -8, 0, 80),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			TextWrapped = true,
			TextColor3 = C.MUTED,
			Text = text("ui.replace.none"),
		}, scroller)
		return
	end

	for index, candidate in candidates do
		if index > MAX_ROWS then
			break
		end
		local row = new("TextButton", {
			LayoutOrder = index,
			Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
			BackgroundColor3 = C.PARCH_LIGHT,
			AutoButtonColor = true,
			Text = "",
		}, scroller)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
		new("UIStroke", { Color = candidate.color, Thickness = 2 }, row)
		new("TextLabel", {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(0.6, -10, 0, 24),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = BaseUI.readable(candidate.color),
			Text = candidate.name,
		}, row)
		new("TextLabel", {
			Position = UDim2.fromOffset(10, 29),
			Size = UDim2.new(0.6, -10, 0, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.INK_SOFT,
			Text = text("ui.perSecond", Format.number(candidate.income)),
		}, row)
		new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.4, -10, 0, 40),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.GOLD_LIGHT,
			Text = text("ui.replace.sellFor", Format.number(candidate.sellPrice)),
		}, row)
		row.Activated:Connect(function()
			ReplaceUI.close()
			Remotes.get(Remotes.Names.BuyRelic):FireServer(relic.id, candidate.slot, candidate.itemId)
		end)
	end
end

-- BuyUI signale la relique que le joueur vient d'essayer d'acheter.
function ReplaceUI.noteBuy(relic: ConveyorView.ViewRelic)
	pending = relic
	pendingAt = os.clock()
end

-- Vrai si une demande d'achat vient d'être faite (la réponse « musée plein » va ouvrir le choix).
function ReplaceUI.isOpening(): boolean
	return pending ~= nil and os.clock() - pendingAt <= PENDING_SECONDS
end

function ReplaceUI.start()
	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any)
		if key == "err.museumFull" and pending ~= nil and os.clock() - pendingAt <= PENDING_SECONDS then
			local relic = pending
			pending = nil
			open(relic)
		end
	end)
end

return ReplaceUI
