--!strict

-- Interface des caisses, mobile d'abord : stock, Fragments, TOUTES les chances de la caisse (somme 100 %) affichées avant l'ouverture, compteur de pitié,
-- boutons d'achat (en Fragments) et d'ouverture, écran de résultat, et bandeau de récompense en fin d'expédition. Les chiffres viennent d'attributs écrits
-- par le serveur (Fragments, Crate_<id>, Pity_<id>, ReserveCount) et de la config partagée (chances, prix). Le client n'envoie que CrateBuy / CrateOpen
-- (identifiant de caisse + nombre) ; le serveur contrôle le prix, le stock, le tirage et la pose des reliques.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConveyorView = require(script.Parent.ConveyorView)
local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(24, 26, 34)
local COLOR_TEXT = Color3.fromRGB(245, 245, 250)
local COLOR_MUTED = Color3.fromRGB(170, 174, 190)
local COLOR_GOLD = Color3.fromRGB(255, 215, 90)
local COLOR_BUY = Color3.fromRGB(46, 160, 87)
local COLOR_OPEN = Color3.fromRGB(90, 140, 220)
local COLOR_LOCKED = Color3.fromRGB(80, 84, 100)
local BANNER_SECONDS = 7

local CrateUI = {}

local player = Players.LocalPlayer
local open: () -> () = function() end -- remplacé par start()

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

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function rarityByOrder(order: number): Relics.Rarity?
	for _, rarity in Relics.Rarities do
		if rarity.order == order then
			return rarity
		end
	end
	return nil
end

-- Ouvre le panneau (appelé par le portail).
function CrateUI.open()
	open()
end

