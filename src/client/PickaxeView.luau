--!strict

-- Pioche en main et geste de creusage (2026-12-23), pour TOUS les joueurs. Affichage pur : rien ici ne décide d'un coup.
-- Joueur local : PitView appelle PickaxeView.hit au moment du coup (retour immédiat). Autres joueurs : le serveur écrit DigLevel et
-- DigTick sur le joueur, au plus deux fois par seconde (PitService, SHOW_EVERY) ; ici on rejoue des coups entre deux signaux.
--
-- Pas d'animation publiée : on écrit joint.Transform dans PreSimulation, après l'Animator (documentation AnimationConstraint). Marche avec
-- les Motor6D comme avec les nouvelles articulations R15 obligatoires en février 2027. Avatars R6 : pas de geste (autre squelette).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PickaxeLooks = require(ReplicatedStorage.Shared.Config.PickaxeLooks)
local SwingRules = require(ReplicatedStorage.Shared.SwingRules)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)

local PickaxeView = {}

local localPlayer = Players.LocalPlayer

local RANGE = 120 -- studs : au-delà, on n'anime pas les autres joueurs
local REMOTE_ACTIVE = 0.7 -- s : un autre joueur continue de piocher tant que le dernier signal est plus récent
local TURN_SPEED = 14 -- vitesse à laquelle le joueur local se tourne vers le bloc

-- Poses en degrés : {levée, impact}. x = avant/arrière, y = torsion, z = écart.
type Pose = { up: Vector3, down: Vector3 }
local DIG: { [string]: Pose } = {
	RightShoulder = { up = Vector3.new(165, 0, -12), down = Vector3.new(38, 0, -14) },
	LeftShoulder = { up = Vector3.new(150, 0, 22), down = Vector3.new(44, 0, 26) },
	RightElbow = { up = Vector3.new(38, 0, 0), down = Vector3.new(8, 0, 0) },
	LeftElbow = { up = Vector3.new(48, 0, 0), down = Vector3.new(22, 0, 0) },
	RightWrist = { up = Vector3.new(0, 0, 0), down = Vector3.new(-36, 0, 0) },
	Waist = { up = Vector3.new(10, -8, 0), down = Vector3.new(-34, 8, 0) },
	Neck = { up = Vector3.new(-6, 0, 0), down = Vector3.new(14, 0, 0) },
}

-- Combat des Fouilles (2026-12-23). Épaule : z positif = vers la droite. Poignet : x négatif = pioche dans le prolongement du bras, y = plan du coup, z = 90 couche les lames.
local STYLES: { [string]: { [string]: Pose } } = {
	dig = DIG,
	-- Coup circulaire : up = en garde, down = bras et pioche tendus sur le côté ; le corps fait un tour (articulation Root).
	spin = {
		RightShoulder = { up = Vector3.new(58, 0, 18), down = Vector3.new(16, 0, 66) },
		LeftShoulder = { up = Vector3.new(40, 0, -16), down = Vector3.new(-14, 0, -58) },
		RightElbow = { up = Vector3.new(46, 0, 0), down = Vector3.new(4, 0, 0) },
		LeftElbow = { up = Vector3.new(58, 0, 0), down = Vector3.new(18, 0, 0) },
		RightWrist = { up = Vector3.new(-20, 0, 60), down = Vector3.new(-82, 0, 90) },
		Waist = { up = Vector3.new(-6, -10, 0), down = Vector3.new(-14, -14, 0) },
		Neck = { up = Vector3.new(4, 8, 0), down = Vector3.new(8, 14, 0) },
	},
	-- Pouvoir : grand coup au sol, tout le buste suit.
	slam = {
		RightShoulder = { up = Vector3.new(182, 0, -10), down = Vector3.new(30, 0, -14) },
		LeftShoulder = { up = Vector3.new(176, 0, 16), down = Vector3.new(36, 0, 24) },
		RightElbow = { up = Vector3.new(52, 0, 0), down = Vector3.new(4, 0, 0) },
		LeftElbow = { up = Vector3.new(58, 0, 0), down = Vector3.new(16, 0, 0) },
		RightWrist = { up = Vector3.new(14, 0, 0), down = Vector3.new(-46, 0, 0) },
		Waist = { up = Vector3.new(20, 0, 0), down = Vector3.new(-50, 0, 0) },
		Neck = { up = Vector3.new(-10, 0, 0), down = Vector3.new(26, 0, 0) },
	},
}

type Digger = {
	character: Model,
	joints: { [string]: any }, -- Motor6D ou AnimationConstraint : les deux ont Transform
	animator: Animator?,
	pickaxe: Model,
	level: number,
	startedAt: number,
	hitAt: number,
	activeUntil: number, -- autres joueurs seulement
	target: Vector3?,
	style: string,
	duration: number,
	angles: { [string]: Vector3 }, -- dernière pose montrée
	from: { [string]: Vector3 }, -- pose au départ du geste en cours (fondu)
	trail: Trail,
}
local diggers: { [Player]: Digger } = {}

