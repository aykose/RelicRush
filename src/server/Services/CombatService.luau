--!strict

-- Combat des joueurs en expédition : attaque automatique au contact, pouvoir de relique, esquive. Le client n'envoie que DEUX intentions sans
-- argument (CombatPower, CombatDodge) ; tout le reste est décidé ici : qui est en expédition, les délais, la portée, les cibles, les dégâts, les
-- soins et le déplacement de l'esquive. L'origine et le regard viennent du personnage SERVEUR, jamais d'un message. Les dégâts aux joueurs ne
-- passent que par HealthService, ceux aux ennemis que par EnemyService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local EnemyService = require(script.Parent.EnemyService)
local HealthService = require(script.Parent.HealthService)
local MovementGuard = require(script.Parent.MovementGuard)
local MovementService = require(script.Parent.MovementService)

local CombatService = {}

local TICK = 0.1 -- cadence de l'attaque automatique
local REQUEST_THROTTLE = 0.15 -- secondes minimum entre deux demandes d'un même joueur (tous Remotes confondus)
local WALL_MARGIN = 2 -- studs gardés devant un mur pendant l'esquive
local DODGE_SETTLE = 0.15 -- secondes de plus après la durée de l'esquive avant la vérification du déplacement (latence)
local DODGE_SLACK = 3 -- studs de marge sur la distance permise
local DODGE_TOLERANCE = 1.25 -- facteur sur la marche normale pendant la fenêtre de vérification

local lastAttackAt: { [Player]: number } = {}
local lastPowerAt: { [Player]: number } = {}
local lastRequestAt: { [Player]: { [string]: number } } = {} -- par joueur puis par type de demande : pouvoir et esquive ne se bloquent pas entre eux
local dodging: { [Player]: boolean } = {}
local started = false

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- Le joueur peut agir : en expédition, debout, vivant, et sa position jugée plausible par le garde de mouvement.
local function canAct(player: Player): boolean
	return HealthService.isTargetable(player) and getRoot(player) ~= nil and MovementGuard.checkNow(player)
end

local function throttled(player: Player, kind: string): boolean
	local now = os.clock()
	local byKind = lastRequestAt[player]
	if byKind == nil then
		byKind = {}
		lastRequestAt[player] = byKind
	end
	if now - (byKind[kind] or -math.huge) < REQUEST_THROTTLE then
		return true
	end
	byKind[kind] = now
	return false
end

-- Pouvoir du joueur (fixe pour le prototype : le premier de la liste ; l'équipement d'une relique viendra ensuite).
local function getPower(): Combat.Power
	return Combat.Powers[1]
end

-- Prévient le groupe qu'un coup vient de partir : affichage seulement (geste, impact, chiffres). Les dégâts sont appliqués à part, ici, sur le serveur.
local function showHit(player: Player, groupId: string, kind: string, hits: { { id: number, amount: number } })
	local data = DataService.get(player)
	local level = if data ~= nil then data.pit.pickaxe else 1
	local remote = Remotes.get(Remotes.Names.CombatHit)
	for _, member in HealthService.getGroupMembers(groupId) do
		remote:FireClient(member, player.UserId, kind, level, hits)
	end
end

-- Attaque automatique : coup CIRCULAIRE au rythme de attackInterval, il touche tous les ennemis à portée de contact, même dans le dos.
local function autoAttack(player: Player, now: number)
	if not CombatRules.isReady(now, lastAttackAt[player] or -math.huge, Combat.Player.attackInterval) then
		return
	end
	local root = getRoot(player)
	local groupId = HealthService.getGroupId(player)
	if root == nil or groupId == nil then
		return
	end
	local ids = EnemyService.findInRadius(groupId, root.Position, Combat.Player.attackRange)
	if #ids == 0 then
		return -- rien à portée : le délai ne démarre pas, le prochain ennemi entré dans le cercle est frappé tout de suite
	end
	lastAttackAt[player] = now
	local hits = {}
	for _, enemyId in ids do
		table.insert(hits, { id = enemyId, amount = Combat.Player.attackDamage })
	end
	showHit(player, groupId, "swing", hits)
	for _, enemyId in ids do
		EnemyService.damage(groupId, enemyId, Combat.Player.attackDamage, player)
	end
end

local function handlePower(player: Player)
	if throttled(player, "power") or not canAct(player) then
		return
	end
	local now = os.clock()
	local power = getPower()
	if not CombatRules.isReady(now, lastPowerAt[player] or -math.huge, power.cooldown) then
		return
	end
	local root, groupId = getRoot(player), HealthService.getGroupId(player)
	if root == nil or groupId == nil then
		return
	end
	lastPowerAt[player] = now
	local targets = if power.damage > 0 then EnemyService.findInRadius(groupId, root.Position, power.radius) else {}
	local hits = {}
	for _, enemyId in targets do
		table.insert(hits, { id = enemyId, amount = power.damage })
	end
	showHit(player, groupId, "power", hits)
	if power.damage > 0 then
		for _, enemyId in targets do
			EnemyService.damage(groupId, enemyId, power.damage, player)
		end
	end
	if power.heal > 0 then
		for _, member in HealthService.getGroupMembers(groupId) do
			local memberRoot = getRoot(member)
			-- Écrit en positif : une distance NaN ne soigne personne.
			if memberRoot ~= nil and (memberRoot.Position - root.Position).Magnitude <= power.radius then
				HealthService.heal(member, power.heal)
			end
		end
	end
