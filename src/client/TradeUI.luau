--!strict

-- Écran d'Échange (refonte 2026-12-19, section 9). N'affiche que l'état envoyé par le serveur (TradeState) et n'envoie que des intentions :
-- proposer, répondre, changer son offre, confirmer, annuler. Le serveur revalide tout au moment de l'échange.
-- Mobile d'abord : un bouton « Échanger », une liste de joueurs, deux colonnes (ton offre / la sienne), gros boutons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

local C = BaseUI.Colors
local new = BaseUI.new

local TradeUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 14) }, parent)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

local function button(parent: Instance, label: string, color: Color3, order: number?): TextButton
	local b = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = color,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.INK,
		TextScaled = true,
		Text = label,
		LayoutOrder = order or 0,
	}, parent)
	corner(b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, b)
	return b
end

local function relicName(entry: any): (string, Color3)
	local item = RelicInfo.getItem(entry.itemId)
	local rarity = RelicInfo.getItemRarity(entry.itemId)
	local name = if item ~= nil then text(item.nameKey) else "?"
	if type(entry.mutationId) == "string" then
		local mutation = RelicInfo.getMutation(entry.mutationId)
		if mutation ~= nil then
			name = text(mutation.nameKey) .. " " .. name
		end
	end
	return name, if rarity ~= nil then rarity.color else C.TEXT
end

