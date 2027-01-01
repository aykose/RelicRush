--!strict

-- Interface du tutoriel, mobile d'abord : une bulle en haut de l'écran avec le texte de l'étape en cours, une flèche qui rebondit
-- au-dessus de la cible, et un petit bouton « Passer » toujours visible. Tout vient de l'attribut TutorialStep écrit par le serveur
-- (affichage seulement) ; le client n'envoie que TutorialSkip, et le serveur seul valide les étapes.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local Guide = require(script.Parent.Guide)
local MuseumView = require(script.Parent.MuseumView)
local ScreenFlow = require(script.Parent.ScreenFlow)

local COLOR_PANEL = BaseUI.Colors.PARCH -- cartels du tutoriel : parchemin, texte encre
local COLOR_TEXT = BaseUI.Colors.TEXT
local COLOR_GOLD = BaseUI.Colors.BRASS_LIGHT -- flèche (sur le décor, pas sur un cartel)
local COLOR_PATH = BaseUI.Colors.GUIDE -- chevrons du chemin au sol
local COLOR_MUTED = BaseUI.Colors.INK_SOFT

local TutorialUI = {}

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

-- Ma vitrine 1 (étape « relique offerte »), lue sur le socle de MON musée.
local function findMyFirstPedestal(): BasePart?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local pedestal = museum:FindFirstChild("Pedestals") and museum.Pedestals:FindFirstChild("Slot_1")
			return if pedestal ~= nil and pedestal:IsA("BasePart") then pedestal else nil
		end
	end
	return nil
end

local function findMySpawn(): BasePart?
	local museums = workspace:FindFirstChild("Museums")
	if museums == nil then
		return nil
	end
	for _, museum in museums:GetChildren() do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local spawn = museum:FindFirstChild("Spawn")
			return if spawn ~= nil and spawn:IsA("BasePart") then spawn else nil
		end
	end
	return nil
end

-- Reliques posées dans MON musée (socles dont j'ai l'attribut ItemId).
local function myRelics(): { { itemId: string, mutationId: string? } }
	local list = {}
	local museums = workspace:FindFirstChild("Museums")
	for _, museum in if museums then museums:GetChildren() else {} do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local pedestals = museum:FindFirstChild("Pedestals")
			for _, pedestal in if pedestals then pedestals:GetChildren() else {} do
				local itemId = pedestal:GetAttribute("ItemId")
				if type(itemId) == "string" then
					local mutationId = pedestal:GetAttribute("MutationId")
					table.insert(
						list,
						{ itemId = itemId, mutationId = if type(mutationId) == "string" then mutationId else nil }
					)
				end
			end
		end
	end
	return list
end

-- Contextes qui déclenchent une astuce (clé = Tutorial.Hints[i].trigger). Tout est lu sur l'état déjà répliqué : aucun appel serveur.
local TRIGGERS: { [string]: () -> boolean } = {
	sellable = function()
		for _, relic in myRelics() do
			if RelicInfo.getSellPrice(relic.itemId, relic.mutationId) ~= nil then
				return true
			end
		end
		return false
	end,
	secondRelic = function()
		return #myRelics() >= 2
	end,
	playerNearby = function()
		-- Le bouton Alarme n'est affiché que pendant la Nuit des Voleurs (et l'alerte) : l'astuce attend ce moment.
		if not HeistRules.alarmUseful(workspace:GetServerTimeNow(), Settings.Features.heistNight == true, false) then
			return false
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return false
		end
		for _, other in Players:GetPlayers() do
			local otherRoot = if other ~= player and other.Character
				then other.Character:FindFirstChild("HumanoidRootPart")
				else nil
			if
				otherRoot ~= nil
				and otherRoot:IsA("BasePart")
				and (otherRoot.Position - root.Position).Magnitude < 40
			then
				return true
			end
		end
		return false
	end,
	beingRobbed = function()
		return player:GetAttribute("StealerUserId") ~= nil
	end,
	nearRebirth = function()
		local level = player:GetAttribute("Rebirths")
		local coins = player:GetAttribute("Coins")
		return type(level) == "number" and type(coins) == "number" and coins >= RebirthRules.threshold(level) * 0.5
	end,
}

local function readSeen(): { [string]: boolean }
	local seen = {}
	local raw = player:GetAttribute("TutorialSeen")
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			seen[id] = true
		end
	end
	return seen
end

-- Mannequin d'entraînement : dessiné en LOCAL à la position publiée par le serveur (attribut TutorialDummy). Personne d'autre ne le
-- voit. Le client signale seulement le début, la fin et l'abandon du maintien ; le serveur mesure et décide.
local dummy: BasePart? = nil

