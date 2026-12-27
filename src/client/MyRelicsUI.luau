--!strict

-- « Mes reliques » : la liste de MES vitrines et coffres, avec le revenu de chacune et un bouton « Vendre » utilisable de n'importe où (plus besoin de marcher jusqu'au socle).
-- Ouvert depuis le Catalogue. C'est de l'AFFICHAGE : la liste est lue sur les attributs des socles (ItemId, MutationId, Slot, OwnerUserId) ; le client n'envoie que SellRelic(vitrine, item),
-- le même message que l'invite du socle, et le serveur revalide tout (relique cherchée dans la sauvegarde, prix, verrou de vol, cadence). Vendre demande DEUX appuis (« Vendre » puis
-- « Confirmer ») ; une relique exigée par le prochain Rebirth est marquée d'une étoile. Pas de déplacement vers un coffre ici : le serveur l'exige près du socle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ConveyorView = require(script.Parent.ConveyorView)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)

local C = BaseUI.Colors
local new = BaseUI.new

local ROW_HEIGHT = 54
local CONFIRM_SECONDS = 3 -- le bouton « Confirmer » redevient « Vendre » après ce délai

local MyRelicsUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

export type Entry = {
	slot: number,
	itemId: string,
	mutationId: string?,
	name: string,
	color: Color3,
	income: number,
	sellPrice: number?,
	vault: boolean,
	required: boolean,
}

function MyRelicsUI.collect(): { Entry }
	local list: { Entry } = {}
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return list
	end
	local rebirths = tonumber(player:GetAttribute("Rebirths")) or 0
	for _, pedestal in museums:GetDescendants() do
		local slot = pedestal:GetAttribute("Slot")
		local itemId = pedestal:GetAttribute("ItemId")
		if
			type(slot) == "number"
			and type(itemId) == "string"
			and pedestal:GetAttribute("OwnerUserId") == player.UserId
			and pedestal:GetAttribute("Stolen") ~= true
		then
			local mutationId = pedestal:GetAttribute("MutationId")
			local mutation = if type(mutationId) == "string" then mutationId else nil
			local description = ConveyorView.describe({ itemId = itemId, mutationId = mutation })
			if description ~= nil then
				table.insert(list, {
					slot = slot,
					itemId = itemId,
					mutationId = mutation,
					name = description.name,
					color = description.color,
					income = description.income,
					sellPrice = RelicInfo.getSellPrice(itemId, mutation),
					vault = VaultRules.isVaultSlot(slot),
					required = RebirthRules.isRequiredItem(itemId, rebirths),
				})
			end
		end
	end
	table.sort(list, function(a, b)
		if a.vault ~= b.vault then
			return not a.vault
		end
		if a.income ~= b.income then
			return a.income > b.income -- les plus rentables d'abord
		end
		return a.slot < b.slot
	end)
	return list
end

