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
local TURN_SPEED = 10 -- vitesse à laquelle le joueur local se tourne vers le bloc

-- Poses en degrés : {levée, impact}. x = avant/arrière, y = torsion, z = écart. « Drop » : bassin qui descend (y, en studs) quand les genoux plient.
-- Jambes : cheville = -(hanche + genou), le pied reste à plat. Elles ne bougent qu'à l'arrêt (en marche, la marche normale garde les jambes).
type Pose = { up: Vector3, down: Vector3 }
local function pose(ux: number, uy: number, uz: number, dx: number, dy: number, dz: number): Pose
	return { up = Vector3.new(ux, uy, uz), down = Vector3.new(dx, dy, dz) }
end

local STYLES: { [string]: { [string]: Pose } } = {
	dig = {
		RightShoulder = pose(130, 0, -12, 40, 0, -14),
		LeftShoulder = pose(116, 0, 22, 46, 0, 26),
		RightElbow = pose(40, 0, 0, 8, 0, 0),
		LeftElbow = pose(56, 0, 0, 22, 0, 0),
		RightWrist = pose(-8, 0, 0, -36, 0, 0),
		Waist = pose(13, -14, 0, -32, 10, 0),
		Neck = pose(-8, 8, 0, 14, -6, 0),
		LeftHip = pose(14, 0, -5, 34, 0, -6),
		LeftKnee = pose(-16, 0, 0, -44, 0, 0),
		LeftAnkle = pose(2, 0, 5, 10, 0, 6),
		RightHip = pose(-10, 0, 6, -4, 0, 7),
		RightKnee = pose(-10, 0, 0, -34, 0, 0),
		RightAnkle = pose(20, 0, -6, 38, 0, -7),
		Drop = pose(0, -0.03, 0, 0, -0.17, 0),
	},
	-- Coup circulaire : up = en garde, down = bras et pioche tendus sur le côté ; le corps fait un tour (articulation Root).
	-- Épaule : z positif = vers la droite. Poignet : x négatif = pioche dans le prolongement du bras, z = 90 couche les lames.
	spin = {
		RightShoulder = pose(58, 0, 18, 20, 0, 68),
		LeftShoulder = pose(40, 0, -16, -10, 0, -58),
		RightElbow = pose(50, 0, 0, 4, 0, 0),
		LeftElbow = pose(62, 0, 0, 22, 0, 0),
		RightWrist = pose(-20, 0, 60, -82, 0, 90),
		Waist = pose(-7, -16, 0, -15, 12, -6),
		Neck = pose(5, 12, 0, 8, -10, 0),
		LeftHip = pose(18, 0, -9, 30, 0, -15),
		LeftKnee = pose(-26, 0, 0, -42, 0, 0),
		LeftAnkle = pose(8, 0, 9, 12, 0, 15),
		RightHip = pose(-4, 0, 9, 6, 0, 16),
		RightKnee = pose(-20, 0, 0, -36, 0, 0),
		RightAnkle = pose(24, 0, -9, 30, 0, -16),
		Drop = pose(0, -0.09, 0, 0, -0.2, 0),
	},
	-- Pouvoir : saut, puis grand coup au sol, tout le corps suit.
	slam = {
		RightShoulder = pose(176, 0, -10, 32, 0, -14),
		LeftShoulder = pose(170, 0, 16, 38, 0, 24),
		RightElbow = pose(60, 0, 0, 4, 0, 0),
		LeftElbow = pose(66, 0, 0, 16, 0, 0),
		RightWrist = pose(18, 0, 0, -46, 0, 0),
		Waist = pose(24, 0, 0, -48, 0, 0),
		Neck = pose(-12, 0, 0, 26, 0, 0),
		LeftHip = pose(34, 0, -6, 50, 0, -9),
		LeftKnee = pose(-62, 0, 0, -75, 0, 0),
		LeftAnkle = pose(14, 0, 6, 25, 0, 9),
		RightHip = pose(-6, 0, 6, 5, 0, 9),
		RightKnee = pose(-58, 0, 0, -55, 0, 0),
		RightAnkle = pose(24, 0, -6, 50, 0, -9),
		Drop = pose(0, -0.05, 0, 0, -0.34, 0),
	},
}
local LEGS: { [string]: boolean } = {
	LeftHip = true,
	LeftKnee = true,
	LeftAnkle = true,
	RightHip = true,
	RightKnee = true,
	RightAnkle = true,
	Drop = true,
}
-- Avance de chaque articulation (part du geste) : le mouvement part du bassin et finit au poignet, comme un vrai coup.
local LEAD: { [string]: number } = {
	Waist = 0.05,
	Neck = 0.04,
	RightShoulder = 0.03,
	LeftShoulder = 0.03,
	RightElbow = 0.01,
	LeftElbow = 0.01,
	RightWrist = 0,
}
local UP = Vector3.new(0, 1, 0)
local LEG_LEAD = 0.05
local HOP_HEIGHT = 1.7 -- studs : saut du pouvoir (affiché seulement, le vrai personnage reste au sol)
local DODGE_TIME = 0.5 -- s : penché pendant l'esquive, puis retour
local DODGE_TILT = math.rad(34)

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
	offset: { [string]: Vector3 }, -- écart avec la pose de départ du geste en cours, effacé en douceur (jamais de saut)
	legs: number, -- 0 = jambes de la marche, 1 = jambes du geste
	dodgeAt: number,
	dodge: Vector3,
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
	trail.Lifetime = 0.26
	trail.WidthScale = NumberSequence.new(1, 0.15)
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
	for name in STYLES.dig do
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
		duration = 0.5,
		angles = {},
		offset = {},
		legs = 0,
		dodgeAt = 0,
		dodge = Vector3.zero,
		trail = handle:FindFirstChildOfClass("Trail") :: Trail,
	}
	diggers[player] = created
	return created
