--!strict
-- ATELIER (2026-12-27, choix du propriétaire) : un seul bouton rond remplace « Tout raffiner » et l'étiquette de l'Atelier. Le toucher vide le
-- sac sur les tables (si le joueur est dans son musée) et ouvre cette fenêtre : quatre tables rondes avec le temps restant, et l'achat de la
-- table suivante. Hors du musée, un bouton ramène au musée (y entrer vide le sac). Affichage et intentions seulement : le serveur décide.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Restore = require(ReplicatedStorage.Shared.Config.Restore)
local RestoreRules = require(ReplicatedStorage.Shared.RestoreRules)

local C = BaseUI.Colors
local new = BaseUI.new
local player = Players.LocalPlayer

local WorkshopUI = {}

local WIDTH, HEIGHT = 600, 304
local SHORT = 236 -- hauteur quand il n'y a rien à dire sous les tables
local DISC = 104
local COUNT = Restore.Tables.maxCount
-- Taille de la Gangue sur la table, de la petite à l'énorme.
local STONE = { small = 0.5, medium = 0.62, large = 0.74, huge = 0.86 }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

type Slot = {
	ring: UIGradient,
	ringFrame: Frame,
	stone: ImageLabel,
	lock: ImageLabel,
	label: TextLabel,
	price: TextButton,
}
local slots: { Slot } = {}
local mine: any = nil
local siteId = "Classic"
local dim: TextButton? = nil
local panel: Frame? = nil
local goHome: TextButton? = nil
local waiting: TextLabel? = nil

local function count(state: string): number
	local total = 0
	for _, gangue in if mine ~= nil then mine.gangues or {} else {} do
		if gangue.state == state then
			total += 1
		end
	end
	return total
end

-- Le joueur est-il dans son musée ? Seulement pour choisir quoi afficher : le serveur refait le test.
local function insideMuseum(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local museums = Workspace:FindFirstChild("Museums")
	if museums == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	for _, museum in museums:GetChildren() do
		local floor = museum:FindFirstChild("Floor")
		if museum:GetAttribute("OwnerUserId") == player.UserId and floor ~= nil and floor:IsA("BasePart") then
			local offset = floor.CFrame:PointToObjectSpace(root.Position)
			return math.abs(offset.X) <= floor.Size.X / 2 and math.abs(offset.Z) <= floor.Size.Z / 2 and offset.Y >= -14
		end
	end
	return false
end

local function tablePrice(): number?
	if mine == nil then
		return nil
	end
	local site = PitRules.getSite(if type(mine.site) == "string" then mine.site else siteId)
		or PitRules.getSite("Classic")
	return if site ~= nil then RestoreRules.nextTablePrice(mine.tables, site.coinScale) else nil
end

local function render()
	if mine == nil or dim == nil or not dim.Visible then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local working = {}
	for _, gangue in mine.gangues or {} do
		if gangue.state == "restoring" or gangue.state == "ready" then
			table.insert(working, gangue)
		end
	end
	local coins = player:GetAttribute("Coins")
	for index, slot in slots do
		local owned = index <= mine.tables
		local gangue = if owned then working[index] else nil
		slot.lock.Visible = not owned
		slot.stone.Visible = gangue ~= nil
		slot.ringFrame.BackgroundTransparency = if gangue ~= nil then 0 else 0.75
		slot.price.Visible = index == mine.tables + 1
		slot.label.Visible = owned
		if gangue ~= nil then
			local scale = STONE[gangue.size] or 0.6
			slot.stone.Size = UDim2.fromScale(scale, scale)
			if gangue.state == "ready" or type(gangue.startedAt) ~= "number" or type(gangue.duration) ~= "number" then
				slot.label.Text = text("workshop.ready") -- attend une vitrine libre
				slot.ring.Transparency = NumberSequence.new(0)
			else
				local done = math.clamp((now - gangue.startedAt) / math.max(gangue.duration, 0.1), 0, 1)
				slot.label.Text = clock(gangue.startedAt + gangue.duration - now)
				-- La couleur monte du bas vers le haut du cercle.
				local edge = math.clamp(1 - done, 0.002, 0.996)
				slot.ring.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.8),
					NumberSequenceKeypoint.new(edge, 0.8),
					NumberSequenceKeypoint.new(edge + 0.002, 0),
					NumberSequenceKeypoint.new(1, 0),
				})
			end
		else
			slot.label.Text = text("workshop.free")
			slot.ring.Transparency = NumberSequence.new(0)
		end
		if slot.price.Visible then
			local price = tablePrice()
			slot.price.Text = if price ~= nil then Format.number(price) else ""
			local kind = if price ~= nil and type(coins) == "number" and coins >= price then "vert" else "bois"
			if slot.price:GetAttribute("Kind") ~= kind then
				slot.price:SetAttribute("Kind", kind)
				BaseUI.skinButton(slot.price, kind)
				BaseUI.insetText(slot.price, 26)
			end
		end
	end
	local bag, queued = count("bag"), count("queued")
	if goHome ~= nil then
		goHome.Visible = bag > 0 and not insideMuseum()
		if waiting ~= nil then
			waiting.Visible = queued > 0 and not goHome.Visible
			waiting.Text = text("pit.ui.queue", queued)
		end
		if panel ~= nil then
			panel.Size = UDim2.fromOffset(WIDTH, if goHome.Visible or queued > 0 then HEIGHT else SHORT)
		end
	end