function TradeUI.start()
	if not Settings.Features.trade then
		return
	end
	local gui = new("ScreenGui", {
		Name = "TradeGui",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local requestRemote = Remotes.get(Remotes.Names.TradeRequest)
	local respondRemote = Remotes.get(Remotes.Names.TradeRespond)
	local offerRemote = Remotes.get(Remotes.Names.TradeOffer)
	local confirmRemote = Remotes.get(Remotes.Names.TradeConfirm)
	local cancelRemote = Remotes.get(Remotes.Names.TradeCancel)

	-- Bouton d'ouverture (au-dessus du bouton « Inviter »).
	local open = new("TextButton", {
		Name = "Trade",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -206),
		Size = UDim2.fromOffset(170, 48),
		BackgroundColor3 = C.GOLD,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.INK,
		TextScaled = true,
		Text = text("trade.button"),
	}, gui)
	corner(open)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, open)

	-- Fenêtre centrale, réutilisée pour les trois vues (choix du joueur, invitation reçue, échange).
	local window = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.8),
		BackgroundColor3 = C.PARCH,
		Visible = false,
	}, gui)
	corner(window, 18)
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 520) }, window)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, window)

	local function clear()
		for _, child in window:GetChildren() do
			if
				not child:IsA("UICorner")
				and not child:IsA("UIStroke")
				and not child:IsA("UIPadding")
				and not child:IsA("UISizeConstraint")
			then
				child:Destroy()
			end
		end
	end

	local function title(label: string)
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextColor3 = C.GOLD_LIGHT,
			TextScaled = true,
			Text = label,
		}, window)
	end

	local function scroller(position: UDim2, size: UDim2): ScrollingFrame
		local list = new("ScrollingFrame", {
			Position = position,
			Size = size,
			BackgroundColor3 = C.PARCH_DARK,
			ScrollBarThickness = 8,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, window)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, list)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		new("UIPadding", {
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 14),
		}, list)
		return list
	end

	-- Vue 1 : choisir avec qui échanger.
	local function showPicker()
		clear()
		window.Visible = true
		title(text("trade.pick"))
		local list = scroller(UDim2.fromOffset(0, 48), UDim2.new(1, 0, 1, -112))
		for index, other in Players:GetPlayers() do
			if other ~= player then
				local b = button(list, other.DisplayName, C.LAPIS_LIGHT, index)
				b.TextColor3 = C.TEXT
				b.Activated:Connect(function()
					BaseUI.playClick()
					requestRemote:FireServer(other.UserId)
					window.Visible = false
				end)
			end
		end
		local close = button(window, text("trade.cancel"), C.BORDEAUX_LIGHT)
		close.AnchorPoint = Vector2.new(0, 1)
		close.Position = UDim2.fromScale(0, 1)
		close.Activated:Connect(function()
			BaseUI.playClick()
			window.Visible = false
		end)
	end

	open.Activated:Connect(function()
		BaseUI.playClick()
		if window.Visible then
			window.Visible = false
		else
			showPicker()
		end
	end)

	-- Vue 2 : une invitation reçue.
	Remotes.get(Remotes.Names.TradeIncoming).OnClientEvent:Connect(function(fromName: any)
		if type(fromName) ~= "string" then
			return
		end
		clear()
		window.Visible = true
		title(text("trade.incoming", fromName))
		local row = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundTransparency = 1,
		}, window)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
		}, row)
		local accept = button(row, text("trade.accept"), C.FOREST, 1)
		local decline = button(row, text("trade.decline"), C.BORDEAUX_LIGHT, 2)
		accept.Activated:Connect(function()
			BaseUI.playClick()
			respondRemote:FireServer(true)
			window.Visible = false
		end)
		decline.Activated:Connect(function()
			BaseUI.playClick()
			respondRemote:FireServer(false)
			window.Visible = false
		end)
	end)

	-- Vue 3 : l'échange en cours. Le choix local (reliques cochées, pièces) est renvoyé au serveur à chaque changement.
	local waitUntil = 0
	local confirmButton: TextButton? = nil
	local confirmed = false

	local function render(state: any)
		clear()
		window.Visible = true
		open.Visible = false
		waitUntil = os.clock() + (tonumber(state.waitSeconds) or 0)
		confirmed = state.confirmed ~= nil and state.confirmed.me == true

		local selected: { [string]: boolean } = {}
		for _, entry in state.mine.relics do
			selected[entry.id] = true
		end
		local coins = tonumber(state.mine.coins) or 0

		local function send()
			local ids = {}
			for id in selected do
				table.insert(ids, id)
			end
			offerRemote:FireServer(ids, coins)
		end

		-- Colonne gauche : mes reliques (toucher pour ajouter ou retirer) + pièces.
		local left = new("TextLabel", {
			Size = UDim2.new(0.5, -6, 0, 32),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = C.SEPIA,
			TextScaled = true,
			Text = text("trade.mine"),
		}, window)
		left.Name = "MineTitle"
		local mine = scroller(UDim2.fromOffset(0, 36), UDim2.new(0.5, -6, 1, -160))
		for index, entry in state.myRelics do
			local name, color = relicName(entry)
			local b = button(mine, name, if selected[entry.id] then color else C.LAPIS, index)
			b.TextColor3 = if selected[entry.id] then C.INK else C.TEXT
			b.Activated:Connect(function()
				BaseUI.playClick()
				local count = 0
				for _ in selected do
					count += 1
				end
				if selected[entry.id] then
					selected[entry.id] = nil
				elseif count < Social2.Trade.maxRelicsPerSide then
					selected[entry.id] = true
				end
				send()
			end)
		end
		local coinBox = new("TextBox", {
			Position = UDim2.new(0, 0, 1, -116),
			Size = UDim2.new(0.5, -6, 0, 48),
			BackgroundColor3 = C.PARCH_LIGHT,
			Font = Enum.Font.GothamBold,
			TextColor3 = C.GOLD_LIGHT,
			TextScaled = true,
			PlaceholderText = text("trade.coins"),
			Text = if coins > 0 then tostring(coins) else "",
			ClearTextOnFocus = false,
		}, window)
		corner(coinBox, 12)
		coinBox.FocusLost:Connect(function()
			local value = tonumber((string.gsub(coinBox.Text, "%D", ""))) or 0
			coins = math.max(0, math.floor(value))
			send()
		end)

		-- Colonne droite : ce que l'autre propose.
		new("TextLabel", {
			Position = UDim2.new(0.5, 6, 0, 0),
			Size = UDim2.new(0.5, -6, 0, 32),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = C.SEPIA,
			TextScaled = true,
			Text = text("trade.theirs", tostring(state.partner)),
		}, window)
		local theirs = scroller(UDim2.new(0.5, 6, 0, 36), UDim2.new(0.5, -6, 1, -160))
		if #state.theirs.relics == 0 and (tonumber(state.theirs.coins) or 0) <= 0 then
			local empty = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 40),
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				TextColor3 = C.INK_SOFT,
				TextScaled = true,
				Text = text("trade.empty"),
			}, theirs)
			empty.Name = "Empty"
		end
		for index, entry in state.theirs.relics do
			local name, color = relicName(entry)
			local label = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundColor3 = color,
				Font = Enum.Font.GothamBlack,
				TextColor3 = C.INK,
				TextScaled = true,
				Text = name,
				LayoutOrder = index,
			}, theirs)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, label)
		end
		if (tonumber(state.theirs.coins) or 0) > 0 then
			local label = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundColor3 = C.GOLD,
				Font = Enum.Font.GothamBlack,
				TextColor3 = C.INK,
				TextScaled = true,
				Text = Format.number(state.theirs.coins) .. " " .. text("trade.coins"),
				LayoutOrder = 99,
			}, theirs)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, label)
		end
		local themConfirmed = state.confirmed ~= nil and state.confirmed.them == true
		if themConfirmed then
			local tag = new("TextLabel", {
				Position = UDim2.new(0.5, 6, 1, -116),
				Size = UDim2.new(0.5, -6, 0, 48),
				BackgroundColor3 = C.FOREST,
				Font = Enum.Font.GothamBlack,
				TextColor3 = C.INK,
				TextScaled = true,
				Text = text("trade.confirmed"),
			}, window)
			new("UICorner", { CornerRadius = UDim.new(0, 12) }, tag)
		end

		-- Bas : Annuler / Confirmer (grisé pendant le délai de 5 s).
		local row = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundTransparency = 1,
		}, window)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
		}, row)
		local cancel = button(row, text("trade.cancel"), C.BORDEAUX_LIGHT, 1)
		cancel.Activated:Connect(function()
			BaseUI.playClick()
			cancelRemote:FireServer()
		end)
		local confirm = button(row, text("trade.confirm"), C.FOREST, 2)
		confirm.Activated:Connect(function()
			if os.clock() < waitUntil or confirmed then
				return
			end
			BaseUI.playClick()
			confirmRemote:FireServer()
		end)
		confirmButton = confirm
	end

	-- Compte à rebours du bouton Confirmer.
	RunService.Heartbeat:Connect(function()
		local b = confirmButton
		if b == nil or b.Parent == nil then
			return
		end
		local left = waitUntil - os.clock()
		if confirmed then
			b.Text = text("trade.confirmed")
			b.BackgroundColor3 = C.DISABLED
		elseif left > 0 then
			b.Text = text("trade.wait", tostring(math.ceil(left)))
			b.BackgroundColor3 = C.DISABLED
		else
			b.Text = text("trade.confirm")
			b.BackgroundColor3 = C.FOREST
		end
	end)

	Remotes.get(Remotes.Names.TradeState).OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" then
			-- Échange fermé (fait, refusé ou annulé : le message vient par Notify).
			confirmButton = nil
			clear()
			window.Visible = false
			open.Visible = true
			return
		end
		render(state)
	end)
end

return TradeUI
