--!strict

-- Interface de combat des Fouilles, mobile d'abord : barre de santé en haut, gros bouton POUVOIR et bouton ESQUIVE à droite (au-dessus du bouton de
-- saut, loin du joystick), message quand on est KO. Tout vient des attributs écrits par le serveur (Health, MaxHealth, Downed, ReviveProgress) ; le
-- client n'envoie que deux intentions sans argument (CombatPower, CombatDodge) que le serveur contrôle (délais, état, portée). Les barres de
-- recharge sont une estimation d'AFFICHAGE : le serveur décide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local BaseUI = require(script.Parent.BaseUI)
local Gamepad = require(script.Parent.Gamepad)
local EgyptUI = require(script.Parent.EgyptUI)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = EgyptUI.Colors
local K = BaseUI.Colors -- couleurs du kit (audit de style 2026-12-20) : même nuit, même contour que les autres écrans
local COLOR_HEALTH = Color3.fromRGB(70, 190, 100)
local COLOR_LOW = Color3.fromRGB(220, 80, 70)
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

-- Habille un bouton ROND avec le style du jeu : la face du bouton skinné est arrondie à fond et son biseau du bas (une barre droite) est retiré.
local function roundSkin(button: TextButton, kind: string)
	BaseUI.skinButton(button, kind)
	local face = button:FindFirstChild("Face")
	local corner = if face ~= nil then face:FindFirstChildOfClass("UICorner") else nil
	if corner ~= nil then
		corner.CornerRadius = UDim.new(1, 0)
	end
	local lip = button:FindFirstChild("Biseau")
	if lip ~= nil then
		lip:Destroy()
	end
	if face ~= nil and face:IsA("GuiObject") then
		face.Size = UDim2.fromScale(1, 1)
		face.Position = UDim2.fromScale(0, 0)
	end
end