local function piece(
	parent: Instance,
	handle: BasePart?,
	offset: CFrame,
	properties: { [string]: any },
	className: string?
): BasePart
	local part = Instance.new((className or "Part") :: any) :: BasePart
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in properties do
		(part :: any)[key] = value
	end
	if handle ~= nil then
		local weld = Instance.new("Weld")
		weld.Part0 = handle
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
	end
	part.Parent = parent
	return part
end

-- Même silhouette que la pioche des miniatures : manche, bague dorée, deux lames courbes à pointe.
function PickaxeView.build(level: number): (Model, BasePart)
	local look = PickaxeLooks[math.clamp(level, 1, #PickaxeLooks)]
	local model = Instance.new("Model")
	model.Name = "DigPickaxe"
	local wood = Enum.Material.Wood
	local metal = Enum.Material.Metal
	local handle = piece(
		model,
		nil,
		CFrame.identity,
		{ Name = "Handle", Size = Vector3.new(0.24, 3.4, 0.24), Material = wood, Color = look.handle }
	)
	piece(
		model,
		handle,
		CFrame.new(0, -1.7, 0),
		{ Size = Vector3.new(0.36, 0.28, 0.36), Material = metal, Color = look.band }
	)
	piece(
		model,
		handle,
		CFrame.new(0, 1.5, 0),
		{ Size = Vector3.new(0.56, 0.6, 0.48), Material = metal, Color = look.band }
	)
	for _, side in { -1, 1 } do
		piece(
			model,
			handle,
			CFrame.new(side * 0.72, 1.46, 0) * CFrame.Angles(0, 0, -side * 0.22),
			{ Size = Vector3.new(1.06, 0.44, 0.34), Material = look.material, Color = look.head }
		)
		piece(
			model,
			handle,
			CFrame.new(side * 1.54, 1.18, 0)
				* CFrame.Angles(0, 0, -side * 0.42)
				* CFrame.Angles(0, -side * math.pi / 2, 0),
			{ Size = Vector3.new(0.32, 0.44, 0.86), Material = look.material, Color = look.head },
			"WedgePart"
		)
	end
	if look.glow ~= nil then
		local light = Instance.new("PointLight")
		light.Color = look.glow
		light.Range = 7
		light.Brightness = 0.8
		light.Parent = handle
	end
	-- Traînée du bout de la pioche : allumée seulement pendant un coup de combat.
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position = Vector3.new(0, 0.7, 0)
	high.Position = Vector3.new(0, 1.95, 0)
	low.Parent = handle
	high.Parent = handle
	local trail = Instance.new("Trail")
	trail.Attachment0 = low
	trail.Attachment1 = high
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), look.glow or Color3.fromRGB(255, 214, 110))
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.LightEmission = 0.8
	trail.LightInfluence = 0
	trail.Lifetime = 0.18
	trail.MinLength = 0.05
	trail.Enabled = false
	trail.Parent = handle
	model.PrimaryPart = handle
	return model, handle
end

local function drop(player: Player)
	local digger = diggers[player]
	if digger ~= nil then
		diggers[player] = nil
		digger.pickaxe:Destroy()
	end
end

local function findJoint(character: Model, name: string): any
	for _, item in character:GetDescendants() do
		if item.Name == name and (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) then
			return item
		end
	end
	return nil
end