function MyRelicsUI.start()
	local gui = new("ScreenGui", {
		Name = "MyRelicsGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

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
		title = text("ui.myRelics"),
		icon = "chest",
		color = C.FOREST,
	})

	-- Lien vers la Réserve (2026-12-22) : les reliques rangées et celles qui attendent une vitrine.
	local reserveLink = new("TextButton", {
		Name = "OpenReserve",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 0),
		Size = UDim2.fromOffset(150, 30),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		Text = text("ui.reserve.open", 0),
	}, content)
	BaseUI.skinButton(reserveLink, "violet")
	reserveLink.Activated:Connect(function()
		BaseUI.playClick()
		BaseUI.openPanel("reserve")
	end)
	local function refreshLink()
		reserveLink.Text = text("ui.reserve.open", tonumber(player:GetAttribute("ReserveCount")) or 0)
	end
	player:GetAttributeChangedSignal("ReserveCount"):Connect(refreshLink)
	refreshLink()
	local hint = new("TextLabel", {
		Position = UDim2.fromOffset(20, 6),
		Size = UDim2.new(1, -200, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = C.SEPIA,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text("ui.myRelics.hint"),
	}, content)
	BaseUI.fit(hint, 10)
	local list = new("ScrollingFrame", {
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
	local empty = new("TextLabel", {
		Position = UDim2.fromOffset(20, 90),
		Size = UDim2.new(1, -40, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = C.MUTED,
		Text = text("ui.myRelics.empty"),
		Visible = false,
	}, content)

	local armedSlot: number? = nil -- vitrine dont le bouton affiche « Confirmer »
	local armedAt = -math.huge
	local lockedUntil = -math.huge -- cadence de vente : pas d'appui avant ce moment (le serveur limite aussi)
	local signature = ""
	local render: () -> ()

	local function draw(entries: { Entry })
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		empty.Visible = #entries == 0
		for index, entry in entries do
			local row = new("Frame", {
				LayoutOrder = index,
				Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
				BackgroundColor3 = C.PARCH_LIGHT,
			}, list)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
			new("UIStroke", { Color = entry.color, Thickness = 2 }, row)
			new("TextLabel", {
				Position = UDim2.fromOffset(10, 4),
				Size = UDim2.new(1, -262, 0, 24),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextSize = 17,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = BaseUI.readable(entry.color),
				Text = (if entry.required then "★ " else "") .. entry.name,
			}, row)
			new("TextLabel", {
				Position = UDim2.fromOffset(10, 29),
				Size = UDim2.new(1, -262, 0, 20),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.INK_SOFT,
				Text = text("ui.perSecond", Format.number(entry.income))
					.. "  ·  "
					.. text(if entry.vault then "ui.myRelics.vault" else "ui.myRelics.case", entry.slot),
			}, row)
			-- Ranger dans la Réserve (2026-12-22) : un appui, la relique quitte la vitrine (sans revenu, jamais volée).
			local store = new("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -150, 0.5, 0),
				Size = UDim2.fromOffset(96, 40),
				Font = Enum.Font.GothamBold,
				TextSize = 15,
				TextWrapped = true,
				Text = text("ui.reserve.store"),
			}, row)
			BaseUI.skinButton(store, "bleu")
			store.Activated:Connect(function()
				if os.clock() < lockedUntil then
					return
				end
				lockedUntil = os.clock() + Settings.Reserve.actionCooldown + 0.1
				Remotes.get(Remotes.Names.ReserveStore):FireServer(entry.slot, entry.itemId)
			end)
			local price = entry.sellPrice
			if price ~= nil and price > 0 then
				local armed = armedSlot == entry.slot
				local button = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(136, 40),
					Font = Enum.Font.GothamBold,
					TextSize = 15,
					TextWrapped = true,
					Text = if armed
						then text("ui.myRelics.confirm", Format.number(price))
						else text("ui.myRelics.sell", Format.number(price)),
				}, row)
				BaseUI.skinButton(button, if armed then "velours" else "bronze")
				button.Activated:Connect(function()
					if os.clock() < lockedUntil then
						return
					end
					if armedSlot == entry.slot and os.clock() - armedAt <= CONFIRM_SECONDS then
						armedSlot = nil
						lockedUntil = os.clock() + Settings.Museum.sellCooldown + 0.1
						Remotes.get(Remotes.Names.SellRelic):FireServer(entry.slot, entry.itemId)
					else
						armedSlot, armedAt = entry.slot, os.clock()
					end
					signature = "" -- redessine (texte du bouton)
					render()
				end)
			else
				new("TextLabel", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(130, 40),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBold,
					TextSize = 13,
					TextWrapped = true,
					TextColor3 = C.MUTED,
					Text = text("ui.myRelics.unsellable"),
				}, row)
			end
		end
	end

	render = function()
		local entries = MyRelicsUI.collect()
		-- Pas de reconstruction si rien n'a changé (la liste se rafraîchit toutes les 0,5 s tant que la fenêtre est ouverte).
		local parts: { string } = { tostring(armedSlot) }
		for _, entry in entries do
			table.insert(parts, `{entry.slot}:{entry.itemId}:{entry.mutationId}`)
		end
		local now = table.concat(parts, "|")
		if now == signature then
			return
		end
		signature = now
		scroll.redraw("list", function()
			draw(entries)
		end)
	end

	local hudProxy =
		new("TextButton", { Name = "MyRelicsHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	local function open()
		armedSlot = nil
		signature = ""
		scroll.forget()
		dim.Visible = true
		render()
	end
	BaseUI.bindPanel("relics", dim, hudProxy, open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	hint.Visible = true

	task.spawn(function()
		while true do
			task.wait(0.5)
			if dim.Visible then
				if armedSlot ~= nil and os.clock() - armedAt > CONFIRM_SECONDS then
					armedSlot = nil
					signature = ""
				end
				render()
			end
		end
	end)
end

return MyRelicsUI