local function destroyDummy()
	if dummy ~= nil then
		dummy:Destroy()
		dummy = nil
	end
end

local function createDummy(position: Vector3)
	destroyDummy()
	-- Socle d'entraînement = le MÊME socle que ceux des musées (copie de la vitrine 1 de mon musée), POSÉ AU SOL de la plaza, avec une relique commune dessus (comme dans les vitrines).
	local template = findMyFirstPedestal()
	local body: BasePart
	if template ~= nil then
		body = template:Clone()
		for name in body:GetAttributes() do
			body:SetAttribute(name, nil)
		end
		body:ClearAllChildren()
	else
		body = new(
			"Part",
			{ Size = Vector3.new(4, 3, 4), Color = Color3.fromRGB(60, 52, 30), Material = Enum.Material.Metal }
		)
	end
	body.Name = "TutorialDummy"
	body.Anchored = true
	body.CanCollide = true
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(position + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	local groundY = if hit then hit.Position.Y else 0
	body.Position = Vector3.new(position.X, groundY + body.Size.Y / 2, position.Z)
	body.Parent = workspace
	MuseumView.showStatic(body, Tutorial.PedestalItem)
	body.Destroying:Connect(function()
		MuseumView.hideStatic(body)
	end)

	local prompt = new("ProximityPrompt", {
		ObjectText = "",
		ActionText = text("ui.steal"),
		KeyboardKeyCode = Enum.KeyCode.G,
		GamepadKeyCode = Controls.Prompt.steal,
		HoldDuration = Settings.Steal.holdSeconds,
		MaxActivationDistance = Settings.Steal.range,
		RequiresLineOfSight = false,
	}, body)
	local completed = false
	prompt.PromptButtonHoldBegan:Connect(function()
		completed = false
		Remotes.get(Remotes.Names.TutorialDummy):FireServer("begin")
	end)
	prompt.Triggered:Connect(function()
		completed = true
		Remotes.get(Remotes.Names.TutorialDummy):FireServer("commit")
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		task.delay(0.15, function()
			if not completed then
				Remotes.get(Remotes.Names.TutorialDummy):FireServer("cancel")
			end
		end)
	end)
	dummy = body
end

-- Cible de la flèche selon l'étape (identifiant de Tutorial.Steps).
local function findTarget(stepId: string): BasePart?
	-- Pendant la Faille d'entraînement, le portail de la plaza n'est plus la cible (le serveur guide avec sa propre flèche vers le gardien).
	if type(player:GetAttribute("TutorialRiftHint")) == "string" then
		return nil
	end
	-- Cibles nommées dans la config : plaques du Hub des menus et Faille des Fouilles.
	for _, step in Tutorial.Steps do
		if step.id == stepId and step.target ~= nil then
			if step.target == "portal" then
				local portal = workspace:FindFirstChild("Portal")
				local rift = portal and portal:FindFirstChild("Rift")
				return if rift ~= nil and rift:IsA("BasePart") then rift else nil
			end
			if step.target == "pit" then
				local origin = workspace:FindFirstChild("PitOrigin")
				return if origin ~= nil and origin:IsA("BasePart") then origin else nil
			elseif step.target == "home" then
				return findMySpawn()
			end
			local hub = workspace:FindFirstChild("MenuHub")
			local plate = hub and hub:FindFirstChild("Plate_" .. string.gsub(step.target, "^plate_", ""), true)
			return if plate ~= nil and plate:IsA("BasePart") then plate else nil
		end
	end
	if stepId == "night" then
		local stand = workspace:FindFirstChild("NightStand")
		return if Guide.insideMuseum() and stand ~= nil and stand:IsA("Model") then stand.PrimaryPart else findMySpawn()
	elseif stepId == "gift" then
		return findMyFirstPedestal()
	elseif stepId == "buy" then
		local conveyor = workspace:FindFirstChild("Conveyor")
		local start = conveyor and conveyor:FindFirstChild("ConveyorStart")
		return if start ~= nil and start:IsA("BasePart") then start else nil
	end
	-- Étape du vol : le mannequin, puis (une fois la relique portée) la porte de mon musée.
	if player:GetAttribute("TutorialCarry") == true then
		return findMySpawn()
	end
	return dummy
end

-- Nouveau joueur posé au bord du Gouffre par le serveur (Pit.Start) : la caméra se met derrière lui, face aux blocs.
local function lookAtPit()
	local center = player:GetAttribute("StartLook")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if typeof(center) ~= "Vector3" or root == nil or not root:IsA("BasePart") or camera == nil then
		return
	end
	local flat = Vector3.new(center.X - root.Position.X, 0, center.Z - root.Position.Z)
	if flat.Magnitude < 1 then
		return
	end
	local head = root.Position + Vector3.new(0, 2, 0)
	camera.CFrame = CFrame.lookAt(head - flat.Unit * 11 + Vector3.new(0, 7, 0), head)
end

function TutorialUI.start()
	local gui = new("ScreenGui", {
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Name = "TutorialGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	-- Bulle en haut, sous la zone des messages.
	local column = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromScale(0.62, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(390, math.huge) }, column)
	ScreenFlow.stack(column, 1) -- pile du haut (ScreenFlow) : les bandeaux (événement, Nuit des Voleurs, Tombeau) se rangent dessous
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, column)
	local bubble = new("Frame", {
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0,
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, bubble)
	BaseUI.brass(bubble, 2)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, bubble)
	local label = new("TextLabel", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
		RichText = true,
	}, bubble)

	-- CARTE DE BIENVENUE (étape « welcome ») : nom du jeu, but, trois points clés, bouton « C'est parti ! ». Centrée, mise à l'échelle de l'écran (mobile d'abord).
	local welcome = new("Frame", {
		Name = "Welcome",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(430, 348),
		BackgroundColor3 = COLOR_PANEL,
		Visible = false,
	}, gui)
	BaseUI.parchment(welcome)
	local welcomeScale = new("UIScale", {}, welcome)
	local function fitWelcome()
		local size = gui.AbsoluteSize
		welcomeScale.Scale = math.clamp(math.min(size.X * 0.9 / 430, size.Y * 0.86 / 348), 0.4, 2)
	end
	fitWelcome()
	welcome:GetPropertyChangedSignal("Visible"):Connect(function()
		player:SetAttribute("WelcomeShown", welcome.Visible) -- local : la barre d'inventaire attend (HotbarUI)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWelcome)
	local function welcomeLabel(y: number, h: number, props: { [string]: any })
		props.Position = UDim2.fromOffset(20, y)
		props.Size = UDim2.new(1, -40, 0, h)
		props.BackgroundTransparency = 1
		props.TextWrapped = true
		return new("TextLabel", props, welcome)
	end
	welcomeLabel(16, 52, {
		Font = Enum.Font.FredokaOne,
		TextSize = 40,
		TextColor3 = BaseUI.Colors.TEXT,
		Text = text("game.title"),
	})
	welcomeLabel(76, 26, {
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		TextColor3 = BaseUI.Colors.GOLD_LIGHT,
		Text = text("tutorial.welcome.hello"),
	})
	-- Trois points clés : une pastille ronde avec l'IMAGE (pièce, cloche, Rebirth) puis la phrase.
	local pointIcons = if Settings.Features.pit then { "chest", "amphora", "coin" } else { "coin", "bell", "rebirth" }
	local pointColors = { BaseUI.Colors.YELLOW, BaseUI.Colors.BORDEAUX, BaseUI.Colors.BORDEAUX_LIGHT }
	for index = 1, 3 do
		local y = 124 + (index - 1) * 58
		local disc = new("Frame", {
			Position = UDim2.fromOffset(22, y),
			Size = UDim2.fromOffset(44, 44),
			BackgroundColor3 = pointColors[index],
		}, welcome)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
		BaseUI.brass(disc, 1.5)
		BaseUI.icon(disc, pointIcons[index], {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.72, 0.72),
		})
		local point = welcomeLabel(y, 40, {
			Font = Enum.Font.FredokaOne,
			TextSize = 19,
			TextColor3 = COLOR_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = text((if Settings.Features.pit then "tutorial.welcome.pit." else "tutorial.welcome.") .. index),
		})
		point.Position = UDim2.fromOffset(72, y)
		point.Size = UDim2.new(1, -90, 0, 40)
	end
	local startButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(220, 46),
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		Text = text("tutorial.start"),
	}, welcome)
	BaseUI.skinButton(startButton, "vert")
	startButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.TutorialAction):FireServer("ack_welcome")
	end)

	-- MESSAGE « Bien joué ! » après une étape : une carte verte avec une petite explication, qui reste quelques secondes puis disparaît (ne bloque rien).
	local toast = new("Frame", {
		Name = "DoneToast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromScale(0.62, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = BaseUI.Colors.PARCH,
		BackgroundTransparency = 0,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, toast)
	new("UISizeConstraint", { MaxSize = Vector2.new(320, math.huge) }, toast)
	new("UIStroke", { Color = BaseUI.Colors.FOREST, Thickness = 3 }, toast)
	ScreenFlow.stack(toast, 0)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 7),
		PaddingBottom = UDim.new(0, 7),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, toast)
	local toastLabel = new("TextLabel", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 15,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
	}, toast)
	local toastToken = 0
	local holdUntil = 0 -- tant que le message « Bien joué » est affiché, l'étape suivante attend (jamais les deux en même temps)
	local refreshFn: (() -> ())? = nil
	-- Un moment de la file (ScreenFlow) : il attend la fin d'un écran déjà au centre (relique révélée, retour d'achat), puis l'étape suivante attend sa fin.
	local function showDone(textKey: string)
		toastToken += 1
		local token = toastToken
		holdUntil = math.huge -- l'étape suivante attend la fin du message, même s'il attend encore son tour
		ScreenFlow.show("tutorialDone", function(done)
			if token ~= toastToken then
				done()
				return
			end
			toastLabel.Text = text(textKey)
			toast.Visible = true
			local duration = math.max(3, 1.5 + #toastLabel.Text * 0.04) -- court : le temps de lire, pas plus
			task.delay(duration, function()
				if token == toastToken then
					toast.Visible = false
					holdUntil = 0
				end
				done()
				if refreshFn ~= nil then
					refreshFn() -- affiche l'étape suivante (ou la cache encore si un autre écran attend son tour)
				end
			end)
		end, { priority = ScreenFlow.Priority.tutorial })
	end

	-- « Compris » : termine une étape d'explication (visible seulement pour ces étapes).
	local ackButton = new("TextButton", {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(140, 34),
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		Text = text("tutorial.ok"),
		Visible = false,
	}, column)
	BaseUI.skinButton(ackButton, "vert")

	-- Étape du dépôt : un GROS bouton sous la consigne, le même geste que le bouton « Musée » du HUD (2026-12-31 : la moitié des joueurs
	-- trouvaient une Gangue et ne la rapportaient jamais). Entrer dans son musée vide le sac.
	local homeButton = new("TextButton", {
		Name = "TutorialHome",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(280, 56),
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		Text = text("workshop.goHome"),
		Visible = false,
	}, column)
	BaseUI.skinButton(homeButton, "vert")
	BaseUI.buttonIcon(homeButton, "museum", 38, -112)
	BaseUI.insetText(homeButton, 40)
	BaseUI.aura(homeButton, true)
	homeButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.GoHome):FireServer()
	end)

	-- « Passer » : petit, discret, seulement quand le joueur reste bloqué (Tutorial.SkipAfterSeconds). Avant, il était là tout de suite, sous la
	-- consigne : des joueurs passaient le dépôt, puis attendaient une relique qui ne venait pas.
	local skippedFlag = false -- vrai juste après « Passer l'étape » : pas de félicitation pour une étape sautée
	local skip = new("TextButton", {
		LayoutOrder = 3,
		Size = UDim2.fromOffset(100, 24),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0,
		Font = Enum.Font.FredokaOne,
		TextSize = 10,
		TextColor3 = COLOR_MUTED,
		Text = text("tutorial.skip"),
	}, column)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, skip)
	BaseUI.brass(skip, 1.5)
	skip.Activated:Connect(function()
		skippedFlag = true
		task.delay(1.5, function()
			skippedFlag = false
		end)
		Remotes.get(Remotes.Names.TutorialSkip):FireServer()
	end)

	-- Flèche : un seul indicateur réutilisé, posé sur la cible de l'étape.
	local arrow = new("BillboardGui", {
		Name = "TutorialArrow",
		Size = UDim2.fromOffset(60, 60),
		StudsOffset = Vector3.new(0, 6, 0),
		AlwaysOnTop = true,
		Enabled = false,
	}, gui)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = COLOR_GOLD,
		TextStrokeTransparency = 0.2,
		Text = "v",
	}, arrow)

	local currentStepId: string? = nil
	local currentStep: Tutorial.Step? = nil
	local lastIndex: number? = nil
	local shownStepId: string? = nil -- étape affichée, et depuis quand (bouton « Passer »)
	local shownAt = 0
	local atPit = false -- au bord du Gouffre : la consigne passe de « suis les flèches » à « creuse »
	local function refresh()
		local index = player:GetAttribute("TutorialStep")
		if type(index) == "number" then
			local previous = lastIndex
			if previous ~= nil and index > previous and not skippedFlag then
				local done = Tutorial.Steps[previous]
				if done ~= nil and done.doneKey ~= nil then
					showDone(done.doneKey)
				end
			end
			if previous == nil or index ~= previous then
				skippedFlag = false
			end
			lastIndex = index
		end
		local step = if type(index) == "number" then Tutorial.Steps[index] else nil
		if holdUntil > os.clock() then
			-- Message « Bien joué » en cours : on cache la bulle, le bouton et la flèche ; l'étape suivante s'affichera à la fin du message.
			currentStepId = nil
			currentStep = nil
			arrow.Adornee = nil
			arrow.Enabled = false
			column.Visible = false
			welcome.Visible = false
			ackButton.Visible = false
			gui.Enabled = true
			return
		end
		if step == nil then
			currentStepId = nil
			gui.Enabled = false
			arrow.Adornee = nil
			arrow.Enabled = false
			return
		end
		currentStepId = step.id
		currentStep = step
		if shownStepId ~= step.id then
			shownStepId = step.id
			shownAt = os.clock()
		end
		local riftHint = player:GetAttribute("TutorialRiftHint") -- message d'aide écrit par le serveur pendant la Faille d'entraînement
		local message = text(
			if step.id == "steal" and player:GetAttribute("TutorialCarry") == true
				then "tutorial.deliver"
				elseif step.id == "riftRun" and type(riftHint) == "string" then riftHint
				elseif step.id == "dig" and not atPit then "tutorial.dig.go"
				else Gamepad.textKey(step.textKey)
		)
		-- Pendant la Faille d'entraînement : la bulle descend en bas au centre (le haut porte la barre du gardien, la flèche « Vers le boss » et le temps) et « Passer » disparaît
		-- (on ne saute pas une étape en plein combat).
		local inRun = step.id == "riftRun" and type(riftHint) == "string"
		column:SetAttribute("FlowFree", inRun)
		if inRun then
			column.AnchorPoint = Vector2.new(0.5, 1)
			column.Position = UDim2.new(0.5, 0, 1, -64) -- au-dessus de la barre de vie
		else
			column.AnchorPoint = Vector2.new(0.5, 0) -- la pile du haut (ScreenFlow) le place
		end
		skip.Visible = not inRun and step.ack ~= true and os.clock() - shownAt >= Tutorial.SkipAfterSeconds
		homeButton.Visible = step.id == "deposit"
		-- Petit compteur au-dessus du texte : seulement les vraies actions du joueur (creuser 1/2, exposer 2/2).
		local position, total = 0, 0
		for at, each in Tutorial.Steps do
			if each.ack ~= true and each.completedBy ~= "gift" and each.id ~= "reveal" then -- « reveal » se finit toute seule
				total += 1
				if at <= (index :: number) then
					position += 1
				end
			end
		end
		label.Text = if step.ack == true or position == 0
			then message
			else `<font size="14" color="#FFD98A">{text("tutorial.progress", position, total)}</font>\n{message}`
		local isCard = step.card == true
		-- Un écran de la file (relique révélée, retour d'achat, bravo...) est à l'écran : la bulle attend sa fin (une chose à la fois).
		local waiting = ScreenFlow.isBusy()
		welcome.Visible = isCard and not waiting
		column.Visible = not isCard and not waiting -- la carte de bienvenue remplace la bulle
		ackButton.Visible = step.ack == true and not isCard
		gui.Enabled = true
	end
	local function refreshDummy()
		local position = player:GetAttribute("TutorialDummy")
		-- Le socle n'apparaît qu'avec l'étape du vol : pas pendant le message « Bien joué » de l'étape d'avant.
		if typeof(position) == "Vector3" and holdUntil <= os.clock() then
			if dummy == nil then
				createDummy(position)
			end
		else
			destroyDummy()
		end
	end
	local function acknowledge()
		local step = currentStep
		if step ~= nil and step.ack == true then
			Remotes.get(Remotes.Names.TutorialAction):FireServer(step.completedBy)
		end
	end
	ackButton.Activated:Connect(acknowledge)
	Gamepad.button("TutorialOk", ackButton, Controls.Pad.tutorialOk, acknowledge, "left", 30)
	-- Une fenêtre qui s'ouvre (plaque piétinée, Faille) valide l'étape « va voir cet écran » ; le serveur ne retient que les actions de la liste blanche et seulement si l'étape l'attend.
	BaseUI.onPanelOpened(function(name)
		local step = currentStep
		local action = "ui_" .. name
		if step ~= nil and step.completedBy == action then
			Remotes.get(Remotes.Names.TutorialAction):FireServer(action)
		end
	end)
	refreshFn = function()
		refresh()
		refreshDummy() -- à la fin du message, le socle apparaît avec l'étape du vol
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refresh)
	BaseUI.onPreferredInputChanged(refresh) -- le texte parle du doigt, du clic ou de la gâchette
	ScreenFlow.changed:Connect(refresh) -- la bulle revient quand la file d'écrans se vide
	player:GetAttributeChangedSignal("TutorialCarry"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialRiftHint"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDummy"):Connect(refreshDummy)
	refresh()
	refreshDummy()
	player:GetAttributeChangedSignal("StartLook"):Connect(function()
		-- Le personnage arrive un instant après l'attribut, puis Roblox remet parfois sa vue de départ (exactement 15° vers le bas, trop plate pour
		-- voir les blocs) : on la corrige pendant 3 s, sans jamais toucher à une vue que le joueur a tournée.
		task.wait(0.3)
		lookAtPit()
		for _ = 1, 27 do
			task.wait(0.1)
			local camera = workspace.CurrentCamera
			if camera ~= nil and math.abs(math.deg(math.asin(camera.CFrame.LookVector.Y)) + 15) < 0.05 then
				lookAtPit()
			end
		end
	end)
	lookAtPit()

	-- Chemin au sol : une file de CHEVRONS (">") qui avancent vers la cible de l'étape, comme sur un tapis roulant.
	-- Refait le 2026-12-20 (capture du propriétaire : « on doit voir la ligne qui guide ») : avant, barres très fines, dorées sur le parquet
	-- doré et transparentes à 70 % près du joueur, en ligne droite à travers les murs. Maintenant : chevrons épais et clairs, posés le long
	-- du chemin calculé par PathfindingService (ligne droite seulement si aucun chemin n'est trouvé). Pièces locales réutilisées.
	local guideStep: string? = nil -- tutoriel fini, premiers objectifs : où mène encore le chemin (Guide.pathStep)
	local CHEVRONS = 26
	local SPACING = 5 -- studs entre deux chevrons
	local SPEED = 6 -- studs par seconde
	local ARRIVED = 7 -- studs : arrivé, plus de chemin
	local ARRIVED_PIT = 34 -- le Gouffre : arrivé au bord (la cible est son centre)
	local chevronFolder = new("Folder", { Name = "TutorialPath" })
	local chevronParts: { { left: Part, right: Part } } = {}
	local function makeBar(): Part
		return new("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = COLOR_PATH,
			Size = Vector3.new(1, 0.12, 3.8),
			Transparency = 1,
		}, chevronFolder)
	end
	for index = 1, CHEVRONS do
		chevronParts[index] = { left = makeBar(), right = makeBar() }
	end
	local function hideChevrons()
		chevronFolder.Parent = nil
	end

	-- Le parquet de la Rotonde est fait de disques décoratifs (CanQuery = false, jusqu'à ~1,15 stud au-dessus de la Baseplate) que les
	-- rayons et le chemin ignorent : sans correction, les chevrons passaient DESSOUS (invisibles, vu en Play le 2026-12-20).
	local decorTop, decorRadius = -math.huge, 0
	local rotunda = workspace:FindFirstChild("Rotunda")
	local rotundaFloor = rotunda and rotunda:FindFirstChild("Floor")
	if rotundaFloor ~= nil then
		for _, part in rotundaFloor:GetDescendants() do
			if part:IsA("BasePart") then
				local cf, size = part.CFrame, part.Size
				local top = part.Position.Y
					+ math.abs(cf.UpVector.Y) * size.Y / 2
					+ math.abs(cf.RightVector.Y) * size.X / 2
					+ math.abs(cf.LookVector.Y) * size.Z / 2
				decorTop = math.max(decorTop, top)
				decorRadius = math.max(decorRadius, part.Position.Magnitude + math.max(size.X, size.Y, size.Z) / 2)
			end
		end
	end
	local function floorY(point: Vector3): number
		if Vector3.new(point.X, 0, point.Z).Magnitude <= decorRadius then
			return math.max(point.Y, decorTop)
		end
		return point.Y
	end

	-- Chemin : recalculé toutes les secondes (ou quand la cible change), dans une tâche à part (ComputeAsync attend).
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local waypoints: { Vector3 } = {}
	local pathTarget: BasePart? = nil
	local computing = false
	local lastComputeAt = -math.huge
	local function computePath(root: BasePart, target: BasePart)
		computing = true
		lastComputeAt = os.clock()
		task.spawn(function()
			local ok = pcall(function()
				path:ComputeAsync(root.Position, target.Position)
			end)
			local points: { Vector3 } = {}
			if ok and path.Status == Enum.PathStatus.Success then
				for _, waypoint in path:GetWaypoints() do
					table.insert(points, waypoint.Position)
				end
			end
			waypoints = points
			pathTarget = target
			computing = false
		end)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local filterCharacter: Instance? = nil
	local filterDummy: Instance? = nil
	local lastGroundAt = -math.huge
	local cachedGroundY = 0
	RunService.Heartbeat:Connect(function()
		local target = arrow.Adornee
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			(currentStepId == nil and guideStep == nil)
			or target == nil
			or not target:IsA("BasePart")
			or root == nil
			or not root:IsA("BasePart")
		then
			hideChevrons()
			return
		end
		if filterCharacter ~= character or filterDummy ~= dummy then
			filterCharacter, filterDummy = character, dummy
			rayParams.FilterDescendantsInstances = { character :: Instance, chevronFolder, dummy :: any }
		end
		local clockNow = os.clock()
		if clockNow - lastGroundAt >= 0.1 then
			lastGroundAt = clockNow
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rayParams)
			cachedGroundY = if hit then hit.Position.Y else root.Position.Y - 3
		end
		if not computing and (pathTarget ~= target or clockNow - lastComputeAt >= 1) then
			computePath(root, target)
		end

		-- Ligne brisée : le joueur, puis les points du chemin encore devant lui (ou la cible en ligne droite).
		local here = Vector3.new(root.Position.X, cachedGroundY, root.Position.Z)
		local line: { Vector3 } = { here }
		if pathTarget == target and #waypoints >= 2 then
			-- Le point du chemin le plus proche du joueur : on repart du suivant.
			local nearest, best = 1, math.huge
			for index, point in waypoints do
				local d = (Vector3.new(point.X, 0, point.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude
				if d < best then
					nearest, best = index, d
				end
			end
			for index = nearest + 1, #waypoints do
				table.insert(line, waypoints[index])
			end
		end
		if #line == 1 then
			table.insert(line, Vector3.new(target.Position.X, cachedGroundY, target.Position.Z))
		end
		-- Longueur restante jusqu'à la CIBLE (pas jusqu'au dernier point du chemin, qui peut s'arrêter avant).
		local flat = Vector3.new(target.Position.X - here.X, 0, target.Position.Z - here.Z).Magnitude
		if flat < (if target.Name == "PitOrigin" then ARRIVED_PIT else ARRIVED) then
			hideChevrons()
			return
		end
		local total = 0
		for index = 2, #line do
			total += (line[index] - line[index - 1]).Magnitude
		end

		-- Le Gouffre : la ligne s'arrête au bord (sa cible est le centre, sous les blocs).
		if target.Name == "PitOrigin" then
			total -= ARRIVED_PIT - 6
		end
		local scroll = (clockNow * SPEED) % SPACING
		chevronFolder.Parent = workspace
		local segment, segmentStart = 2, 0
		for index, pair in chevronParts do
			local distance = 2.5 + (index - 1) * SPACING + scroll -- distance le long du chemin depuis le joueur
			while segment <= #line and segmentStart + (line[segment] - line[segment - 1]).Magnitude < distance do
				segmentStart += (line[segment] - line[segment - 1]).Magnitude
				segment += 1
			end
			if segment > #line or distance > total - 2 then
				pair.left.Transparency = 1
				pair.right.Transparency = 1
				continue
			end
			local a, b = line[segment - 1], line[segment]
			local along = b - a
			local flatAlong = Vector3.new(along.X, 0, along.Z)
			if flatAlong.Magnitude < 0.05 then
				pair.left.Transparency = 1
				pair.right.Transparency = 1
				continue
			end
			local point = a + along.Unit * (distance - segmentStart)
			local center = Vector3.new(point.X, floorY(point) + 0.2, point.Z)
			local yaw = CFrame.lookAt(Vector3.zero, flatAlong.Unit)
			-- Bien visible près du joueur, s'estompe seulement au bout de la file et à l'arrivée.
			local fade = math.clamp(math.min((CHEVRONS * SPACING - distance) / 14, (total - distance) / 6), 0, 1)
			local transparency = 0.05 + 0.95 * (1 - fade)
			pair.left.CFrame = CFrame.new(center)
				* yaw.Rotation
				* CFrame.new(-1.2, 0, 1.4)
				* CFrame.Angles(0, math.rad(-40), 0)
			pair.right.CFrame = CFrame.new(center)
				* yaw.Rotation
				* CFrame.new(1.2, 0, 1.4)
				* CFrame.Angles(0, math.rad(40), 0)
			pair.left.Transparency = transparency
			pair.right.Transparency = transparency
		end
	end)

	-- Astuces contextuelles : après les étapes forcées, une à la fois, une seule fois par compte (le serveur retient les vues).
	local hintGui = new("ScreenGui", {
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Name = "TutorialHints",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	local hintBubble = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromScale(0.62, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0,
		Visible = false,
	}, hintGui)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, hintBubble)
	new("UIStroke", { Color = BaseUI.Colors.BRASS, Thickness = 2 }, hintBubble)
	new("UISizeConstraint", { MaxSize = Vector2.new(330, math.huge) }, hintBubble)
	ScreenFlow.stack(hintBubble, 0)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, hintBubble)
	local hintLabel = new("TextLabel", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 15,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
	}, hintBubble)

	local seen = readSeen()
	local activeHint: string? = nil
	local function showHint(id: string, textKey: string)
		activeHint = id
		-- Un moment de la file (ScreenFlow) : l'astuce attend qu'aucun autre écran ne soit affiché.
		ScreenFlow.show("hint", function(done)
			-- À la manette, l'astuce nomme la bonne touche (clé « .pad ») quand elle existe.
			local message = text(Gamepad.textKey(textKey))
			hintLabel.Text = message
			hintBubble.Visible = true
			-- Durée d'affichage : 6 s au moins, +0,05 s par lettre, 11 s au plus (avant : 8 à 20 s, trop long). On peut aussi TOUCHER l'astuce pour la fermer tout de suite.
			local duration = math.clamp(3 + #message * 0.05, 6, 11)
			local closed = false
			local function close()
				if closed then
					return
				end
				closed = true
				hintBubble.Visible = false
				done()
				seen[id] = true
				Remotes.get(Remotes.Names.TutorialHintSeen):FireServer(id)
				task.delay(2, function() -- pause avant l'astuce suivante (avant : 4 s)
					activeHint = nil
				end)
			end
			hintBubble.Active = true
			local connection: RBXScriptConnection
			connection = hintBubble.InputBegan:Connect(function(input: InputObject)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					connection:Disconnect()
					close()
				end
			end)
			task.delay(duration, function()
				connection:Disconnect()
				close()
			end)
		end, { priority = ScreenFlow.Priority.hint })
	end
	player:GetAttributeChangedSignal("TutorialSeen"):Connect(function()
		seen = readSeen()
	end)
	local hintElapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		hintElapsed += dt
		if hintElapsed < 1 then
			return
		end
		hintElapsed = 0
		local step = player:GetAttribute("TutorialStep")
		if activeHint ~= nil or type(step) ~= "number" or step <= #Tutorial.Steps then
			return -- jamais pendant les étapes forcées, ni deux astuces en même temps
		end
		if player:GetAttribute("ExpeditionState") ~= nil then
			return -- pas d'astuce du musée pendant une Fouille
		end
		-- Une astuce « calme » n'interrompt pas les premiers objectifs (GoalUI).
		local goalStep = player:GetAttribute("GoalStep")
		local goalsBusy = type(goalStep) ~= "number" or goalStep <= #Goals.List
		for _, hint in Tutorial.Hints do
			local check = TRIGGERS[hint.trigger]
			if hint.calm and goalsBusy then
				continue
			end
			if not seen[hint.id] and check ~= nil and check() then
				showHint(hint.id, hint.textKey)
				return
			end
		end
	end)

	-- La cible peut apparaître après l'étape (musée assigné, tapis chargé) : on la cherche à chaque pas, à faible fréquence.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.3 then
			return
		end
		elapsed = 0
		guideStep = if currentStepId == nil then Guide.pathStep() else nil
		local stepId = currentStepId or guideStep
		if stepId == nil then
			if arrow.Enabled then
				arrow.Adornee = nil
				arrow.Enabled = false
			end
			return
		end
		local target = findTarget(stepId)
		if stepId == "dig" and target ~= nil then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root ~= nil and root:IsA("BasePart") then
				local offset = root.Position - target.Position
				local near = Vector3.new(offset.X, 0, offset.Z).Magnitude < ARRIVED_PIT + (if atPit then 12 else 6)
				if near ~= atPit then
					atPit = near
					refresh()
				end
			end
		end
		local step = currentStep
		if
			not skip.Visible
			and column.Visible
			and step ~= nil
			and step.ack ~= true
			and step.id ~= "riftRun"
			and os.clock() - shownAt >= Tutorial.SkipAfterSeconds
		then
			refresh()
		end
		if arrow.Adornee ~= target then
			arrow.Adornee = target
		end
		arrow.Enabled = target ~= nil and stepId ~= "night" -- le socle a déjà son panneau
		arrow.StudsOffset = Vector3.new(0, 6 + math.sin(os.clock() * 4) * 0.8, 0)
	end)
end

return TutorialUI