local function take(player: Player, level: number): Digger?
	local character = player.Character
	local digger = diggers[player]
	if digger ~= nil and digger.character == character and digger.level == level and digger.pickaxe.Parent ~= nil then
		return digger
	end
	drop(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hand = character and character:FindFirstChild("RightHand")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or hand == nil or not hand:IsA("BasePart") then
		return nil -- pas là, mort, ou avatar R6
	end
	local joints = {}
	for name in DIG do
		joints[name] = findJoint(character, name)
	end
	joints.Root = findJoint(character, "Root")
	local model, handle = PickaxeView.build(level)
	local grip = hand:FindFirstChild("RightGripAttachment")
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = handle
	-- Manche perpendiculaire au bras, vers l'avant ; lames dans le plan du geste.
	weld.C0 = CFrame.new(if grip ~= nil and grip:IsA("Attachment") then grip.Position else Vector3.zero)
		* CFrame.Angles(-math.pi / 2, 0, 0)
		* CFrame.Angles(0, math.pi / 2, 0)
		* CFrame.new(0, 0.9, 0)
	weld.Parent = handle
	model.Parent = character -- disparaît avec lui
	local created: Digger = {
		character = character,
		joints = joints,
		animator = humanoid:FindFirstChildOfClass("Animator"),
		pickaxe = model,
		level = level,
		startedAt = os.clock(),
		hitAt = 0,
		activeUntil = 0,
		target = nil,
		style = "dig",
		duration = 0,
		angles = {},
		from = {},
		trail = handle:FindFirstChildOfClass("Trail") :: Trail,
	}
	diggers[player] = created
	return created
end

-- Coup du joueur local, au moment exact où PitView l'envoie.
function PickaxeView.hit(target: Vector3, level: number)
	local digger = take(localPlayer, level)
	if digger ~= nil then
		digger.style = "dig"
		digger.hitAt = os.clock()
		digger.target = target
	end
end

-- Coup de combat d'un joueur du groupe, annoncé par le serveur. `kind` : "swing" (tour complet) ou "power". Renvoie l'attente avant le contact.
function PickaxeView.attack(player: Player, level: number, kind: string): number
	local duration = if kind == "power" then SwingRules.POWER_DURATION else SwingRules.ATTACK_DURATION
	local digger = take(player, level)
	if digger ~= nil then
		local now = os.clock()
		digger.style = if kind == "power" then "slam" else "spin"
		digger.from = table.clone(digger.angles)
		digger.duration = duration
		digger.hitAt = now
		digger.activeUntil = 0
		digger.target = nil
	end
	return SwingRules.impactDelay(duration)
end

local function radians(angles: Vector3): CFrame
	return CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
end

-- Le joueur local se tourne vers le bloc visé quand il est à l'arrêt (en marche, le Humanoid décide). La rotation se réplique toute seule.
local function face(digger: Digger, dt: number)
	local root = digger.character:FindFirstChild("HumanoidRootPart")
	local humanoid = digger.character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.MoveDirection.Magnitude > 0.05 then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil and (camera.CFrame.Position - root.Position).Magnitude < 2.5 then
		return -- première personne : la caméra tourne déjà le corps
	end
	local target = digger.target
	if target == nil then
		return
	end
	local flat = (target - root.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1.5 then
		return -- bloc sous les pieds : pas de direction
	end
	local goal = CFrame.lookAt(root.Position, root.Position + flat)
	root.CFrame = root.CFrame:Lerp(goal, math.min(1, dt * TURN_SPEED))
end

local function step(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else Vector3.zero
	for player, digger in diggers do
		local digging = digger.style == "dig"
		local duration = if digging then SwingRules.duration(ToolRules.pickaxe(digger.level).speed) else digger.duration
		if player ~= localPlayer and now < digger.activeUntil and now - digger.hitAt >= duration then
			digger.hitAt = now
		end
		local sinceHit = now - digger.hitAt
		if
			digger.character ~= player.Character
			or digger.character.Parent == nil
			or SwingRules.finished(sinceHit, duration)
		then
			drop(player)
			continue
		end
		if player == localPlayer then
			face(digger, dt)
		elseif (digger.character:GetPivot().Position - eye).Magnitude > RANGE then
			continue
		end
		-- Animator en pause (personnage loin) : il n'a pas remis Transform à zéro, on ne se mélange pas à notre propre pose.
		if digger.animator ~= nil and digger.animator.EvaluationThrottled then
			continue
		end
		local spinning = digger.style == "spin"
		local strike = if spinning then SwingRules.reach(sinceHit, duration) else SwingRules.strike(sinceHit, duration)
		local weight = SwingRules.weight(now - digger.startedAt, sinceHit, duration)
		digger.trail.Enabled = not digging and sinceHit < duration * (if spinning then SwingRules.SPIN_END else 0.55)
		local blend = if digging then 1 else math.clamp(sinceHit / SwingRules.BLEND, 0, 1)
		for name, pose in STYLES[digger.style] do
			local angles = pose.up:Lerp(pose.down, strike)
			local from = digger.from[name]
			if from ~= nil and blend < 1 then
				angles = from:Lerp(angles, blend)
			end
			digger.angles[name] = angles
			local joint = digger.joints[name]
			if joint ~= nil then
				joint.Transform = joint.Transform:Lerp(radians(angles), weight)
			end
		end
		local hips = digger.joints.Root
		if spinning and hips ~= nil then
			-- Le tour se voit seulement : le HumanoidRootPart (position, regard, caméra) ne bouge pas.
			hips.Transform = CFrame.Angles(0, SwingRules.spin(sinceHit, duration) * 2 * math.pi, 0) * hips.Transform
		end
	end
end

local function watch(player: Player)
	if player == localPlayer then
		return
	end
	player:GetAttributeChangedSignal("DigTick"):Connect(function()
		local level = player:GetAttribute("DigLevel")
		local digger = take(player, if type(level) == "number" then level else 1)
		if digger ~= nil then
			digger.style = "dig"
			digger.activeUntil = os.clock() + REMOTE_ACTIVE
		end
	end)
end

function PickaxeView.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(drop)
	RunService.PreSimulation:Connect(step)
end

return PickaxeView
