--!strict

-- Interface de combat des Fouilles, mobile d'abord : barre de santé en haut, gros bouton POUVOIR et bouton ESQUIVE à droite (au-dessus du bouton de
-- saut, loin du joystick), message quand on est KO. Tout vient des attributs écrits par le serveur (Health, MaxHealth, Downed, ReviveProgress) ; le
-- client n'envoie que deux intentions sans argument (CombatPower, CombatDodge) que le serveur contrôle (délais, état, portée). Les barres de
-- recharge sont une estimation d'AFFICHAGE : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_PANEL = Color3.fromRGB(24, 26, 34)
local COLOR_TEXT = Color3.fromRGB(245, 245, 250)
local COLOR_HEALTH = Color3.fromRGB(70, 190, 100)
local COLOR_LOW = Color3.fromRGB(220, 80, 70)
local COLOR_POWER = Color3.fromRGB(240, 190, 70)
local COLOR_DODGE = Color3.fromRGB(90, 160, 235)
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

-- Un bouton rond avec une jauge de recharge (un voile qui se vide).
local function makeButton(
	parent: Instance,
	name: string,
	label: string,
	color: Color3,
	size: number,
	position: UDim2
): (TextButton, Frame)
	local button = new("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 1),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBlack,
		TextSize = if size >= 96 then 22 else 18,
		TextColor3 = COLOR_TEXT,
		Text = label,
		ClipsDescendants = true,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, button)
	new("UIStroke", { Color = COLOR_TEXT, Thickness = 2, Transparency = 0.4 }, button)
	-- Voile de recharge : un disque (coins arrondis comme le bouton) dont l'opacité décroît jusqu'à la fin de la recharge (un rectangle débordait du rond).
	local veil = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, button)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, veil)
	return button, veil
end

function CombatUI.start()
	local gui = new("ScreenGui", {
		Name = "CombatGui",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	-- Barre de santé, en haut au centre.
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(280, 26),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, bar)
	local fill = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLOR_HEALTH,
		BorderSizePixel = 0,
	}, bar)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, fill)
	local healthLabel = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = COLOR_TEXT,
		ZIndex = 3,
	}, bar)

	-- Barre de vie du boss, sous celle du joueur (visible seulement pendant le combat de boss).
	local bossBar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(340, 22),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, bossBar)
	local bossFill = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLOR_LOW,
		BorderSizePixel = 0,
	}, bossBar)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, bossFill)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 15,
		TextColor3 = COLOR_TEXT,
		Text = text("combat.boss.anubis"),
		ZIndex = 3,
	}, bossBar)

	-- Message de KO + progression de réanimation.
	local downedLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 48),
		Size = UDim2.fromOffset(360, 56),
		BackgroundColor3 = COLOR_PANEL,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = COLOR_TEXT,
		TextWrapped = true,
		Text = text("combat.downed"),
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, downedLabel)
	local reviveFill = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(0, 5),
		BackgroundColor3 = COLOR_HEALTH,
		BorderSizePixel = 0,
	}, downedLabel)

	-- Boutons : pouvoir (grand) et esquive, côté droit, au-dessus de la zone du bouton de saut.
	local powerButton, powerVeil =
		makeButton(gui, "PowerButton", text("combat.power"), COLOR_POWER, 104, UDim2.new(1, -24, 1, -190))
	local dodgeButton, dodgeVeil =
		makeButton(gui, "DodgeButton", text("combat.dodge"), COLOR_DODGE, 84, UDim2.new(1, -140, 1, -150))

	local powerReadyAt, dodgeReadyAt = 0, 0
	local lastPress = -math.huge
	local function press(remoteName: string, cooldown: number, setReady: (number) -> ())
		local clock = os.clock()
		if clock - lastPress < PRESS_DEBOUNCE then
			return
		end
		lastPress = clock
		setReady(clock + cooldown) -- estimation d'affichage ; le serveur refuse si le délai n'est pas écoulé
		Remotes.get(remoteName):FireServer()
	end
	local function usePower()
		press(Remotes.Names.CombatPower, Combat.Powers[1].cooldown, function(readyAt)
			powerReadyAt = readyAt
		end)
	end
	local function useDodge()
		press(Remotes.Names.CombatDodge, Combat.Player.dodgeCooldown, function(readyAt)
			dodgeReadyAt = readyAt
		end)
	end
	powerButton.Activated:Connect(usePower)
	dodgeButton.Activated:Connect(useDodge)

	-- Élan de l'esquive : accordé par le serveur (direction, distance, durée), joué ICI à chaque image pour rester fluide et sans délai. Chaque image, on règle la
	-- vitesse pour rejoindre la position visée (démarrage vif, freinage doux) : la distance accordée est atteinte malgré le frottement ; les murs arrêtent le
	-- personnage par la physique. Le serveur vérifie le déplacement à la fin et ramène le joueur s'il a triché sur la distance.
	local dashConnection: RBXScriptConnection? = nil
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
		fill.Size = UDim2.fromScale(fraction, 1)
		fill.BackgroundColor3 = if fraction < 0.3 then COLOR_LOW else COLOR_HEALTH
		healthLabel.Text = `{math.ceil(health :: number)} / {maxHealth}`
		local downed = player:GetAttribute("Downed") == true
		downedLabel.Visible = downed
		powerButton.Visible = not downed
		dodgeButton.Visible = not downed
		local boss = player:GetAttribute("ExpeditionBossHealth")
		bossBar.Visible = type(boss) == "number"
		if type(boss) == "number" then
			bossFill.Size = UDim2.fromScale(math.clamp(boss, 0, 1), 1)
		end
		local revive = player:GetAttribute("ReviveProgress")
		reviveFill.Size = UDim2.new(if type(revive) == "number" then revive else 0, 0, 0, 5)
	end
	for _, name in { "Health", "MaxHealth", "Downed", "ReviveProgress", "ExpeditionBossHealth" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- Voiles de recharge (affichage).
	RunService.Heartbeat:Connect(function()
		if not gui.Enabled then
			return
		end
		local now = os.clock()
		powerVeil.BackgroundTransparency = 1 - 0.55 * math.clamp((powerReadyAt - now) / Combat.Powers[1].cooldown, 0, 1)
		dodgeVeil.BackgroundTransparency = 1
			- 0.55 * math.clamp((dodgeReadyAt - now) / Combat.Player.dodgeCooldown, 0, 1)
	end)
end

return CombatUI