end

-- Niveau de la pioche tenue (barre d'inventaire, HotbarService), nil si elle est rangée. Vrai pour tous les joueurs : l'outil se réplique.
local function heldLevel(player: Player): number?
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	if tool == nil or tool:GetAttribute("ToolKind") ~= "pickaxe" then
		return nil
	end
	local level = tool:GetAttribute("Level")
	return if type(level) == "number" then level else 1
end

-- Pose d'une articulation à un instant du geste.
local function angleAt(name: string, style: string, elapsed: number, duration: number): Vector3
	local item = STYLES[style][name]
	local ahead = elapsed + (LEAD[name] or LEG_LEAD) * duration
	if style == "spin" then
		return item.up:Lerp(item.down, SwingRules.reach(ahead, duration))
	end
	local power = style == "slam"
	local up = item.up
	if not power then
		up = item.down:Lerp(up, SwingRules.amplitude(duration))
	end
	return up + (item.down - up) * SwingRules.strike(ahead, duration, if power then SwingRules.POWER_CONTACT else nil)
end

local function begin(digger: Digger, style: string, duration: number)
	if SwingRules.finished(os.clock() - digger.hitAt, digger.duration) then
		-- La pioche était au repos dans la main : le geste repart de la pose normale du corps.
		digger.startedAt = os.clock()
		digger.angles = {}
		digger.legs = 0
	end
	digger.style = style
	digger.duration = duration
	digger.hitAt = os.clock()
	for name in STYLES[style] do
		local last = digger.angles[name]
		digger.offset[name] = if last ~= nil then last - angleAt(name, style, 0, duration) else Vector3.zero
	end
end

local function digDuration(level: number): number
	return SwingRules.duration(ToolRules.pickaxe(level).speed)
end

-- Coup du joueur local. Renvoie l'attente (s) avant le contact : la fissure et la casse du bloc attendent ce moment.
function PickaxeView.hit(target: Vector3, level: number): number
	local digger = take(localPlayer, level)
	if digger == nil then
		return 0
	end
	local duration = digDuration(level)
	begin(digger, "dig", duration)
	digger.target = target
	return SwingRules.contactDelay(duration)
end

-- Coup de combat d'un joueur du groupe, annoncé par le serveur. `kind` : "swing" (tour complet) ou "power". Renvoie l'attente avant le contact.
function PickaxeView.attack(player: Player, level: number, kind: string): number
	local power = kind == "power"
	local duration = if power then SwingRules.POWER_DURATION else SwingRules.ATTACK_DURATION
	local digger = take(player, level)
	if digger ~= nil then
		-- Un coup automatique ne coupe pas le pouvoir en plein saut : ses dégâts s'affichent, le geste du pouvoir finit.
		local busy = digger.style == "slam" and os.clock() - digger.hitAt < SwingRules.POWER_DURATION * 0.7
		if power or not busy then
			begin(digger, if power then "slam" else "spin", duration)
			digger.activeUntil = 0
			digger.target = nil
		end
	end
	return SwingRules.contactDelay(duration, if power then SwingRules.POWER_CONTACT else SwingRules.ATTACK_CONTACT)
end

-- Esquive du joueur local : le corps se penche dans la direction de l'élan. Sans pioche en main (aucun coup récent), rien à faire.
function PickaxeView.dodge(direction: Vector3)
	local digger = diggers[localPlayer]
	if digger ~= nil and direction.Magnitude > 0.1 then
		digger.dodgeAt = os.clock()
		digger.dodge = direction.Unit
	end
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
	root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-dt * TURN_SPEED))