function CrateUI.start()
	local crate = Crates.List[1] -- une seule caisse pour l'instant (Égypte) ; la boutique en listera plusieurs avec les Ailes
	local gui = new("ScreenGui", {
		Name = "CrateGui",
		ResetOnSpawn = false,
		DisplayOrder = 10,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Bouton discret quand il y a des caisses ou des reliques en attente, pour ne jamais les rater.
	local badge = new("TextButton", {
		Position = UDim2.fromOffset(16, 160),
		Size = UDim2.fromOffset(150, 44),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = COLOR_GOLD,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, badge)

	-- Panneau principal.
	local dim = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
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
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	new("UIStroke", { Color = COLOR_GOLD, Thickness = 3 }, panel)
	new("UISizeConstraint", { MaxSize = Vector2.new(440, 620) }, panel)
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, panel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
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
	local titleLabel = line(26, Enum.Font.GothamBlack, COLOR_GOLD, 34)
	local fragmentsLabel = line(20, Enum.Font.GothamBold, COLOR_TEXT, 26)
	local stockLabel = line(20, Enum.Font.GothamBold, COLOR_TEXT, 26)
	local waitingLabel = line(17, Enum.Font.GothamMedium, Color3.fromRGB(235, 160, 90), 24)
	local oddsTitle = line(18, Enum.Font.GothamBold, COLOR_MUTED, 24)

	-- Une ligne par rareté de la caisse, dans l'ordre de la config, avec sa couleur : TOUTES les issues et leur chance réelle.
	for _, rarity in Relics.Rarities do
		local weight = crate.weights[rarity.id]
		if weight ~= nil and weight > 0 then
			local row = line(18, Enum.Font.GothamMedium, rarity.color, 22)
			row.Text = `{text(rarity.nameKey)}   {string.format("%g", weight)} %`
		end
	end
	local pityLabel = line(17, Enum.Font.GothamMedium, COLOR_MUTED, 48)
	pityLabel.TextYAlignment = Enum.TextYAlignment.Top

	local function button(color: Color3, height: number): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBlack,
			TextSize = 20,
			TextColor3 = COLOR_TEXT,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
		return b
	end
	local buyOne = button(COLOR_BUY, 50)
	local buyTen = button(COLOR_BUY, 50)
	local openOne = button(COLOR_OPEN, 50)
	local openTen = button(COLOR_OPEN, 50)
	local closeButton = button(COLOR_LOCKED, 44)
	closeButton.Text = text("ui.close")

	local function refresh()
		titleLabel.Text = text(crate.nameKey)
		local fragments, stock = number("Fragments"), number("Crate_" .. crate.id)
		fragmentsLabel.Text = text("ui.crates.fragments", fragments)
		stockLabel.Text = text("ui.crates.stock", stock)
		local waiting = number("ReserveCount")
		waitingLabel.Text = if waiting > 0 then text("ui.crates.waiting", waiting) else ""
		waitingLabel.Visible = waiting > 0
		oddsTitle.Text = text("ui.crates.odds")

		-- Pitié : « Rare ou mieux garantie dans N caisse(s) », calculé depuis les compteurs publiés par le serveur.
		local counters = {}
		local raw = player:GetAttribute("Pity_" .. crate.id)
		if type(raw) == "string" then
			for value in string.gmatch(raw, "[^,]+") do
				table.insert(counters, tonumber(value) or 0)
			end
		end
		local parts = {}
		for index, rule in crate.pity do
			local rarity = rarityByOrder(rule.minRarityOrder)
			if rarity ~= nil then
				local left = math.max(1, rule.everyN - (counters[index] or 0))
				table.insert(parts, text("ui.crates.pity", text(rarity.nameKey), left))
			end
		end
		pityLabel.Text = table.concat(parts, "\n")

		buyOne.Text = text("ui.crates.buy", 1, crate.priceFragments)
		buyTen.Text =
			text("ui.crates.buy", Crates.Rewards.maxBatchOpen, crate.priceFragments * Crates.Rewards.maxBatchOpen)
		openOne.Text = text("ui.crates.open", 1)
		local tenCount = math.min(Crates.Rewards.maxBatchOpen, stock)
		openTen.Text = text("ui.crates.open", math.max(2, tenCount))
		buyOne.BackgroundColor3 = if fragments >= crate.priceFragments then COLOR_BUY else COLOR_LOCKED
		buyTen.BackgroundColor3 = if fragments >= crate.priceFragments * Crates.Rewards.maxBatchOpen
			then COLOR_BUY
			else COLOR_LOCKED
		openOne.BackgroundColor3 = if stock >= 1 then COLOR_OPEN else COLOR_LOCKED
		openTen.BackgroundColor3 = if stock >= 2 then COLOR_OPEN else COLOR_LOCKED
		openTen.Visible = stock >= 2

		-- Bouton du HUD : visible seulement s'il y a quelque chose à ouvrir ou à signaler.
		badge.Visible = (stock > 0 or waiting > 0) and not dim.Visible
		badge.Text = text("ui.crates.badge", stock)
	end

	local function send(remoteName: string, count: number)
		Remotes.get(remoteName):FireServer(crate.id, count)
	end
	buyOne.Activated:Connect(function()
		send(Remotes.Names.CrateBuy, 1)
	end)
	buyTen.Activated:Connect(function()
		send(Remotes.Names.CrateBuy, Crates.Rewards.maxBatchOpen)
	end)
	openOne.Activated:Connect(function()
		send(Remotes.Names.CrateOpen, 1)
	end)
	openTen.Activated:Connect(function()
		send(Remotes.Names.CrateOpen, math.min(Crates.Rewards.maxBatchOpen, math.max(2, number("Crate_" .. crate.id))))
	end)

	open = function()
		refresh()
		dim.Visible = true
		badge.Visible = false
	end
	closeButton.Activated:Connect(function()
		dim.Visible = false
		refresh()
	end)
	badge.Activated:Connect(open)

	for _, name in { "Fragments", "Crate_" .. crate.id, "Pity_" .. crate.id, "ReserveCount" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- Résultat d'une ouverture : ce qu'on a gagné, avec la rareté en couleur et la mention « en attente d'une vitrine » le cas échéant.
	local resultDim = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 5,
	}, gui)
	local resultPanel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		ZIndex = 6,
	}, resultDim)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, resultPanel)
	new("UIStroke", { Color = COLOR_GOLD, Thickness = 3 }, resultPanel)
	new("UISizeConstraint", { MaxSize = Vector2.new(380, 600) }, resultPanel)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, resultPanel)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, resultPanel)
	local resultTitle = new("TextLabel", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		TextColor3 = COLOR_GOLD,
		ZIndex = 7,
	}, resultPanel)
	local resultRows = new("Frame", {
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 7,
	}, resultPanel)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, resultRows)
	local resultOk = new("TextButton", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = COLOR_OPEN,
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		TextColor3 = COLOR_TEXT,
		Text = text("ui.ok"),
		ZIndex = 7,
	}, resultPanel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, resultOk)
	resultOk.Activated:Connect(function()
		resultDim.Visible = false
	end)

	Remotes.get(Remotes.Names.CrateResult).OnClientEvent:Connect(function(_crateId: any, list: any)
		if type(list) ~= "table" then
			return
		end
		for _, child in resultRows:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		resultTitle.Text = text("ui.crates.result")
		for index, entry in list do
			if type(entry) == "table" and type(entry.itemId) == "string" then
				local description = ConveyorView.describe({
					itemId = entry.itemId,
					mutationId = if type(entry.mutationId) == "string" then entry.mutationId else nil,
				})
				if description ~= nil then
					new("TextLabel", {
						LayoutOrder = index,
						Size = UDim2.new(1, 0, 0, 22),
						BackgroundTransparency = 1,
						Font = Enum.Font.GothamBold,
						TextSize = 18,
						TextColor3 = description.color,
						TextXAlignment = Enum.TextXAlignment.Left,
						Text = description.name
							.. (if entry.placed == true then "" else "  " .. text("ui.crates.placedWait")),
						ZIndex = 7,
					}, resultRows)
				end
			end
		end
		resultDim.Visible = true
	end)

	-- Bandeau de récompense à la fin d'une expédition.
	local banner = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.fromOffset(380, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBold,
		TextSize = 22,
		TextColor3 = COLOR_GOLD,
		TextWrapped = true,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, banner)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, banner)
	local bannerToken = 0
	Remotes.get(Remotes.Names.RewardSummary).OnClientEvent
		:Connect(function(outcome: any, fragments: any, gotCrate: any, converted: any)
			local message = if outcome == "victory"
				then text("ui.reward.victory", fragments)
				else text("ui.reward.defeat", fragments)
			if gotCrate == true then
				message ..= "\n" .. text("ui.reward.crate")
			elseif converted == true then
				message ..= "\n" .. text("ui.reward.converted")
			end
			banner.Text = message
			banner.Visible = true
			bannerToken += 1
			local token = bannerToken
			task.delay(BANNER_SECONDS, function()
				if token == bannerToken then
					banner.Visible = false
				end
			end)
		end)

	-- Garde-fou de configuration : les chances affichées doivent faire 100 % (sinon on n'affiche rien de faux en silence).
	if not CrateRules.weightsValid(crate) then
		warn("[CrateUI] les chances de la caisse ne font pas 100 %")
	end
end

return CrateUI
