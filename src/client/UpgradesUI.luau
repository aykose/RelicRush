--!strict

-- Page Améliorations (ménage du HUD, 2026-12-20) : un seul bouton dans la colonne du Gouffre ouvre cette fenêtre, qui regroupe
-- pioche, sac, tables et vitesse de l'Atelier, et mène à la Sécurité du musée. Affichage pur + intentions (PitBuy) : le serveur
-- décide des prix et refuse ce qui n'est pas payable (il répond par un message).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RestoreRules = require(ReplicatedStorage.Shared.RestoreRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local C = BaseUI.Colors
local new = BaseUI.new

local ROW_HEIGHT = 80
local BUTTON_WIDTH = 170

local UpgradesUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

type Row = { title: TextLabel, desc: TextLabel, button: TextButton, coin: ImageLabel, skin: string }

function UpgradesUI.start()
	if not Settings.Features.pit then
		return
	end
	local gui = new("ScreenGui", {
		Name = "UpgradesGui",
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
		width = 560,
		height = 500,
		title = text("upgrades.title"),
		icon = "pick",
		color = C.GOLD,
	})
	local list = new("ScrollingFrame", {
		Name = "List",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.BRASS,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 16),
		PaddingRight = UDim.new(0, 16),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, list)

	local function makeRow(order: number, icon: string): Row
		local row = new("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
			BackgroundColor3 = C.PARCH_LIGHT,
		}, list)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2 }, row)
		BaseUI.icon(row, icon, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Size = UDim2.fromOffset(48, 48),
		})
		local title = new("TextLabel", {
			Position = UDim2.fromOffset(70, 8),
			Size = UDim2.new(1, -(BUTTON_WIDTH + 94), 0, 26),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TEXT,
		}, row)
		new("UITextSizeConstraint", { MaxTextSize = 22 }, title)
		local desc = new("TextLabel", {
			Position = UDim2.fromOffset(70, 36),
			Size = UDim2.new(1, -(BUTTON_WIDTH + 94), 0, 38),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.INK_SOFT,
		}, row)
		new("UITextSizeConstraint", { MaxTextSize = 17 }, desc)
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, 48),
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = "",
		}, row)
		new("UITextSizeConstraint", { MaxTextSize = 20 }, button)
		BaseUI.skinButton(button, "vert")
		local coin = BaseUI.buttonIcon(button, "coin", 28, 18 - BUTTON_WIDTH / 2 + 4)
		return { title = title, desc = desc, button = button, coin = coin, skin = "vert" }
	end

	local function setSkin(row: Row, kind: string)
		if row.skin ~= kind then -- seulement au changement : skinButton recrée les couches du bouton
			row.skin = kind
			BaseUI.skinButton(row.button, kind)
		end
	end

	local rows = {
		pickaxe = makeRow(1, "pick"),
		backpack = makeRow(2, "bag"),
		table = makeRow(3, "brush"),
		speed = makeRow(4, "bolt"),
	}
	local security = makeRow(5, "bell")

	local buyRemote = Remotes.get(Remotes.Names.PitBuy)
	for kind, row in rows do
		row.button.Activated:Connect(function()
			if row.button.Active then
				BaseUI.playClick()
				buyRemote:FireServer(kind)
			end
		end)
	end
	security.button.Activated:Connect(function()
		BaseUI.playClick()
		dim.Visible = false
		BaseUI.openPanel("security")
	end)

	security.coin.Visible = false

	local mine: any = nil
	local siteId = "Classic"

	-- Une ligne d'achat : niveau, description, et le bouton « Acheter prix » (gris si les pièces manquent : le serveur tranche quand même).
	local function show(row: Row, titleKey: string, levelValue: number, desc: string, price: number?)
		row.title.Text = text(titleKey) .. "  ·  " .. text("upgrades.level", levelValue)
		row.desc.Text = desc
		local coins = player:GetAttribute("Coins")
		if price == nil then
			row.button.Text = text("pit.ui.max")
			row.coin.Visible = false
			row.button.Active = false
			setSkin(row, "bois")
		else
			row.button.Text = Format.number(price)
			row.coin.Visible = true
			row.button.Active = true
			setSkin(row, if type(coins) == "number" and coins < price then "bois" else "vert")
		end
	end

	local function refresh()
		rows.pickaxe.title.Text = text("upgrades.pickaxe")
		rows.backpack.title.Text = text("upgrades.backpack")
		rows.table.title.Text = text("upgrades.table")
		rows.speed.title.Text = text("upgrades.speed")
		security.title.Text = text("upgrades.security")
		security.desc.Text = text("upgrades.security.desc")
		security.button.Text = text("upgrades.security.open")
		-- Site du JOUEUR (envoyé avec ses données) : ses prix ; à défaut, celui du Gouffre.
		local mySiteId = if mine ~= nil and type(mine.site) == "string" then mine.site else siteId
		local currentSite = PitRules.getSite(mySiteId) or PitRules.getSite("Classic")
		if mine == nil or currentSite == nil then
			return
		end
		local rebirths = (player:GetAttribute("Rebirths") :: number?) or 0
		local pickaxe = ToolRules.pickaxe(mine.pickaxe)
		show(
			rows.pickaxe,
			"upgrades.pickaxe",
			mine.pickaxe,
			text("upgrades.pickaxe.desc", text(pickaxe.nameKey)),
			ToolRules.nextPickaxePrice(mine.pickaxe, currentSite, rebirths)
		)
		local backpack = ToolRules.backpack(mine.backpack)
		show(
			rows.backpack,
			"upgrades.backpack",
			mine.backpack,
			text(
				"upgrades.backpack.desc",
				text(backpack.nameKey),
				mine.capacity or ToolRules.capacity(mine.backpack, false)
			),
			ToolRules.nextBackpackPrice(mine.backpack, currentSite, rebirths)
		)
		show(
			rows.table,
			"upgrades.table",
			mine.tables,
			text("upgrades.table.desc", mine.tables),
			RestoreRules.nextTablePrice(mine.tables, currentSite.coinScale)
		)
		local factor = math.floor(RestoreRules.speed(mine.speed, false) * 100 + 0.5) / 100
		show(
			rows.speed,
			"upgrades.speed",
			mine.speed,
			text("upgrades.speed.desc", tostring(factor)),
			RestoreRules.nextSpeedPrice(mine.speed, currentSite.coinScale)
		)
	end

	Remotes.get(Remotes.Names.PitMine).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			mine = payload
			if dim.Visible then
				refresh()
			end
		end
	end)
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(state: any)
		if type(state) == "table" and type(state.site) == "string" then
			siteId = state.site
		end
	end)
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		if dim.Visible then
			refresh()
		end
	end)

	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local function open()
		dim.Visible = true
		refresh()
		-- L'état du joueur a pu arriver avant que cet écran écoute : on le redemande à chaque ouverture (le serveur répond par PitMine).
		Remotes.get(Remotes.Names.PitRequest):FireServer()
	end
	-- Ouverte par le bouton de la colonne du Gouffre (PitUI) via BaseUI.openPanel : un bouton FANTÔME suffit pour l'enregistrement.
	local proxy = new("TextButton", { Name = "UpgradesHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("upgrades", dim, proxy, open)
	refresh()
end

return UpgradesUI
