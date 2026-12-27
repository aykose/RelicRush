--!strict

-- Départ en expédition par le PORTAIL (la « faille » de la plaza, Workspace.Portal) : l'invite du portail ouvre le panneau de départ (solo, file anonyme, quitter la
-- file), l'état (délai avant la prochaine expédition) et l'accès aux caisses ; pendant l'expédition, vague et temps restant s'affichent en haut. Si le portail
-- n'existe pas dans la place, un bouton provisoire prend le relais. Tout vient d'attributs écrits par le serveur ; le client n'envoie que ExpeditionJoin(mode) et
-- ExpeditionLeave, que le serveur contrôle (droit, délai). Les chiffres affichés sont une estimation : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local CrateUI = require(script.Parent.CrateUI)
local DigKit = require(script.Parent.DigKit)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local Digs = require(ReplicatedStorage.Shared.Config.Digs)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local COLOR_TEXT = BaseUI.Colors.TEXT
local CLOSE_DISTANCE = 32 -- le panneau se ferme si on s'éloigne du portail
local FALLBACK_AFTER = 8 -- secondes d'attente du portail avant d'afficher le bouton provisoire

local ExpeditionUI = {}

local player = Players.LocalPlayer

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

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function ExpeditionUI.start()
	local gui = new("ScreenGui", {
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Name = "ExpeditionGui",
		ResetOnSpawn = false,
		DisplayOrder = 12, -- au-dessus du HUD (boutons) : le panneau du portail ne doit jamais être recouvert
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Fond assombri + fenêtre de la Faille (bandeau violet, éclair). `panel` désigne le fond : sa visibilité ouvre et ferme tout l'écran.
	local panel = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BaseUI.Colors.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, card, closeButton = BaseUI.window(panel, {
		width = 440,
		-- 496 : le contenu (boutons jusqu'à « Caisses ») descend à 482 ; avec 456, le bas de la fenêtre et son cadre étaient coupés sur iPhone (2026-12-20).
		height = 496,
		title = text("expedition.title"),
		icon = "bolt",
		color = BaseUI.Colors.PURPLE,
	})
	local C = BaseUI.Colors

	local function label(parent: Instance, props: { [string]: any }): TextLabel
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.TextColor3 = props.TextColor3 or COLOR_TEXT
		props.Font = props.Font or Enum.Font.FredokaOne
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		return new("TextLabel", props, parent)
	end

	-- État : texte à gauche, Fragments (gemme + nombre) à droite.
	local status = label(card, {
		Position = UDim2.fromOffset(20, 6),
		Size = UDim2.fromOffset(280, 38),
		TextSize = 16,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
	})
	BaseUI.icon(card, "gem", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -86, 0, 10),
		Size = UDim2.fromOffset(28, 28),
	})
	local fragmentsLabel = label(card, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 10),
		Size = UDim2.fromOffset(62, 28),
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Bandeau : fond violet nuit, éclair en image, pastilles « 1 à 4 joueurs » et « Butin ».
	local art = new("Frame", {
		Position = UDim2.fromOffset(16, 48),
		Size = UDim2.fromOffset(408, 112),
		BackgroundColor3 = C.WHITE,
		ClipsDescendants = true,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, art)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(126, 62, 112), Color3.fromRGB(58, 20, 50)),
		Rotation = 90,
	}, art)
	BaseUI.brass(art, 1.5)
	BaseUI.icon(art, "bolt", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(88, 88),
	})
	for _, spark in { { 0.18, 0.25 }, { 0.82, 0.3 }, { 0.3, 0.6 }, { 0.72, 0.62 } } do
		BaseUI.icon(art, "star", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(spark[1], spark[2]),
			Size = UDim2.fromOffset(14, 14),
			ImageTransparency = 0.3,
		})
	end
	local chips = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -16, 0, 20),
		BackgroundTransparency = 1,
	}, art)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, chips)
	for _, key in { "expedition.chipPlayers", "expedition.chipLoot" } do
		local chip = label(chips, {
			Size = UDim2.fromOffset(180, 20),
			BackgroundTransparency = 0.2,
			BackgroundColor3 = C.PARCH_LIGHT,
			TextSize = 11,
			TextColor3 = C.TEXT,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = text(key),
		})
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, chip)
	end
	local openingLabel = label(art, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(1, -16, 0, 20),
		TextSize = 14,
		TextColor3 = C.WHITE,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = text("expedition.opening"),
		Visible = false,
	})

	-- Boutons empilés : départ solo (vert), file d'équipe (jaune), quitter la file (rouge), caisses (rose).
	local buttons = new("Frame", {
		Position = UDim2.fromOffset(16, 170),
		Size = UDim2.fromOffset(408, 266),
		BackgroundTransparency = 1,
	}, card)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, buttons)
	local order = 0
	local function button(textValue: string, kind: string, height: number): TextButton
		order += 1
		local b = new("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			Font = Enum.Font.FredokaOne,
			TextSize = 22,
			TextWrapped = true,
			Text = textValue,
		}, buttons)
		BaseUI.skinButton(b, kind)
		return b
	end
	-- Quatre cases d'équipe, visibles pendant la recherche : « TOI » (vert), les autres joueurs déjà en file (rose), puis « ? » (libre).
	local slotsRow = new("Frame", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundTransparency = 1,
		Visible = false,
	}, buttons)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, slotsRow)
	local slots: { TextLabel } = {}
	local slotIcons: { ImageLabel } = {}
	for index = 1, 4 do
		local slot = label(slotsRow, {
			LayoutOrder = index,
			Size = UDim2.new(0.25, -6, 1, 0),
			BackgroundTransparency = 0,
			Font = Enum.Font.FredokaOne,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Bottom,
		})
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, slot)
		BaseUI.brass(slot, 1.5)
		slotIcons[index] = BaseUI.icon(slot, "question", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 4),
			Size = UDim2.fromOffset(36, 36),
		})
		slots[index] = slot
	end
	-- CHOIX DE LA FOUILLE : une case par Fouille activée (Config/Digs). Une Fouille dont l'Aile n'est pas débloquée est grisée avec un cadenas et le Rebirth requis ; la sélection est un
	-- simple choix d'AFFICHAGE : le serveur revérifie tout (existence, activation, niveau de Rebirth) quand on lance. Par défaut : la Fouille de l'Aile la plus avancée du joueur.
	local digRow = new("Frame", {
		LayoutOrder = -1,
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundTransparency = 1,
		Visible = false,
	}, buttons)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, digRow)
	local selectedDig = ""
	local digTiles: { { dig: Digs.Dig, tile: TextButton, lock: ImageLabel } } = {}
	local function currentRebirths(): number
		local value = player:GetAttribute("Rebirths")
		return if type(value) == "number" then value else 0
	end
	local function refreshDigTiles()
		local rebirths = currentRebirths()
		if selectedDig == "" or not DigRules.isUnlocked(selectedDig, rebirths) then
			local fallback = DigRules.defaultFor(rebirths)
			selectedDig = if fallback ~= nil then fallback.id else ""
		end
		for _, entry in digTiles do
			local unlocked = DigRules.isUnlocked(entry.dig.id, rebirths)
			local wing = WingRules.get(entry.dig.wing)
			local subtitle = if unlocked
				then text("expedition.dig.wing." .. entry.dig.wing)
				else text("expedition.dig.locked", if wing ~= nil then wing.requiredRebirth else 0)
			entry.tile.Text = text(entry.dig.nameKey) .. "\n" .. subtitle
			BaseUI.skinButton(entry.tile, if entry.dig.id == selectedDig then "vert" else "bois")
			entry.tile.Active = unlocked
			entry.tile.TextTransparency = if unlocked then 0 else 0.45
			entry.lock.Visible = not unlocked
		end
	end
	for index, dig in Digs.List do
		if dig.enabled then
			local tile = new("TextButton", {
				LayoutOrder = index,
				Size = UDim2.new(0.5, -4, 1, 0),
				Font = Enum.Font.FredokaOne,
				TextSize = 15,
				TextWrapped = true,
				Text = "",
			}, digRow)
			BaseUI.skinButton(tile, "bois")
			local lock = BaseUI.icon(tile, "lock", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(20, 20),
				Visible = false,
			})
			table.insert(digTiles, { dig = dig, tile = tile, lock = lock })
			tile.Activated:Connect(function()
				if DigRules.isUnlocked(dig.id, currentRebirths()) then
					selectedDig = dig.id
					refreshDigTiles()
				end
			end)
		end
	end
	refreshDigTiles()
	-- Étape « finis la Faille » du tutoriel : un seul bouton, la Faille d'entraînement (gratuite, simplifiée). Le serveur vérifie que l'étape est bien la courante.
	local tutorialButton = button(text("expedition.tutorial"), "vert", 60)
	tutorialButton.Visible = false
	local soloButton = button(text("expedition.solo"), "vert", 52)
	local queueButton = button(text("expedition.queue"), "laiton", 52)
	local leaveButton = button(text("expedition.leave"), "velours", 52)
	local crateButton = button(text("expedition.crates"), "bordeaux", 46)

	local function openPanel()
		panel.Visible = true
		BaseUI.notifyPanelOpened("rift") -- le tutoriel attend l'ouverture de l'écran de la Faille
	end
	-- Fouille choisie dans les cases ci-dessus (le serveur revérifie tout). Le tutoriel impose la sienne : l'identifiant envoyé est alors ignoré.
	local function chosenDig(): string
		return selectedDig
	end
	tutorialButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("tutorial", chosenDig())
	end)
	soloButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("solo", chosenDig())
	end)
	queueButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("queue", chosenDig())
	end)
	leaveButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
	end)
	crateButton.Activated:Connect(function()
		panel.Visible = false
		CrateUI.open()
	end)
	closeButton.Activated:Connect(function()
		panel.Visible = false
	end)

	-- Le portail : son invite ouvre le panneau. Attente limitée ; sans portail dans la place, un bouton provisoire sous le HUD le remplace.
	local portalPosition: Vector3? = nil
	task.spawn(function()
		if not Settings.Features.riftEntry then
			return -- on n'entre en Fouille que par le Tombeau, au fond du Gouffre (TombUI) : ni portail ni bouton de repli
		end
		local portal = workspace:WaitForChild("Portal", FALLBACK_AFTER)
		local rift = portal and portal:WaitForChild("Rift", FALLBACK_AFTER)
		local prompt = rift and rift:WaitForChild("RiftPrompt", FALLBACK_AFTER)
		if prompt ~= nil and prompt:IsA("ProximityPrompt") and rift ~= nil and rift:IsA("BasePart") then
			prompt.ActionText = text("expedition.portal")
			prompt.ObjectText = text("expedition.title")
			portalPosition = rift.Position
			-- L'invite est rattachée au centre du disque (≈ 13 studs de haut) : de près, ce point sort du haut de l'écran et Roblox ne montre
			-- pas une invite hors écran (vu en Play le 2026-12-19 : impossible d'entrer sans lever la caméra). Ici, côté client seulement,
			-- elle passe sur un point d'attache à hauteur d'yeux, au pied de la Faille.
			local anchor = Instance.new("Attachment")
			anchor.Name = "RiftPromptAnchor"
			anchor.Parent = rift
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { rift }
			local ground = workspace:Raycast(rift.Position, Vector3.new(0, -40, 0), params)
			local groundY = if ground ~= nil then ground.Position.Y else rift.Position.Y - rift.Size.Y / 2
			anchor.WorldPosition = Vector3.new(rift.Position.X, groundY + 4, rift.Position.Z)
			prompt.Parent = anchor
			prompt.Triggered:Connect(openPanel)
		else
			local fallback = new("TextButton", {
				Position = UDim2.fromOffset(16, 104),
				Size = UDim2.fromOffset(130, 48),
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				Text = text("expedition.title"),
			}, gui)
			BaseUI.skinButton(fallback, "bronze")
			fallback.Activated:Connect(openPanel)
		end
	end)

	-- Pendant l'expédition, en haut à droite, sans cadre (maquette validée le 2026-12-27) : le temps restant, puis une case par morceau à trouver.
	local runStage = DigKit.stage(gui)
	local runRow = new("Frame", {
		Name = "Run",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 16),
		Size = UDim2.fromOffset(300, 48),
		BackgroundTransparency = 1,
		Visible = false,
	}, runStage)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 9),
	}, runRow)
	local runClock, runClockStroke = DigKit.text(runRow, {
		Name = "Clock",
		LayoutOrder = 0,
		Size = UDim2.fromOffset(84, 48),
		TextSize = 31,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local pieces: { { box: Frame, icon: ImageLabel } } = {}
	local function refreshPieces()
		local total = math.clamp(number("ExpeditionPiecesTotal"), 0, 6)
		local found = number("ExpeditionPiecesFound")
		for index = #pieces + 1, total do
			local box = new("Frame", {
				Name = "Piece" .. index,
				LayoutOrder = index,
				Size = UDim2.fromOffset(46, 46),
			}, runRow)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, box)
			new("UIStroke", { Color = Color3.fromRGB(232, 182, 76), Thickness = 3 }, box)
			local icon = new("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.88, 0.88),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
			}, box)
			pieces[index] = { box = box, icon = icon }
		end
		for index, piece in pieces do
			local has = index <= found
			piece.box.Visible = index <= total
			piece.box.BackgroundColor3 = if has then Color3.fromRGB(255, 224, 138) else Color3.fromRGB(150, 108, 62)
			piece.box.BackgroundTransparency = if has then 0 else 0.3
			piece.icon.Image = Icons.get(DigKit.look().relic)
			-- Pas encore trouvé : la même image en silhouette.
			piece.icon.ImageColor3 = if has then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			piece.icon.ImageTransparency = if has then 0 else 0.35
		end
	end
	player:GetAttributeChangedSignal("ExpeditionPiecesTotal"):Connect(refreshPieces)
	player:GetAttributeChangedSignal("ExpeditionPiecesFound"):Connect(refreshPieces)
	DigKit.onLook(function()
		runClockStroke.Color = DigKit.look().outline
		refreshPieces()
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		local state = player:GetAttribute("ExpeditionState")
		local inRun = state == "inExpedition"
		if inRun then
			panel.Visible = false
		end
		local stepIndex = player:GetAttribute("TutorialStep")
		local step = if type(stepIndex) == "number" then Tutorial.Steps[stepIndex] else nil
		local training = step ~= nil and step.id == "riftRun"
		tutorialButton.Visible = training and state == nil
		digRow.Visible = state == nil and not training
		if digRow.Visible then
			refreshDigTiles()
		end
		soloButton.Visible = state == nil and not training
		queueButton.Visible = state == nil and not training
		leaveButton.Visible = state == "queued"
		chips.Visible = state ~= "queued"
		slotsRow.Visible = state == "queued"
		local queuedCount = math.clamp(number("ExpeditionQueueCount"), 1, 4)
		for index, slot in slots do
			if index == 1 then
				slot.Text = text("expedition.slotYou")
				slot.BackgroundColor3 = BaseUI.Colors.FOREST
				slot.TextColor3 = BaseUI.Colors.WHITE
				slotIcons[index].Image = Icons.get("person")
			elseif index <= queuedCount then
				slot.Text = text("expedition.slotPlayer")
				slot.BackgroundColor3 = BaseUI.Colors.BORDEAUX
				slot.TextColor3 = BaseUI.Colors.WHITE
				slotIcons[index].Image = Icons.get("person")
			else
				slot.Text = ""
				slot.BackgroundColor3 = BaseUI.Colors.PURPLE
				slot.TextColor3 = BaseUI.Colors.WHITE
				slotIcons[index].Image = Icons.get("question")
			end
		end
		openingLabel.Visible = state == "queued"
		fragmentsLabel.Text = tostring(number("Fragments")) -- la gemme dit « Fragments »

		-- Trop loin du portail : le panneau se ferme tout seul.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if panel.Visible and portalPosition ~= nil and root ~= nil and root:IsA("BasePart") then
			if (root.Position - portalPosition).Magnitude > CLOSE_DISTANCE then
				panel.Visible = false
			end
		end

		if state == "queued" then
			local since = player:GetAttribute("ExpeditionQueuedAt")
			status.Text = text(
				"expedition.searching",
				clock(if type(since) == "number" then workspace:GetServerTimeNow() - since else 0)
			)
		else
			local digs: ExpeditionRules.Digs = {
				freeDay = number("ExpeditionFreeDay"),
				cooldownUntil = number("ExpeditionCooldownUntil"),
				tickets = 0,
				reserved = false,
			}
			local check = ExpeditionRules.check(digs, os.time())
			status.Text = if check.kind == "free"
				then text("expedition.freeReady")
				elseif check.kind == "ready" then text("expedition.ready")
				else text("expedition.wait", clock(check.waitSeconds))
		end

		runRow.Visible = inRun and player:GetAttribute("ExpeditionEnding") ~= true
		if inRun then
			local endsAt = player:GetAttribute("ExpeditionEndsAt")
			runClock.Text = clock(if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0)
		end
	end)
end

return ExpeditionUI
