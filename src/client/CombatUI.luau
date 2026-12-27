--!strict

-- Interface de combat des Fouilles, mobile d'abord (maquette validée le 2026-12-27) : barre de vie rouge en bas au centre, vie du boss tout en haut, gros
-- boutons POUVOIR et ESQUIVE à droite (au-dessus du bouton de saut, loin du joystick) habillés selon la Fouille (Config/DigLooks), message quand on est KO.
-- Tout vient des attributs écrits par le serveur (Health, MaxHealth, Downed, ReviveProgress) ; le client n'envoie que deux intentions sans argument
-- (CombatPower, CombatDodge) que le serveur contrôle (délais, état, portée). Les secondes de recharge sont une estimation d'AFFICHAGE : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local DigKit = require(script.Parent.DigKit)
local EgyptUI = require(script.Parent.EgyptUI)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = EgyptUI.Colors
local K = BaseUI.Colors -- couleurs du kit (audit de style 2026-12-20) : même nuit, même contour que les autres écrans
local COLOR_HEALTH = Color3.fromRGB(70, 190, 100)
local PRESS_DEBOUNCE = 0.15

local CombatUI = {}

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

-- Bouton de combat : un « vrai objet » (sceau de cire rond, ou pierre taillée en Égypte) avec son icône et son nom. Pendant la recharge, un voile gris FIXE le
-- couvre avec les secondes restantes (demande du propriétaire, 2026-12-23 : un voile qui s'éclaircit se lisait comme une charge).
local function makeButton(
	parent: Instance,
	name: string,
	label: string,
	iconOf: () -> string,
	size: number
): (TextButton, (number) -> ())
	local button = new("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
	}, parent)
	local corner = new("UICorner", {}, button)
	local rim = new("UIStroke", { Thickness = 6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local gradient = new("UIGradient", { Rotation = 90 }, button)
	local icon = new("ImageLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromScale(0.78, 0.78),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
	}, button)
	local veil = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(24, 22, 34),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 20,
		Active = false,
		Visible = false,
		Name = "Cooldown",
	}, button)
	local veilCorner = new("UICorner", {}, veil)
	local _, nameStroke = DigKit.text(button, {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.fromOffset(size + 30, 22),
		TextSize = 20,
		Text = label,
		ZIndex = 22,
	})
	local count = new("TextLabel", {
		Name = "Seconds",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = math.floor(size * 0.46),
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
		ZIndex = 21,
	}, veil)
	new("UIStroke", { Color = Color3.fromRGB(20, 14, 34), Thickness = 3 }, count)
	DigKit.onLook(function()
		local look = DigKit.look()
		corner.CornerRadius = UDim.new(look.buttonRadius, 0)
		veilCorner.CornerRadius = corner.CornerRadius
		rim.Color = look.buttonRim
		gradient.Color = ColorSequence.new(look.buttonTop, look.buttonBottom)
		nameStroke.Color = look.outline
		icon.Image = Icons.get(iconOf())
	end)
	BaseUI.juice(button)
	local shown = 0
	-- Secondes restantes : 0 = prêt, le bouton redevient net d'un coup.
	return button,
		function(remaining: number)
			local seconds = math.max(0, math.ceil(remaining))
			if seconds == shown then
				return -- rien à écrire dans la plupart des images
			end
			shown = seconds
			veil.Visible = seconds > 0
			count.Text = tostring(seconds)
		end
end

