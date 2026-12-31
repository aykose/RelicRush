--!strict

-- Interface du Gouffre (refonte 2026-12-19, sections 5 et 12) : sac, pioche, Atelier de restauration, butin et révélation.
-- Affichage pur + intentions (PitBuy, PitDeposit) : le serveur décide des prix et de tout le reste. Mobile d'abord : gros boutons à droite,
-- un seul geste par action. ÉCRIT SANS STUDIO (2026-12-19) : à tester en Play, interrupteur Settings.Features.pit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local Guide = require(script.Parent.Guide)
local BagUI = require(script.Parent.BagUI)
local DynamiteUI = require(script.Parent.DynamiteUI)
local FavoritePrompt = require(script.Parent.FavoritePrompt)
local PitAltarView = require(script.Parent.PitAltarView)
local PitWingUI = require(script.Parent.PitWingUI)
local ModelView = require(script.Parent.ModelView)
local WorkshopUI = require(script.Parent.WorkshopUI)
local WorkshopView = require(script.Parent.WorkshopView)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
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

-- Colonne de droite : Sac, Outils, Atelier au bord ; la Dynamite et la pastille « ami » à leur gauche.
local ROW = BaseUI.ROUND_HEIGHT + 1
local COLUMN_WIDTH = BaseUI.ROUND_WIDTH * 2 + 8
local COLUMN_HEIGHT = ROW * 3 - 6 -- le nom du dernier bouton finit un peu avant le bas de sa case
local function at(column: number, row: number): UDim2
	return UDim2.fromOffset(column * (BaseUI.ROUND_WIDTH + 8), row * ROW)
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

	local column = new("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 90),
		Size = UDim2.fromOffset(COLUMN_WIDTH, COLUMN_HEIGHT),
		BackgroundTransparency = 1,
	}, gui)
	-- Petit écran (vu au simulateur iPhone le 2026-12-19 : 750 x 381, la colonne de 360 px débordait en haut et couvrait les pièces) :
	-- la colonne se réduit pour tenir entre le panneau des pièces (en haut) et le bas de l'écran.
	-- Sur tactile, la colonne se place à GAUCHE du bouton de saut (il était dessous : sauter sert à sortir d'un trou du Gouffre).
	local columnScale = new("UIScale", {}, column)
	local TOP = 88 -- sous le panneau des pièces et la ligne d'objectif
	local margin = 6 -- px entre la colonne et le bord de la zone sûre (négatif : dans la bande de l'encoche)
	local function fitColumn()
		local size = gui.AbsoluteSize
		local bottom = size.Y - 12
		-- Échelle : la plus petite entre « tenir en hauteur » et « suivre la largeur de l'écran » (comme HeistUI).
		local scale = math.min(math.clamp((bottom - TOP) / COLUMN_HEIGHT, 0.55, 1), BaseUI.hudScale(gui))
		columnScale.Scale = scale
		-- Collée au bord droit ; décalée à gauche du bouton de saut seulement si elle descend jusqu'à lui.
		local right = margin
		local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
		if touchGui ~= nil and touchGui:IsA("ScreenGui") and touchGui.Enabled then
			local jump = touchGui:FindFirstChild("JumpButton", true)
			if
				jump ~= nil
				and jump:IsA("GuiObject")
				and jump.Visible
				and column.AbsolutePosition.Y + COLUMN_HEIGHT * scale > jump.AbsolutePosition.Y - 8
			then
				right = math.max(margin, size.X - jump.AbsolutePosition.X + 8)
			end
		end
		column.Position = UDim2.new(1, -right, 0, TOP)
	end
	BaseUI.hugRight(gui, function(x)
		margin = -x
		fitColumn()
	end)
	-- Le bouton de saut apparaît (ou disparaît) quand l'appareil change de mode d'entrée : on revérifie chaque seconde, c'est un calcul minuscule.
	task.spawn(function()
		while gui.Parent ~= nil do
			fitColumn()
			task.wait(1)
		end
	end)

	-- Pendant un vol contre soi, le gros bouton Filet prend cette place (DefenseUI, attribut local NetShown).
	local function updateNetShown()
		column.Visible = player:GetAttribute("NetShown") ~= true
	end
	player:GetAttributeChangedSignal("NetShown"):Connect(updateNetShown)
	updateNetShown()

	-- Le sac s'ouvre au toucher (contenu par taille de Gangue) ; sa pastille devient rouge quand il est plein.
	BagUI.start()
	WorkshopUI.start()
	local bagRound = BaseUI.roundButton(
		column,
		{ name = "Bag", kind = "noyer", icon = "bag", label = text("hud.bag"), position = at(1, 0) }
	)
	local bagButton = bagRound.button
	local function openBag()
		BaseUI.openPanel("bag")
	end
	bagButton.Activated:Connect(openBag)
	Gamepad.button("Bag", bagButton, Controls.Pad.bag, openBag, "left")

	-- Pastille « ami à côté » : le serveur pose l'attribut PitFriendBonus (un ami Roblox creuse à moins de 30 studs : +10 % de chance de Gangue).
	local friendChip = new("TextLabel", {
		Name = "FriendBonus",
		Position = UDim2.fromOffset(-26, 24),
		Size = UDim2.fromOffset(BaseUI.ROUND_WIDTH + 28, 28),
		BackgroundColor3 = C.FOREST,
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.INK,
		TextScaled = true,
		Text = text("hud.friendBonus"),
		Visible = false,
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, friendChip)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, friendChip)
	new("UITextSizeConstraint", { MaxTextSize = 18 }, friendChip)
	local function updateFriendChip()
		friendChip.Visible = player:GetAttribute("PitFriendBonus") == true
	end
	player:GetAttributeChangedSignal("PitFriendBonus"):Connect(updateFriendChip)
	updateFriendChip()

	local upgrades = BaseUI.roundButton(
		column,
		{ name = "Upgrades", kind = "laiton", icon = "pick", label = text("hud.tools"), position = at(1, 1) }
	)
	local upgradesButton = upgrades.button
	local workshop = BaseUI.roundButton(
		column,
		{ name = "Workshop", kind = "vert", icon = "brush", label = text("hud.workshop"), position = at(1, 2) }
	)
	-- Un débutant ne voit que les boutons déjà présentés (Guide).
	Guide.register("g_bag", bagButton)
	Guide.register("g_tools", upgradesButton)
	Guide.register("g_workshop", workshop.button)
	local function updateGuided()
		bagRound.cell.Visible = Guide.shown("g_bag")
		upgrades.cell.Visible = Guide.shown("g_tools")
		workshop.cell.Visible = Guide.shown("g_workshop")
	end
	Guide.changed:Connect(updateGuided)
	updateGuided()
	-- Sélecteur d'Aile : plus de bouton ici (2026-12-22, « trop de boutons »), un autel au bord du Gouffre l'ouvre.
	PitWingUI.start()
	PitAltarView.start()

	-- Dynamite (2026-12-22) : visible près du Gouffre. Elle ouvre une fenêtre : jamais utilisée d'un seul toucher (elle est payée en Robux).
	DynamiteUI.start()
	local dynamite = BaseUI.roundButton(
		column,
		{ name = "Dynamite", kind = "velours", icon = "bolt", label = text("hud.dynamite"), position = at(0, 1) }
	)
	dynamite.cell.Visible = false
	dynamite.button.Activated:Connect(function()
		BaseUI.openPanel("dynamite")
	end)

	local function openUpgrades()
		BaseUI.openPanel("upgrades") -- UpgradesUI
	end
	upgradesButton.Activated:Connect(openUpgrades)
	Gamepad.button("Upgrades", upgradesButton, Controls.Pad.upgrades, openUpgrades, "left")
	-- Atelier : vide le sac sur les tables et montre le temps restant (WorkshopUI).
	workshop.button.Activated:Connect(WorkshopUI.use)
	Gamepad.button("Deposit", workshop.button, Controls.Pad.deposit, WorkshopUI.use, "left")

	-- Les prix des améliorations sont dans la page Améliorations (UpgradesUI).
	local mine: any = nil
	local siteId = "Classic"
	local function refresh()
		if mine == nil then
			return
		end
		local bag, ready = 0, 0
		local soonest = math.huge
		local now = Workspace:GetServerTimeNow()
		for _, g in mine.gangues or {} do
			if g.state == "bag" then
				bag += 1
			elseif g.state == "restoring" then
				if type(g.startedAt) == "number" and type(g.duration) == "number" then
					soonest = math.min(soonest, g.startedAt + g.duration - now)
				end
			elseif g.state == "ready" then
				ready += 1
			end
		end
		Guide.update(mine)
		BagUI.update(mine.gangues or {})
		WorkshopUI.update(mine, siteId)
		DynamiteUI.update(mine.dynamite)
		local owned = DynamiteUI.owned()
		dynamite.setBadge(if owned > 0 then tostring(owned) else nil, C.BRASS_DARK)
		dynamite.cell.Visible = Guide.shown("dynamite") and DynamiteUI.nearPit() and DynamiteUI.useful()
		PitWingUI.update(mine.lootWing, mine.wingReadyAt)
		local capacity = mine.capacity or ToolRules.capacity(mine.backpack, false)
		bagRound.setBadge(`{bag}/{capacity}`, if bag >= capacity then nil else C.BRASS_DARK)
		-- L'aura seulement quand il y a quelque chose à restaurer ; la pastille montre la prochaine relique prête.
		BaseUI.aura(workshop.button, bag > 0)
		workshop.setBadge(
			if ready > 0 then "!" elseif soonest < math.huge then clock(soonest) else nil,
			if ready > 0 then nil else C.BRASS_DARK
		)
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
	local notes = 0 -- messages « déjà possédée » à l'écran : l'un sous l'autre quand plusieurs reliques sortent ensemble
	local function popup(message: string, color: Color3, big: boolean, seconds: number?)
		local row = if seconds ~= nil then math.min(notes, 3) * 0.12 else 0
		if seconds ~= nil then
			notes += 1
		end
		local label = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.32 + row),
			Size = UDim2.fromOffset(if big then 420 else 220, if seconds ~= nil then 34 elseif big then 56 else 36), -- « déjà possédée » : une ligne
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextColor3 = color,
			TextStrokeTransparency = 0,
			TextStrokeColor3 = C.OUTLINE,
			TextScaled = true,
			Text = message,
		}, gui)
		local tween = TweenService:Create(
			label,
			TweenInfo.new(
				seconds or (if big then 1.6 else 0.9),
				if seconds ~= nil then Enum.EasingStyle.Cubic else Enum.EasingStyle.Quad,
				if seconds ~= nil then Enum.EasingDirection.In else Enum.EasingDirection.Out -- message à lire : net d'abord, effacé à la fin
			),
			{
				Position = UDim2.fromScale(0.5, (if seconds ~= nil then 0.3 else 0.24) + row),
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}
		)
		tween.Completed:Once(function()
			label:Destroy()
			if seconds ~= nil then
				notes -= 1
			end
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
		if type(loot.blast) == "number" then
			BaseUI.play("epic")
			popup(text("dynamite.result", loot.blast), C.GOLD_LIGHT, true)
		elseif type(loot.size) == "string" then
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
		-- Relique déjà possédée (retour du 2026-12-27) : pas de carte animée, un simple message.
		if reveal.known == true then
			local name = text(item.nameKey)
			if mutation ~= nil then
				name = text(mutation.nameKey) .. " " .. name
			end
			BaseUI.play("reward")
			popup(text("restore.owned", name), BaseUI.readable(rarity.color), true, 2.4)
			return
		end
		-- Un moment à la fois (ScreenFlow) : la carte attend qu'aucun autre écran ne soit au centre, et cache la pile du haut le temps qu'elle dure.
		ScreenFlow.show("reveal", function(done)
			if typeof(reveal.at) == "Vector3" then
				WorkshopView.burstAt(reveal.at, reveal.itemId, reveal.mutationId) -- première relique : elle sort de la roche, puis la carte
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
					Font = Enum.Font.FredokaOne,
					TextColor3 = color,
					TextScaled = true,
					Text = value,
					ZIndex = 22,
				}, card)
			end
			line(
				1,
				text(
					if type(reveal.titleKey) == "string"
						then reveal.titleKey
						elseif
							type(reveal.itemId) == "string" and RelicInfo.isVariant(reveal.itemId)
						then "secret.variant"
						else "restore.reveal"
				),
				C.TEXT,
				26
			)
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
			line(4, text(rarity.nameKey), BaseUI.readable(rarity.color), 28)
			if mutation ~= nil then
				line(5, text(mutation.nameKey), BaseUI.readable(mutation.color), 26)
			end
			local income = RelicInfo.getIncome(reveal.itemId, if mutation ~= nil then reveal.mutationId else nil)
			if income ~= nil then
				line(6, text("restore.income", Format.number(income)), C.GOLD_LIGHT, 26)
			end
			if reveal.at ~= nil then
				line(7, text("pit.firstNext"), C.SEPIA, 46) -- la première seulement : les suivantes passent par l'Atelier
			end
			BaseUI.play(if rarity.order >= 5 then "epic" elseif rarity.order >= 3 then "rare" else "reward")
			local spin = RunService.RenderStepped:Connect(function(dt: number)
				rays.Rotation = (rays.Rotation + dt * 40) % 360
			end)
			local height = (if mutation ~= nil then 400 else 370) + (if reveal.at ~= nil then 50 else 0)
			-- Petit écran (téléphone en paysage, ~380 px de haut) : la carte se réduit pour tenir entière.
			local screen = gui.AbsoluteSize
			new(
				"UIScale",
				{ Scale = math.clamp(math.min(screen.Y * 0.8 / height, screen.X * 0.8 / 360), 0.5, 1) },
				holder
			)
			TweenService
				:Create(holder, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(360, height) })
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
					done()
					if rarity.order >= 3 and reveal.at == nil then
						FavoritePrompt.offer()
					end
				end)
				out:Play()
			end
			holder.Activated:Connect(close)
			-- Les raretés élevées restent plus longtemps à l'écran.
			task.delay(
				if rarity.order >= 5 or reveal.at ~= nil then 5 elseif rarity.order >= 3 then 3.8 else 2.8,
				close
			)
		end, { priority = ScreenFlow.Priority.reveal, cover = true })
	end)
end

return PitUI
