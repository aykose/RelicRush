--!strict

-- Interface du Gouffre (refonte 2026-12-19, sections 5 et 12) : sac, pioche, Atelier de restauration, butin et révélation.
-- Affichage pur + intentions (PitBuy, PitDeposit) : le serveur décide des prix et de tout le reste. Mobile d'abord : gros boutons à droite,
-- un seul geste par action. ÉCRIT SANS STUDIO (2026-12-19) : à tester en Play, interrupteur Settings.Features.pit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ModelView = require(script.Parent.ModelView)
local WorkshopView = require(script.Parent.WorkshopView)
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
	-- Petit écran (vu au simulateur iPhone le 2026-12-19 : 750 x 381, la colonne de 360 px débordait en haut et couvrait les pièces) :
	-- la colonne se réduit pour tenir entre le panneau des pièces (en haut) et le bas de l'écran.
	-- Sur tactile, la colonne se place à GAUCHE du bouton de saut (il était dessous : sauter sert à sortir d'un trou du Gouffre).
	local columnScale = new("UIScale", {}, column)
	local TOP = 64 -- sous le panneau des pièces
	local function fitColumn()
		local size = gui.AbsoluteSize
		local right = 12
		local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
		if touchGui ~= nil and touchGui:IsA("ScreenGui") and touchGui.Enabled then
			local jump = touchGui:FindFirstChild("JumpButton", true)
			if jump ~= nil and jump:IsA("GuiObject") and jump.Visible then
				right = math.max(12, size.X - jump.AbsolutePosition.X + 8)
			end
		end
		local bottom = size.Y - 12
		columnScale.Scale = math.clamp((bottom - TOP) / 360, 0.55, 1)
		column.Position = UDim2.new(1, -right, 0, (TOP + bottom) / 2)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitColumn)
	-- Le bouton de saut apparaît (ou disparaît) quand l'appareil change de mode d'entrée : on revérifie chaque seconde, c'est un calcul minuscule.
	task.spawn(function()
		while gui.Parent ~= nil do
			fitColumn()
			task.wait(1)
		end
	end)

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
		-- Le bouton montre ce qu'on ACHÈTE (le niveau suivant et son prix) : « Pioche niv. 1  250 » laissait croire que 250 était le prix du niveau 1.
		local function upgradeText(key: string, level: number, price: number?): string
			if price == nil then
				return text(key, level) .. "  " .. text("pit.ui.max")
			end
			return text(key, level + 1) .. " : " .. priceText(price)
		end
		pickaxeButton.Text =
			upgradeText("pit.ui.pickaxe", mine.pickaxe, ToolRules.nextPickaxePrice(mine.pickaxe, currentSite))
		backpackButton.Text =
			upgradeText("pit.ui.backpack", mine.backpack, ToolRules.nextBackpackPrice(mine.backpack, currentSite))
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
		-- Devant son Atelier : on laisse d'abord voir la Gangue éclater sur la table (WorkshopView).
		local wait = WorkshopView.revealDelay()
		if wait > 0 then
			task.wait(wait)
		end
		-- Carte de révélation (refaite après le test en Play du 2026-12-19 : c'est LE moment fort du jeu) : rayons tournants à la couleur
		-- de la rareté, la relique en 3D (ou une amphore), son nom, sa rareté, sa mutation et son revenu. Toucher la carte la ferme.
		local holder = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 20,
		}, gui)
		-- Rayons : un grand carré au dégradé de la rareté qui tourne derrière la carte.
		local rays = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1.5, 1.5),
			BackgroundColor3 = rarity.color,
			BackgroundTransparency = 0.25,
			ZIndex = 20,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rays)
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(0.25, 1),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(0.75, 1),
				NumberSequenceKeypoint.new(1, 0.2),
			}),
		}, rays)
		local card = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.PARCH,
			ZIndex = 21,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
		new("UIStroke", { Color = rarity.color, Thickness = 6 }, card)
		new("UIListLayout", {
			Padding = UDim.new(0, 4),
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
				ZIndex = 22,
			}, card)
		end
		line(1, text("restore.reveal"), C.TEXT, 26)
		-- La relique en 3D ; sans modèle, une amphore dans un disque de la couleur de la rareté.
		local picture = new("Frame", {
			LayoutOrder = 2,
			Size = UDim2.fromOffset(130, 130),
			BackgroundTransparency = 1,
			ZIndex = 22,
		}, card)
		-- Disque clair derrière la relique : sans lui, un modèle sombre se perd sur le fond de la carte (vu en Play).
		local disc = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.95, 0.95),
			BackgroundColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.55),
			ZIndex = 22,
		}, picture)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
		new("UIStroke", { Color = rarity.color, Thickness = 4 }, disc)
		local preview = ModelView.preview(picture, reveal.itemId, rarity.color, {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(200, 200, 200),
			LightColor = Color3.new(1, 1, 1),
			LightDirection = Vector3.new(-0.5, -1, -0.8),
			ZIndex = 23,
		})
		if preview == nil then
			BaseUI.icon(disc, "amphora", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.7, 0.7),
				ZIndex = 23,
			})
		end
		line(3, text(item.nameKey), C.SAND_LIGHT, 38)
		line(4, text(rarity.nameKey), rarity.color, 28)
		if mutation ~= nil then
			line(5, text(mutation.nameKey), mutation.color, 26)
		end
		local income = RelicInfo.getIncome(reveal.itemId, if mutation ~= nil then reveal.mutationId else nil)
		if income ~= nil then
			line(6, text("restore.income", Format.number(income)), C.GOLD_LIGHT, 26)
		end
		BaseUI.play(if rarity.order >= 5 then "epic" elseif rarity.order >= 3 then "rare" else "reward")
		local spin = RunService.RenderStepped:Connect(function(dt: number)
			rays.Rotation = (rays.Rotation + dt * 40) % 360
		end)
		local height = if mutation ~= nil then 400 else 370
		-- Petit écran (téléphone en paysage, ~380 px de haut) : la carte se réduit pour tenir entière.
		local screen = gui.AbsoluteSize
		new("UIScale", { Scale = math.clamp(math.min(screen.Y * 0.8 / height, screen.X * 0.8 / 360), 0.5, 1) }, holder)
		TweenService:Create(holder, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(360, height) })
			:Play()
		local closed = false
		local function close()
			if closed then
				return
			end
			closed = true
			local out = TweenService:Create(holder, TweenInfo.new(0.25), { Size = UDim2.fromOffset(0, 0) })
			out.Completed:Once(function()
				spin:Disconnect()
				holder:Destroy()
			end)
			out:Play()
		end
		holder.Activated:Connect(close)
		-- Les raretés élevées restent plus longtemps à l'écran.
		task.delay(if rarity.order >= 5 then 5 elseif rarity.order >= 3 then 3.8 else 2.8, close)
	end)
end

return PitUI