-- Bouton rond du thème Classique (le même style « bonbon » 3D que tous les boutons du jeu : BaseUI.skinButton), avec UNE icône Stud-UI centrée sur sa face et aucun texte. Pendant la recharge,
-- un voile gris FIXE le couvre avec les secondes restantes (demande du propriétaire, 2026-12-23 : un voile qui s'éclaircit se lisait comme une charge). `kind` = couleur du bouton (« laiton » pouvoir, « bleu » esquive, « velours » quitter).
local function makeButton(
	parent: Instance,
	name: string,
	label: string,
	iconName: string,
	kind: string,
	size: number,
	position: UDim2
): (TextButton, (number) -> ())
	local button = new("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(1, 1),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		Text = "",
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, button) -- avant skinButton : il garde ce coin rond
	roundSkin(button, kind)
	button:SetAttribute("Label", label) -- nom accessible du bouton (aucun texte affiché)
	BaseUI.buttonIcon(button, iconName, math.floor(size * 0.58))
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
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, veil)
	local count = new("TextLabel", {
		Name = "Seconds",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = math.floor(size * 0.46),
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
		ZIndex = 21,
	}, veil)
	new("UIStroke", { Color = Color3.fromRGB(20, 14, 34), Thickness = 3 }, count)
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
	-- Barre de santé, en haut au centre : cadre doré, fond de nuit, remplissage en dégradé, gemme à gauche, chiffres au centre.
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(280, 26),
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.1,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, bar)
	new("UIStroke", { Color = C.GOLD, Thickness = 2 }, bar)
	local fill = new("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = COLOR_HEALTH,
		BorderSizePixel = 0,
	}, bar)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, fill)
	EgyptUI.vertical(fill, Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 165)) -- gradient blanc : il multiplie la couleur de base, qui change avec la vie
	EgyptUI.decor(new("ImageLabel", {
		Name = "Ankh",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(36, 36),
		BackgroundTransparency = 1,
		Image = Icons.get("eg_ankh"),
		ZIndex = 5,
	}, bar))
	local healthLabel = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = C.TEXT,
	}, bar)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.3 }, healthLabel)

	-- Barre de vie du boss, sous celle du joueur (visible seulement pendant le combat de boss).
	local bossBar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(340, 22),
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, bossBar)
	new("UIStroke", { Color = C.GOLD, Thickness = 2 }, bossBar)
	local bossFill = new("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = COLOR_LOW,
		BorderSizePixel = 0,
	}, bossBar)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, bossFill)
	EgyptUI.vertical(bossFill, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	EgyptUI.decor(new("ImageLabel", {
		Name = "Eye",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(38, 38),
		BackgroundTransparency = 1,
		Image = Icons.get("eg_eye"),
		ZIndex = 5,
	}, bossBar))
	local bossName = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextColor3 = C.TEXT,
		Text = text("combat.boss.anubis"),
	}, bossBar)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.3 }, bossName)

	-- Message de KO + progression de réanimation.
	local downedLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 48),
		Size = UDim2.fromOffset(360, 56),
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = K.SEPIA,
		TextWrapped = true,
		Text = text("combat.downed"),
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, downedLabel)
	new("UIStroke", { Color = C.GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, downedLabel)
	local reviveFill = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(0, 5),
		BackgroundColor3 = COLOR_HEALTH,
		BorderSizePixel = 0,
	}, downedLabel)

	-- ABANDON : bouton en bas au centre. Deux appuis (le premier le passe au rouge pendant 3 s) pour ne pas quitter par accident ; le serveur
	-- vérifie tout et applique la règle d'un KO non relevé (l'expédition compte pour le joueur).
	-- Retour du 2026-12-22 (« bouton quitter la Fouille mal renseigné ») : ce n'était qu'une icône ronde. Il dit maintenant « Quitter la
	-- Fouille », puis « Appuie encore pour quitter » au premier appui.
	local abandonHolder = new("Frame", {
		Name = "AbandonHolder",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12), -- bas centre : libre (joystick à gauche, saut à droite), loin des compteurs du haut
		Size = UDim2.fromOffset(230, 44),
		BackgroundTransparency = 1,
	}, gui)
	local abandonScale = new("UIScale", {}, abandonHolder)
	local function fitAbandon()
		abandonScale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitAbandon)
	fitAbandon()
	local abandonButton = new("TextButton", {
		Name = "AbandonButton",
		Size = UDim2.fromScale(1, 1),
		TextSize = 18,
		Text = text("ui.abandon.long"),
	}, abandonHolder)
	local function abandonSkin(confirming: boolean)
		abandonButton.Text = text(if confirming then "ui.abandon.again" else "ui.abandon.long")
		BaseUI.skinButton(abandonButton, if confirming then "velours" else "violet")
		BaseUI.insetText(abandonButton, 36)
	end
	local function abandonRest()
		abandonSkin(false)
	end
	local function abandonAsk()
		abandonSkin(true)
	end
	abandonRest()
	BaseUI.buttonIcon(abandonButton, "home", 26, -115 + 22) -- la maison : rentrer chez soi
	local abandonFace = abandonButton
	local abandonToken = 0
	abandonButton.Activated:Connect(function()
		BaseUI.playClick()
		if abandonFace:GetAttribute("Confirming") == true then
			abandonFace:SetAttribute("Confirming", false)
			abandonToken += 1
			abandonRest()
			Remotes.get(Remotes.Names.ExpeditionAbandon):FireServer()
			return
		end
		abandonFace:SetAttribute("Confirming", true)
		abandonToken += 1
		local token = abandonToken
		abandonAsk()
		task.delay(3, function()
			if token == abandonToken then
				abandonFace:SetAttribute("Confirming", false)
				abandonRest()
			end
		end)
	end)

	-- Boutons : pouvoir (grand) et esquive, côté droit, au-dessus de la zone du bouton de saut.
	local powerButton, showPowerWait =
		makeButton(gui, "PowerButton", text("combat.power"), "sword", "laiton", 104, UDim2.new(1, -24, 1, -190))
	local dodgeButton, showDodgeWait =
		makeButton(gui, "DodgeButton", text("combat.dodge"), "shoe", "bleu", 84, UDim2.new(1, -140, 1, -150))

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
		fill.Size = UDim2.new(fraction, -4 * fraction, 1, -4)
		fill.BackgroundColor3 = if fraction < 0.3 then COLOR_LOW else COLOR_HEALTH
		healthLabel.Text = `{math.ceil(health :: number)} / {maxHealth}`
		local downed = player:GetAttribute("Downed") == true
		downedLabel.Visible = downed
		powerButton.Visible = not downed
		dodgeButton.Visible = not downed
		local boss = player:GetAttribute("ExpeditionBossHealth")
		bossBar.Visible = type(boss) == "number"
		local bossId = player:GetAttribute("ExpeditionBossId")
		local bossDef = if type(bossId) == "string" then Combat.Bosses[bossId] else nil
		if bossDef ~= nil then
			bossName.Text = text(bossDef.nameKey)
		end
		if type(boss) == "number" then
			bossFill.Size = UDim2.new(math.clamp(boss, 0, 1), -4 * math.clamp(boss, 0, 1), 1, -4)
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