end

-- Esquive : direction lue sur le serveur (mouvement demandé, sinon regard), distance et durée FIXES, arrêt devant un mur. Le déplacement est fait
-- par le client mais ACCORDÉ et vérifié par le serveur (jamais une position envoyée par le client).
local function handleDodge(player: Player)
	if throttled(player, "dodge") or dodging[player] or not canAct(player) or MovementService.isStunned(player) then
		return -- un joueur étourdi ou immobilisé n'esquive pas
	end
	local character, root = player.Character, getRoot(player)
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or root == nil or humanoid == nil then
		return
	end
	local direction = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	if not (direction.Magnitude > 0.1) then
		direction = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if not (direction.Magnitude > 0.001) then
		return
	end
	direction = direction.Unit
	-- Le délai de recharge n'est consommé qu'une fois l'esquive validée (direction, personnage) : jamais brûlé pour rien.
	if not HealthService.beginDodge(player) then
		return -- délai non écoulé
	end

	-- Les personnages (le sien et ceux des autres) ne bloquent pas l'esquive ; seuls les murs solides l'arrêtent.
	local characters: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character ~= nil then
			table.insert(characters, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	local distance = Combat.Player.dodgeDistance
	local hit = workspace:Raycast(root.Position, direction * (distance + WALL_MARGIN), params)
	if hit ~= nil then
		distance = math.max(0, hit.Distance - WALL_MARGIN)
	end

	-- L'ÉLAN est joué par le CLIENT (fluide, sans délai : un personnage déplacé par le serveur saccade chez le joueur qui le contrôle). Le serveur décide de tout
	-- (direction lue ici, distance raccourcie devant un mur, durée fixe) et VÉRIFIE ensuite : si le joueur s'est déplacé de plus que la distance accordée (plus sa
	-- marche normale pendant la fenêtre), il est ramené à la destination autorisée. Le garde de mouvement continue de surveiller la vitesse pendant l'élan.
	local startCFrame = root.CFrame
	local duration = Combat.Player.dodgeDuration
	local walkAllowance = MovementService.getExpectedSpeed(player) * (duration + DODGE_SETTLE) * DODGE_TOLERANCE
	local referenceAtStart = MovementGuard.referenceToken(player)
	dodging[player] = true
	-- Protégé : une erreur (envoi, vérification) ne doit jamais laisser le drapeau levé (le joueur ne pourrait plus esquiver de la session).
	local sent, sendErr = pcall(function()
		Remotes.get(Remotes.Names.DodgeStart):FireClient(player, direction.X, direction.Z, distance, duration)
	end)
	if not sent then
		warn(`[CombatService] esquive de {player.Name} : {sendErr}`)
	end
	task.delay(duration + DODGE_SETTLE, function()
		local ok, err = pcall(function()
			if player.Parent ~= Players or player.Character ~= character or root.Parent == nil then
				return
			end
			-- Un autre service a déplacé le joueur depuis (fin d'expédition, changement de salle, « Maison », correction du garde) : rien à juger ni à corriger.
			if MovementGuard.referenceToken(player) ~= referenceAtStart then
				return
			end
			local position = root.Position
			local moved = Vector3.new(position.X - startCFrame.X, 0, position.Z - startCFrame.Z).Magnitude
			-- Hors de la distance accordée, OU à travers un mur (le trajet réel est contrôlé, pas seulement la direction annoncée) : retour à la destination autorisée.
			local blocked = workspace:Raycast(startCFrame.Position, position - startCFrame.Position, params) ~= nil
			if moved > distance + walkAllowance + DODGE_SLACK or blocked then
				local target = startCFrame.Position + direction * distance
				local destination = CFrame.new(target.X, position.Y, target.Z) * startCFrame.Rotation
				character:PivotTo(destination)
				root.AssemblyLinearVelocity = Vector3.zero
				MovementGuard.noteTeleport(player, destination) -- référence = destination SERVEUR
			end
		end)
		if not ok then
			warn(`[CombatService] esquive de {player.Name} : {err}`)
		end
		dodging[player] = nil
	end)
end

-- À appeler après Remotes.create().
function CombatService.init()
	Remotes.get(Remotes.Names.CombatPower).OnServerEvent:Connect(handlePower)
	Remotes.get(Remotes.Names.CombatDodge).OnServerEvent:Connect(handleDodge)
	Players.PlayerRemoving:Connect(function(player)
		lastAttackAt[player] = nil
		lastPowerAt[player] = nil
		lastRequestAt[player] = nil
		dodging[player] = nil
	end)
end

-- À appeler après HealthService.start() et EnemyService.start().
function CombatService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				if canAct(player) then
					local ok, err = pcall(autoAttack, player, now)
					if not ok then
						warn(`[CombatService] attaque de {player.Name} : {err}`)
					end
				end
			end
		end
	end)
end

return CombatService