function CombatUI.start()
	local gui = new("ScreenGui", {
		Name = "CombatGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	EgyptUI.registerGui(gui)
	local stage, stageScale = DigKit.stage(gui)
	-- Ta vie : barre rouge toute simple, en bas au centre (entre le joystick et le saut).
	local bar = DigKit.bar(stage, {
		Name = "Life",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(340, 28),
	}, DigKit.RED)
	local healthLabel, healthStroke =
		DigKit.text(bar.frame, { Size = UDim2.fromScale(1, 1), TextSize = 19, ZIndex = 3 })

	-- Vie du boss, tout en haut (visible seulement pendant son combat) : son nom, une barre violette, son portrait à gauche.
	local bossHolder = new("Frame", {
		Name = "Boss",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(380, 62),
		BackgroundTransparency = 1,
		Visible = false,
	}, stage)
	local bossName, bossStroke =
		DigKit.text(bossHolder, { Size = UDim2.new(1, 0, 0, 32), TextSize = 27, Text = text("combat.boss.anubis") })
	local bossBar = DigKit.bar(bossHolder, {
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 0, 18),
	}, DigKit.PURPLE)
	local bossIcon = new("ImageLabel", {
		Name = "Portrait",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(6, -4),
		Size = UDim2.fromOffset(74, 74),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 4,
	}, bossHolder)
	DigKit.onLook(function()
		local look = DigKit.look()
		for _, stroke in { bar.stroke, healthStroke, bossStroke, bossBar.stroke } do
			stroke.Color = look.outline
		end
		bossIcon.Image = Icons.get(look.boss)
	end)

	-- Message de KO + progression de réanimation.
	local downedLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 86), -- sous la barre du boss
		Size = UDim2.fromOffset(400, 60),
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.FredokaOne,
		TextSize = 20,
		TextColor3 = K.SEPIA,
		TextWrapped = true,
		Text = text("combat.downed"),
		Visible = false,
	}, stage)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, downedLabel)
	new("UIStroke", { Color = C.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, downedLabel)
	local reviveFill = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(0, 5),
		BackgroundColor3 = COLOR_HEALTH,
		BorderSizePixel = 0,
	}, downedLabel)

	-- Boutons : pouvoir (grand) et esquive, côté droit, au-dessus de la zone du bouton de saut.
	local powerButton, showPowerWait = makeButton(stage, "PowerButton", text("combat.power"), function()
		return DigKit.look().power
	end, 116)
	local dodgeButton, showDodgeWait = makeButton(stage, "DodgeButton", text("combat.dodge"), function()
		return DigKit.look().dodge
	end, 94)
	-- Le bouton de saut de Roblox est bien plus gros sur tablette (petit côté de l'écran > 500 px) : les nôtres montent au-dessus.
	local function placeButtons()
		local size = gui.AbsoluteSize
		local bigJump = UserInputService.PreferredInput == Enum.PreferredInput.Touch and math.min(size.X, size.Y) > 500
		local jumpTop = if bigJump then 210 / stageScale() + 30 else 140
		local jumpSide = if bigJump then 170 / stageScale() + 30 else 170
		powerButton.Position = UDim2.new(1, -40, 1, -jumpTop)
		dodgeButton.Position = UDim2.new(1, -jumpSide, 1, -56)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeButtons)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(placeButtons)
	placeButtons()

	local powerReadyAt, dodgeReadyAt = 0, 0
	local lastPress = -math.huge
	local function press(remoteName: string, cooldown: number, readyAt: number, setReady: (number) -> ())
		local clock = os.clock()
		if clock < readyAt or clock - lastPress < PRESS_DEBOUNCE then
			return -- pas prêt : appuyer ne relance pas le compte à rebours
		end
		lastPress = clock
		setReady(clock + cooldown) -- estimation d'affichage ; le serveur refuse si le délai n'est pas écoulé
		Remotes.get(remoteName):FireServer()
	end
	local function usePower()
		press(Remotes.Names.CombatPower, Combat.Powers[1].cooldown, powerReadyAt, function(readyAt)
			powerReadyAt = readyAt
		end)
	end
	local function useDodge()
		press(Remotes.Names.CombatDodge, Combat.Player.dodgeCooldown, dodgeReadyAt, function(readyAt)
			dodgeReadyAt = readyAt
		end)
	end
	powerButton.Activated:Connect(usePower)
	dodgeButton.Activated:Connect(useDodge)
	Gamepad.button("Power", powerButton, Controls.Pad.power, usePower, "corner", 40)
	Gamepad.button("Dodge", dodgeButton, Controls.Pad.dodge, useDodge, "corner", 36)

	-- Élan de l'esquive : accordé par le serveur (direction, distance, durée), joué ICI à chaque image pour rester fluide et sans délai. Chaque image, on règle la
	-- vitesse pour rejoindre la position visée (démarrage vif, freinage doux) : la distance accordée est atteinte malgré le frottement ; les murs arrêtent le
	-- personnage par la physique. Le serveur vérifie le déplacement à la fin et ramène le joueur s'il a triché sur la distance.
	local dashConnection: RBXScriptConnection? = nil
	Remotes.get(Remotes.Names.DodgeStart).OnClientEvent:Connect(function()
		BaseUI.play("hit") -- élan de l'esquive
	end)
	Remotes.get(Remotes.Names.DodgeStart).OnClientEvent
		:Connect(function(dirX: any, dirZ: any, distance: any, duration: any)
			-- Valeurs numériques FINIES seulement (NaN ou infini ne doivent jamais projeter le personnage).
			local function finite(value: any): boolean
				return type(value) == "number" and value == value and math.abs(value) < 1e6
			end
			if not (finite(dirX) and finite(dirZ) and finite(distance) and finite(duration)) then
				return
			end
			local character = player.Character
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			local direction = Vector3.new(dirX, 0, dirZ)
			if root == nil or not root:IsA("BasePart") or direction.Magnitude < 0.001 or not (duration > 0.05) then
				return
			end
			direction = direction.Unit
			distance = math.clamp(distance, 0, 40)
			duration = math.clamp(duration, 0.05, 0.6)
			if dashConnection ~= nil then
				dashConnection:Disconnect()
			end
			local startedAt = os.clock()
			local startPosition = root.Position
			local connection: RBXScriptConnection
			connection = RunService.Heartbeat:Connect(function(dt)
				local elapsed = os.clock() - startedAt
				if elapsed >= duration or root.Parent == nil then
					connection:Disconnect()
					if dashConnection == connection then
						dashConnection = nil
					end
					return
				end
				local fraction = elapsed / duration
				local wanted = startPosition + direction * (distance * (1 - (1 - fraction) * (1 - fraction)))
				local gap = (wanted - root.Position) * Vector3.new(1, 0, 1)
				local velocity = root.AssemblyLinearVelocity
				-- Arrêt si le personnage a été déplacé de force pendant l'élan (écart énorme), vitesse bornée sinon.
				if gap.Magnitude > distance + 4 then
					connection:Disconnect()
					if dashConnection == connection then
						dashConnection = nil
					end
					return
				end
				local horizontal = gap / math.max(dt, 1 / 120)
				local ceiling = 3 * distance / duration
				if horizontal.Magnitude > ceiling then
					horizontal = horizontal.Unit * ceiling
				end
				root.AssemblyLinearVelocity = Vector3.new(horizontal.X, velocity.Y, horizontal.Z)
			end)
			dashConnection = connection
		end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			usePower()
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			useDodge()
		end
	end)

	local function refresh()
		local health, maxHealth = player:GetAttribute("Health"), player:GetAttribute("MaxHealth")
		local active = type(health) == "number" and type(maxHealth) == "number" and maxHealth > 0
		gui.Enabled = active
		if not active then
			return
		end
		local fraction = math.clamp((health :: number) / (maxHealth :: number), 0, 1)
		bar.set(fraction)
		healthLabel.Text = `{math.ceil(health :: number)} / {maxHealth}`
		local downed = player:GetAttribute("Downed") == true
		downedLabel.Visible = downed
		powerButton.Visible = not downed
		dodgeButton.Visible = not downed
		local boss = player:GetAttribute("ExpeditionBossHealth")
		bossHolder.Visible = type(boss) == "number"
		local bossId = player:GetAttribute("ExpeditionBossId")
		local bossDef = if type(bossId) == "string" then Combat.Bosses[bossId] else nil
		if bossDef ~= nil then
			bossName.Text = text(bossDef.nameKey)
		end
		if type(boss) == "number" then
			bossBar.set(boss)
		end
		local revive = player:GetAttribute("ReviveProgress")
		reviveFill.Size = UDim2.new(if type(revive) == "number" then revive else 0, 0, 0, 5)
	end
	for _, name in { "Health", "MaxHealth", "Downed", "ReviveProgress", "ExpeditionBossHealth", "ExpeditionBossId" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- Voiles de recharge (affichage).
	RunService.Heartbeat:Connect(function()
		if not gui.Enabled then
			return
		end
		local now = os.clock()
		showPowerWait(powerReadyAt - now)
		showDodgeWait(dodgeReadyAt - now)
	end)
end

return CombatUI