end

local function step(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else Vector3.zero
	for _, player in Players:GetPlayers() do
		local level = heldLevel(player)
		if level ~= nil then
			take(player, level)
		end
	end
	for player, digger in diggers do
		if player ~= localPlayer and now < digger.activeUntil and now - digger.hitAt >= digger.duration then
			begin(digger, "dig", digDuration(digger.level))
		end
		local duration = digger.duration
		local sinceHit = now - digger.hitAt
		local idle = SwingRules.finished(sinceHit, duration)
		if
			digger.character ~= player.Character
			or digger.character.Parent == nil
			or (idle and heldLevel(player) == nil)
		then
			drop(player)
			continue
		end
		if idle then
			digger.trail.Enabled = false
			continue -- tenue en main, sans geste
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
		local style = digger.style
		local weight = SwingRules.weight(now - digger.startedAt, sinceHit, duration)
		local part = sinceHit / duration
		digger.trail.Enabled = (style == "spin" and part > SwingRules.SPIN_START and part < SwingRules.SPIN_END)
			or (style == "slam" and part > SwingRules.POWER_CONTACT * 0.6 and part < SwingRules.POWER_CONTACT + 0.05)
		local humanoid = digger.character:FindFirstChildOfClass("Humanoid")
		local still = humanoid ~= nil
			and humanoid.MoveDirection.Magnitude < 0.05
			and humanoid.FloorMaterial ~= Enum.Material.Air
		digger.legs += ((if still or style == "slam" then 1 else 0) - digger.legs) * (1 - math.exp(-10 * dt))
		local settle = 1 - SwingRules.smooth(sinceHit / SwingRules.BLEND)
		for name in STYLES[style] do
			local angles = angleAt(name, style, sinceHit, duration) + (digger.offset[name] or Vector3.zero) * settle
			digger.angles[name] = angles
			local joint = digger.joints[name]
			if joint ~= nil then
				local share = if LEGS[name] then weight * digger.legs else weight
				joint.Transform = joint.Transform:Lerp(radians(angles), share)
			end
		end
		local hips = digger.joints.Root
		if hips ~= nil then
			-- Bassin : descend, saute, tourne ou se penche. Le HumanoidRootPart (position, regard, caméra) ne bouge pas.
			local size = if humanoid ~= nil and humanoid.HipHeight > 0 then humanoid.HipHeight / 2 else 1
			local move = CFrame.new(0, digger.angles.Drop.Y * weight * digger.legs * size, 0)
			if style == "slam" then
				move += Vector3.new(0, HOP_HEIGHT * SwingRules.hop(sinceHit, duration), 0)
			elseif style == "spin" then
				move *= CFrame.Angles(0, SwingRules.spin(sinceHit, duration) * 2 * math.pi, 0)
			end
			local lean = (now - digger.dodgeAt) / DODGE_TIME
			local root = digger.character:FindFirstChild("HumanoidRootPart")
			if lean < 1 and root ~= nil and root:IsA("BasePart") then
				local axis = UP:Cross(root.CFrame:VectorToObjectSpace(digger.dodge))
				if axis.Magnitude > 0.01 then
					local amount = if lean < 0.3
						then SwingRules.smooth(lean / 0.3)
						else 1 - SwingRules.smooth((lean - 0.3) / 0.7)
					move = CFrame.fromAxisAngle(axis.Unit, DODGE_TILT * amount) * move
				end
			end
			hips.Transform = move * hips.Transform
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