end

function WorkshopUI.update(payload: any, site: string)
	mine = payload
	siteId = site
	render()
end

-- Appelé par le bouton rond (et la manette) : vide le sac, puis montre les tables.
function WorkshopUI.use()
	if count("bag") > 0 and insideMuseum() then
		Remotes.get(Remotes.Names.PitDeposit):FireServer()
	end
	BaseUI.openPanel("workshop")
end

function WorkshopUI.start()
	local gui = new("ScreenGui", {
		Name = "WorkshopGui",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 16,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local backdrop = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	dim = backdrop
	local window, content, closeButton = ClassicUI.window(backdrop, {
		width = WIDTH,
		height = HEIGHT,
		title = text("hud.workshop"),
		icon = "brush",
	})
	panel = window
	local buyRemote = Remotes.get(Remotes.Names.PitBuy)
	local step = (WIDTH - 40) / COUNT
	for index = 1, COUNT do
		local center = 20 + step * (index - 0.5)
		local ringFrame = new("Frame", {
			Name = "Table" .. index,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(center, 14),
			Size = UDim2.fromOffset(DISC, DISC),
			BackgroundColor3 = C.WHITE,
		}, content)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ringFrame)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ringFrame)
		local ring = new("UIGradient", { Color = ColorSequence.new(C.BRASS_LIGHT, C.BRASS), Rotation = 90 }, ringFrame)
		local plate = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -18, 1, -18),
			BackgroundColor3 = C.PARCH_DARK,
		}, ringFrame)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, plate)
		new("UIStroke", { Color = C.OUTLINE, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plate)
		local function picture(icon: string, scale: number): ImageLabel
			return BaseUI.icon(plate, icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(scale, scale),
				Visible = false,
			})
		end
		local label = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(center, 14 + DISC + 10),
			Size = UDim2.fromOffset(step - 8, 32),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 24,
			TextColor3 = C.TEXT,
		}, content)
		BaseUI.fit(label, 12)
		local price = new("TextButton", {
			Name = "BuyTable",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = label.Position,
			Size = UDim2.fromOffset(116, 44),
			TextSize = 22,
			Text = "",
			Visible = false,
		}, content)
		BaseUI.skinButton(price, "bois")
		BaseUI.buttonIcon(price, "coin", 28, -36)
		BaseUI.insetText(price, 26)
		price.Activated:Connect(function()
			buyRemote:FireServer("table")
		end)
		slots[index] = {
			ring = ring,
			ringFrame = ringFrame,
			stone = picture("gangue", 0.6),
			lock = picture("lock", 0.55),
			label = label,
			price = price,
		}
	end
	local home = new("TextButton", {
		Name = "GoHome",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -22),
		Size = UDim2.fromOffset(270, 50),
		TextSize = 22,
		Text = text("workshop.goHome"),
		Visible = false,
	}, content)
	BaseUI.skinButton(home, "laiton")
	BaseUI.buttonIcon(home, "museum", 38, -108)
	BaseUI.insetText(home, 40)
	BaseUI.aura(home, true)
	home.Activated:Connect(function()
		backdrop.Visible = false
		Remotes.get(Remotes.Names.GoHome):FireServer()
	end)
	goHome = home
	waiting = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.fromOffset(300, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		TextColor3 = C.SEPIA,
		Visible = false,
	}, content)

	closeButton.Activated:Connect(function()
		backdrop.Visible = false
	end)
	-- Bouton FANTÔME pour BaseUI (comme BagUI) : une seule fenêtre ouverte à la fois.
	local proxy = new("TextButton", { Name = "WorkshopHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("workshop", backdrop, proxy, function()
		backdrop.Visible = true
		render()
	end)
	player:GetAttributeChangedSignal("Coins"):Connect(render)
	task.spawn(function()
		while gui.Parent ~= nil do
			task.wait(0.5)
			render() -- ne fait rien fenêtre fermée
		end
	end)
end

return WorkshopUI
