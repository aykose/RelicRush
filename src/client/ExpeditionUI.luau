--!strict

-- Départ en expédition par le PORTAIL (la « faille » de la plaza, Workspace.Portal) : l'invite du portail ouvre le panneau de départ, une carte modale du thème égyptien
-- (solo, file anonyme, quitter la file, caisses), avec l'état (gratuite du jour, délai avant la prochaine expédition, tickets) ; pendant l'expédition, salles et temps restant
-- s'affichent en haut. Si le portail
-- n'existe pas dans la place, un bouton provisoire prend le relais. Tout vient d'attributs écrits par le serveur ; le client n'envoie que ExpeditionJoin(mode) et
-- ExpeditionLeave, que le serveur contrôle (droit, délai, ticket). Les chiffres affichés sont une estimation : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CrateUI = require(script.Parent.CrateUI)
local EgyptUI = require(script.Parent.EgyptUI)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = EgyptUI.Colors
local CLOSE_DISTANCE = 32 -- le panneau se ferme si on s'éloigne du portail
local FALLBACK_AFTER = 8 -- secondes d'attente du portail avant d'afficher le bouton provisoire

local ExpeditionUI = {}
local openHandler: () -> () = function() end -- remplacé par start()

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

-- Ouvre le panneau de départ (appelé par l'invite du portail ; utile aussi aux tests et à de futurs raccourcis).
function ExpeditionUI.open()
	openHandler()
end

function ExpeditionUI.start()
	local gui = new("ScreenGui", {
		Name = "ExpeditionGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	-- Panneau de départ : une carte modale égyptienne CRÉÉE à l'ouverture et détruite à la fermeture (rien ne reste à l'écran). De gros boutons empilés, lisibles à un pouce :
	-- [Solo] [File] côte à côte tant qu'on est libre, [Quitter la file] quand on attend, puis [Caisses] et [Fermer]. Les rafraîchissements (statut, boutons visibles) sont faits
	-- par la boucle plus bas ; le client n'envoie que ExpeditionJoin(mode) et ExpeditionLeave, que le serveur contrôle.
	local panelGui: ScreenGui? = nil
	local statusLabel: TextLabel? = nil
	local startRow: Frame? = nil
	local leaveRow: Frame? = nil

	local function closePanel()
		if panelGui ~= nil then
			panelGui:Destroy()
			panelGui = nil
			statusLabel, startRow, leaveRow = nil, nil, nil
		end
	end

	local function openPanel()
		if panelGui ~= nil then
			return
		end
		local modal, card = EgyptUI.modal("ExpeditionPanelGui", player:WaitForChild("PlayerGui"), {
			width = 380,
			height = 330,
			accent = C.GOLD,
			accentLight = C.GOLD_LIGHT,
			title = text("expedition.title"),
		}, 0.08)
		panelGui = modal
		local content = new("Frame", {
			Name = "Content",
			Position = UDim2.fromOffset(22, 86),
			Size = UDim2.new(1, -44, 1, -86 - 22),
			BackgroundTransparency = 1,
		}, card)
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, content)

		local order = 0
		local function row(height: number): Frame
			order += 1
			local r = new(
				"Frame",
				{ LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 },
				content
			)
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}, r)
			return r
		end

		order += 1
		statusLabel = new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextSize = 17,
			TextColor3 = C.SAND,
			TextWrapped = true,
		}, content)

		local start = row(56)
		startRow = start
		EgyptUI.button(start, text("expedition.solo"), true, 1, 0.5).Activated:Connect(function()
			Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("solo")
		end)
		EgyptUI.button(start, text("expedition.queue"), false, 2, 0.5).Activated:Connect(function()
			Remotes.get(Remotes.Names.ExpeditionJoin):FireServer("queue")
		end)
		local leave = row(56)
		leaveRow = leave
		EgyptUI.button(leave, text("expedition.leave"), false, 1, 1).Activated:Connect(function()
			Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
		end)
		EgyptUI.button(row(50), text("expedition.crates"), false, 1, 1).Activated:Connect(function()
			closePanel()
			CrateUI.open()
		end)
		EgyptUI.button(row(44), text("ui.close"), false, 1, 1).Activated:Connect(closePanel)
	end

	openHandler = openPanel

	-- Le portail : son invite ouvre le panneau. Attente limitée ; sans portail dans la place, un bouton provisoire sous le HUD le remplace.
	local portalPosition: Vector3? = nil
	task.spawn(function()
		local portal = workspace:WaitForChild("Portal", FALLBACK_AFTER)
		local rift = portal and portal:WaitForChild("Rift", FALLBACK_AFTER)
		local prompt = rift and rift:WaitForChild("RiftPrompt", FALLBACK_AFTER)
		if prompt ~= nil and prompt:IsA("ProximityPrompt") and rift ~= nil and rift:IsA("BasePart") then
			prompt.ActionText = text("expedition.portal")
			prompt.ObjectText = text("expedition.title")
			portalPosition = rift.Position
			prompt.Triggered:Connect(openPanel)
		else
			local fallback = new("TextButton", {
				Position = UDim2.fromOffset(16, 104),
				Size = UDim2.fromOffset(130, 48),
				BackgroundColor3 = C.NIGHT,
				BackgroundTransparency = 0.1,
				Font = Enum.Font.GothamBold,
				TextSize = 20,
				TextColor3 = C.GOLD_LIGHT,
				Text = text("expedition.title"),
			}, gui)
			new("UICorner", { CornerRadius = UDim.new(0, 12) }, fallback)
			new("UIStroke", { Color = C.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, fallback)
			fallback.Activated:Connect(openPanel)
		end
	end)

	-- Pendant l'expédition : salle et temps restant, en haut à droite (la barre de santé est au centre).
	local runLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12), -- ancré au bord droit : ne sort jamais de l'écran
		Size = UDim2.fromOffset(176, 26),
		BackgroundColor3 = EgyptUI.Colors.NIGHT,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = EgyptUI.Colors.SAND,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, runLabel)
	new(
		"UIStroke",
		{ Color = EgyptUI.Colors.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		runLabel
	)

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
			closePanel()
		end
		if startRow ~= nil then
			startRow.Visible = state == nil
		end
		if leaveRow ~= nil then
			leaveRow.Visible = state == "queued"
		end

		-- Trop loin du portail : le panneau se ferme tout seul.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if panelGui ~= nil and portalPosition ~= nil and root ~= nil and root:IsA("BasePart") then
			if (root.Position - portalPosition).Magnitude > CLOSE_DISTANCE then
				closePanel()
			end
		end

		local statusText = ""
		if state == "queued" then
			local since = player:GetAttribute("ExpeditionQueuedAt")
			statusText = text(
				"expedition.searching",
				clock(if type(since) == "number" then workspace:GetServerTimeNow() - since else 0)
			)
		else
			local digs: ExpeditionRules.Digs = {
				freeDay = number("ExpeditionFreeDay"),
				cooldownUntil = number("ExpeditionCooldownUntil"),
				tickets = number("ExpeditionTickets"),
				reserved = false,
			}
			local check = ExpeditionRules.check(digs, os.time())
			statusText = if check.kind == "free"
				then text("expedition.freeReady")
				elseif check.kind == "ready" then text("expedition.ready")
				elseif check.kind == "ticket" then text(
					"expedition.waitOrTicket",
					clock(check.waitSeconds),
					digs.tickets
				)
				else text("expedition.wait", clock(check.waitSeconds))
		end

		if statusLabel ~= nil then
			statusLabel.Text = statusText
		end

		runLabel.Visible = inRun
		if inRun then
			local endsAt = player:GetAttribute("ExpeditionEndsAt")
			local boss = player:GetAttribute("ExpeditionBossHealth")
			local remaining = clock(if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0)
			runLabel.Text = if type(boss) == "number"
				then text("expedition.bossProgress", remaining)
				else text("expedition.progress", number("ExpeditionWave"), number("ExpeditionWaves"), remaining)
		end
	end)
end

return ExpeditionUI
