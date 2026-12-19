--!strict

-- Interface du Gouffre (refonte 2026-12-19, sections 5 et 12) : sac, pioche, Atelier de restauration, butin et révélation.
-- Affichage pur + intentions (PitBuy, PitDeposit) : le serveur décide des prix et de tout le reste. Mobile d'abord : gros boutons à droite,
-- un seul geste par action. ÉCRIT SANS STUDIO (2026-12-19) : à tester en Play, interrupteur Settings.Features.pit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local RestoreRules = require(ReplicatedStorage.Shared.RestoreRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local C = BaseUI.Colors
local new = BaseUI.new

local PitUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

local function chunkyButton(parent: Instance, name: string, order: number, color: Color3): TextButton
	local button = new("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = color,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.INK,
		TextScaled = true,
		AutoButtonColor = true,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, button)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, button)
	return button
end

function PitUI.start()
	if not Settings.Features.pit then
		return
	end
	local gui = new("ScreenGui", {
		Name = "PitGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Colonne de droite : sac, pioche, sac à dos, dépôt, Atelier.
	local column = new("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.55, 0),
		Size = UDim2.fromOffset(210, 360),
		BackgroundTransparency = 1,
	}, gui)
	new("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, column)

	local bagLabel = new("TextLabel", {
		Name = "Bag",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = C.PARCH,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.TEXT,
		TextScaled = true,
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, bagLabel)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3 }, bagLabel)

	-- Pastille « ami à côté » : le serveur pose l'attribut PitFriendBonus (un ami Roblox creuse à moins de 30 studs : +10 % de chance de Gangue).
	local friendChip = new("TextLabel", {
		Name = "FriendBonus",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = C.FOREST,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.INK,
		TextScaled = true,
		Text = text("pit.ui.friend"),
		Visible = false,
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, friendChip)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3 }, friendChip)
	local function updateFriendChip()
		friendChip.Visible = player:GetAttribute("PitFriendBonus") == true
	end
	player:GetAttributeChangedSignal("PitFriendBonus"):Connect(updateFriendChip)
	updateFriendChip()

	local pickaxeButton = chunkyButton(column, "Pickaxe", 2, C.GOLD)
	local backpackButton = chunkyButton(column, "Backpack", 3, C.GOLD_LIGHT)
	local depositButton = chunkyButton(column, "Deposit", 4, C.FOREST)
	local tableButton = chunkyButton(column, "Table", 5, C.SILVER)
	local speedButton = chunkyButton(column, "Speed", 6, C.SILVER)

	local workshopLabel = new("TextLabel", {
		Name = "Workshop",
		LayoutOrder = 7,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = C.PARCH_LIGHT,
		Font = Enum.Font.GothamBold,
		TextColor3 = C.TEXT,
		TextScaled = true,
		TextWrapped = true,
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, workshopLabel)

	local buyRemote = Remotes.get(Remotes.Names.PitBuy)
	local depositRemote = Remotes.get(Remotes.Names.PitDeposit)
	pickaxeButton.Activated:Connect(function()
		BaseUI.playClick()
		buyRemote:FireServer("pickaxe")
	end)
	backpackButton.Activated:Connect(function()
		BaseUI.playClick()
		buyRemote:FireServer("backpack")
	end)
	tableButton.Activated:Connect(function()
		BaseUI.playClick()
		buyRemote:FireServer("table")
	end)
	speedButton.Activated:Connect(function()
		BaseUI.playClick()
		buyRemote:FireServer("speed")
	end)
	depositButton.Activated:Connect(function()
		BaseUI.playClick()
		depositRemote:FireServer()
	end)

	-- Les prix affichés sont calculés avec les mêmes règles que le serveur (Site Classique par défaut : simple indication, le serveur tranche).
	local mine: any = nil
	local siteId = "Classic"
	local function priceText(price: number?): string
		return if price == nil then text("pit.ui.max") else Format.number(price)
	end
	local function refresh()
		if mine == nil then
			return
		end
		local currentSite = PitRules.getSite(siteId) or PitRules.getSite("Classic")
		if currentSite == nil then
			return
		end
		local bag, queued, restoring, ready = 0, 0, 0, 0
		local soonest = math.huge
		local now = Workspace:GetServerTimeNow()
		for _, g in mine.gangues or {} do
			if g.state == "bag" then
				bag += 1
			elseif g.state == "queued" then
				queued += 1
			elseif g.state == "restoring" then
				restoring += 1
				if type(g.startedAt) == "number" and type(g.duration) == "number" then
					soonest = math.min(soonest, g.startedAt + g.duration - now)
				end
			elseif g.state == "ready" then
				ready += 1
			end
		end
		bagLabel.Text = text("pit.ui.bag", bag, mine.capacity or ToolRules.capacity(mine.backpack, false))
		bagLabel.BackgroundColor3 = if bag >= (mine.capacity or 5) then C.BORDEAUX else C.PARCH
		pickaxeButton.Text = text("pit.ui.pickaxe", mine.pickaxe)
			.. "  "
			.. priceText(ToolRules.nextPickaxePrice(mine.pickaxe, currentSite))
		backpackButton.Text = text("pit.ui.backpack", mine.backpack)
			.. "  "
			.. priceText(ToolRules.nextBackpackPrice(mine.backpack, currentSite))
		depositButton.Text = text("pit.ui.deposit")
		depositButton.Visible = bag > 0
		tableButton.Text =
			text("pit.ui.table", priceText(RestoreRules.nextTablePrice(mine.tables, currentSite.coinScale)))
		speedButton.Text =
			text("pit.ui.speed", priceText(RestoreRules.nextSpeedPrice(mine.speed, currentSite.coinScale)))
		local line = text("pit.ui.workshop", restoring, mine.tables)
		if restoring > 0 and soonest < math.huge then
			line ..= "  " .. text("pit.ui.restoring", clock(soonest))
		end
		if queued > 0 then
			line ..= "  " .. text("pit.ui.queue", queued)
		end
		if ready > 0 then
			line ..= "  " .. text("pit.ui.ready")
		end
		workshopLabel.Text = line
	end

	Remotes.get(Remotes.Names.PitMine).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			mine = payload
			refresh()
		end
	end)
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(state: any)
		if type(state) == "table" and type(state.site) == "string" then
			siteId = state.site
			refresh()
		end
	end)
	-- La première demande (PitView) part souvent AVANT le chargement de la sauvegarde : le serveur n'a alors rien à envoyer.
	-- On redemande tant que l'état du joueur n'est pas arrivé (vu en Play le 2026-12-19 : colonne restée « Label / Button »).
	task.spawn(function()
		local request = Remotes.get(Remotes.Names.PitRequest)
		while mine == nil and gui.Parent ~= nil do
			request:FireServer()
			task.wait(2)
		end
	end)
	task.spawn(function()
		while gui.Parent ~= nil do
			refresh() -- le compte à rebours de l'Atelier avance sans message du serveur
			task.wait(1)
		end
	end)

	-- Butin : un chiffre qui saute au-dessus de la colonne, et une annonce quand une Gangue tombe dans le sac.
	local function popup(message: string, color: Color3, big: boolean)
		local label = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.32),
			Size = UDim2.fromOffset(if big then 420 else 220, if big then 56 else 36),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextColor3 = color,
			TextStrokeTransparency = 0,
			TextStrokeColor3 = C.OUTLINE,
			TextScaled = true,
			Text = message,
		}, gui)
		local tween = TweenService:Create(
			label,
			TweenInfo.new(if big then 1.6 else 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(0.5, 0.24), TextTransparency = 1, TextStrokeTransparency = 1 }
		)
		tween.Completed:Once(function()
			label:Destroy()
		end)
		tween:Play()
	end
	Remotes.get(Remotes.Names.PitLoot).OnClientEvent:Connect(function(loot: any)
		if type(loot) ~= "table" then
			return
		end
		if type(loot.coins) == "number" and loot.coins > 0 then
			popup("+" .. Format.number(loot.coins), C.GOLD_LIGHT, false)
		end
		if type(loot.size) == "string" then
			BaseUI.play("reward")
			popup(text("pit.ui.gangueSize." .. loot.size), C.SILVER_LIGHT, true)
		elseif loot.bagFull == true then
			popup(text("pit.bagFull"), C.BORDEAUX_LIGHT, true)
		end
	end)

	-- Révélation : la carte de la relique, à la couleur de sa rareté.
	Remotes.get(Remotes.Names.RestoreReveal).OnClientEvent:Connect(function(reveal: any)
		if type(reveal) ~= "table" or type(reveal.itemId) ~= "string" then
			return
		end
		local item = RelicInfo.getItem(reveal.itemId)
		local rarity = if type(reveal.rarityId) == "string" then RelicInfo.getRarity(reveal.rarityId) else nil
		local mutation = if type(reveal.mutationId) == "string" then RelicInfo.getMutation(reveal.mutationId) else nil
		if item == nil or rarity == nil then
			return
		end
		local card = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(0, 0),
			BackgroundColor3 = C.PARCH,
		}, gui)
		new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
		new("UIStroke", { Color = rarity.color, Thickness = 6 }, card)
		new("UIListLayout", {
			Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, card)
		local function line(order: number, value: string, color: Color3, height: number)
			new("TextLabel", {
				LayoutOrder = order,
				Size = UDim2.new(0.9, 0, 0, height),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBlack,
				TextColor3 = color,
				TextScaled = true,
				Text = value,
			}, card)
		end
		line(1, text("restore.reveal"), C.TEXT, 30)
		line(2, text(item.nameKey), C.SAND_LIGHT, 44)
		line(3, text(rarity.nameKey), rarity.color, 34)
		if mutation ~= nil then
			line(4, text(mutation.nameKey), mutation.color, 30)
		end
		BaseUI.play(if rarity.order >= 5 then "epic" elseif rarity.order >= 3 then "rare" else "reward")
		TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(380, 220) })
			:Play()
		task.delay(2.6, function()
			local out = TweenService:Create(card, TweenInfo.new(0.25), { Size = UDim2.fromOffset(0, 0) })
			out.Completed:Once(function()
				card:Destroy()
			end)
			out:Play()
		end)
	end)
end

return PitUI
