--!strict

-- Ennemis des Fouilles (scarabées, momies), simulés par le SERVEUR sans Humanoid ni pathfinding : une table de données par ennemi, déplacée en
-- ligne droite vers le joueur debout le plus proche. Le client reçoit un instantané compact à 10 Hz et dessine ses propres formes (EnemyView) :
-- il ne peut ni créer, ni déplacer, ni blesser un ennemi. Un coup est ANNONCÉ (windup, le joueur peut esquiver) puis infligé via HealthService,
-- qui reste le seul endroit où la santé d'un joueur change. Un « groupe » est l'ensemble des joueurs d'une même expédition ; le service d'expédition
-- (modules suivants) le crée, y fait apparaître les ennemis et le supprime à la fin. La navigation dans un labyrinthe (grille de waypoints) viendra
-- avec les salles : ici la ligne droite suffit pour une salle ouverte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)
local LabyrinthRules = require(ReplicatedStorage.Shared.LabyrinthRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BossAI = require(script.Parent.BossAI)
local HealthService = require(script.Parent.HealthService)

type Enemy = {
	id: number,
	typeIndex: number,
	def: Combat.EnemyType,
	position: Vector3,
	yaw: number,
	health: number,
	maxHealth: number,
	state: string, -- "chase" | "windup" | "recover"
	stateEnd: number,
	target: Player?, -- cible du coup annoncé
	boss: BossAI.State?, -- état du boss (nil pour un ennemi ordinaire)
	bossDef: Combat.BossDef?, -- données du boss (attaques, phases, invocation) ; nil pour un ennemi ordinaire
}

export type Bounds = LabyrinthRules.Bounds

type Group = {
	id: string,
	players: { Player },
	enemies: { [number]: Enemy },
	nextId: number,
	floorY: number, -- hauteur du sol de l'arène (le centre de l'ennemi est posé dessus)
	sentEmpty: boolean, -- la dernière liste envoyée était vide (on ne la renvoie pas en boucle)
	bounds: Bounds?, -- salle où les ennemis sont confinés (labyrinthe) ; nil = pas de limite
	healthFactor: number, -- fraction de la vie normale de TOUS les ennemis du groupe (1 = normal ; < 1 pour la Faille d'entraînement)
}

type KilledListener = (groupId: string, enemyTypeId: string, killer: Player?) -> ()

local TICK = 0.1 -- 10 Hz : simulation et réplication
local HIT_TOLERANCE = 1.4 -- un joueur qui s'est un peu éloigné pendant l'annonce est quand même touché (marge de latence)

local EnemyService = {}

local groups: { [string]: Group } = {}
local killedListeners: { KilledListener } = {}
local snapshotRemote: RemoteEvent
local started = false
local lastBossWarn = -math.huge

local typeIndexById: { [string]: number } = {}
for index, def in Combat.Enemies do
	typeIndexById[def.id] = index
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function insideBounds(bounds: Bounds?, position: Vector3): boolean
	return bounds == nil
		or (
			position.X >= bounds.minX - 5
			and position.X <= bounds.maxX + 5
			and position.Z >= bounds.minZ - 5
			and position.Z <= bounds.maxZ + 5
		)
end

-- Joueur debout le plus proche (plus petite distance horizontale), nil si personne n'est ciblable. Les joueurs hors de la salle des ennemis sont ignorés
-- (la marge de insideBounds couvre toute la salle, murs compris), SAUF si plus personne n'est dedans : alors tous sont ciblables, pour qu'un joueur
-- resté dehors ne puisse ni bloquer la salle ni attaquer sans riposte.
local function nearestTarget(group: Group, from: Vector3, ignoreBounds: boolean?): (Player?, number)
	local best: Player? = nil
	local bestDistance = math.huge
	for _, player in group.players do
		if player.Parent == Players and HealthService.isTargetable(player) then
			local root = getRoot(player)
			if root ~= nil and (ignoreBounds == true or insideBounds(group.bounds, root.Position)) then
				local distance = horizontalDistance(root.Position, from)
				if distance < bestDistance then
					best, bestDistance = player, distance
				end
			end
		end
	end
	return best, bestDistance
end

-- Cible d'un ennemi : un joueur de la salle, sinon (salle vide de joueurs) le plus proche où qu'il soit.
local function pickTarget(group: Group, from: Vector3): (Player?, number)
	local player, distance = nearestTarget(group, from, false)
	if player == nil then
		return nearestTarget(group, from, true)
	end
	return player, distance
end

local function aliveCount(group: Group): number
	local count = 0
	for _, player in group.players do
		if player.Parent == Players then
			count += 1
		end
	end
	return math.max(1, count)
end

-- Crée un groupe (une expédition). players : ses joueurs ; floorY : hauteur du sol de son arène.
function EnemyService.createGroup(groupId: string, players: { Player }, floorY: number, healthFactor: number?)
	-- Le groupe garde SA copie de la liste : l'appelant ne peut pas la modifier sans passer par removePlayer.
	groups[groupId] = {
		id = groupId,
		players = table.clone(players),
		enemies = {},
		nextId = 1,
		floorY = floorY,
		sentEmpty = false,
		bounds = nil,
		healthFactor = math.clamp(healthFactor or 1, 0.05, 1), -- jamais plus de vie que la normale, jamais 0
	}
end

local function clampToBounds(bounds: Bounds?, position: Vector3): Vector3
	if bounds == nil then
		return position
	end
	-- Dans le rectangle de la salle, puis hors des piliers (les ennemis n'ont pas de collision : c'est le serveur qui les écarte).
	local x = math.clamp(position.X, bounds.minX, bounds.maxX)
	local z = math.clamp(position.Z, bounds.minZ, bounds.maxZ)
	x, z = LabyrinthRules.pushOut(x, z, bounds.obstacles)
	return Vector3.new(math.clamp(x, bounds.minX, bounds.maxX), position.Y, math.clamp(z, bounds.minZ, bounds.maxZ))
end

-- Confine les ennemis du groupe à une salle (rectangle du plan XZ) : ils n'y apparaissent que dedans, n'en sortent jamais (même poussés par une poursuite
-- en ligne droite), contournent ses piliers et ne visent que les joueurs qui s'y trouvent. nil retire la limite. Remplace le pathfinding : chaque salle est un
-- rectangle ouvert avec quelques piliers circulaires.
function EnemyService.setBounds(groupId: string, bounds: Bounds?)
	local group = groups[groupId]
	if group ~= nil then
		group.bounds = bounds
	end
end

-- Un joueur quitte l'expédition (départ, élimination) : il n'est plus ciblé, ne reçoit plus d'instantanés et ne compte plus pour la difficulté.
function EnemyService.removePlayer(groupId: string, player: Player)
	local group = groups[groupId]
	if group == nil then
		return
	end
	local index = table.find(group.players, player)
	if index ~= nil then
		table.remove(group.players, index)
	end
end

local function quantize(value: number, step: number): number
	return math.floor(value / step + 0.5) * step
end

local function sendSnapshot(group: Group)
	local list = {}
	for _, enemy in group.enemies do
		table.insert(list, {
			id = enemy.id,
			type = enemy.def.id,
			x = quantize(enemy.position.X, 0.1),
			y = quantize(enemy.position.Y, 0.1),
			z = quantize(enemy.position.Z, 0.1),
			yaw = quantize(enemy.yaw, 0.02),
			hp = quantize(enemy.health / enemy.maxHealth, 0.01),
			windup = enemy.state == "windup" or (enemy.boss ~= nil and enemy.boss.attack ~= nil),
			-- Zone annoncée par le boss (disque rouge au sol) : centre et rayon, nil hors annonce.
			zx = if enemy.boss ~= nil and enemy.boss.zone ~= nil then quantize(enemy.boss.zone.x, 0.1) else nil,
			zz = if enemy.boss ~= nil and enemy.boss.zone ~= nil then quantize(enemy.boss.zone.z, 0.1) else nil,
			zr = if enemy.boss ~= nil and enemy.boss.zone ~= nil then enemy.boss.zone.radius else nil,
		})
	end
	-- Une liste vide n'est envoyée qu'UNE fois (le client a déjà tout effacé).
	if #list == 0 then
		if group.sentEmpty then
			return
		end
		group.sentEmpty = true
	else
		group.sentEmpty = false
	end
	for _, player in group.players do
		if player.Parent == Players then
			snapshotRemote:FireClient(player, list)
		end
	end
end

-- Supprime le groupe et tous ses ennemis ; les clients reçoivent une liste vide et font disparaître leurs formes.
function EnemyService.removeGroup(groupId: string)
	local group = groups[groupId]
	if group == nil then
		return
	end
	groups[groupId] = nil
	group.enemies = {}
	sendSnapshot(group)
end

-- Fait apparaître un ennemi à une position (plafond d'ennemis par groupe). Rend son identifiant, nil si refusé.
function EnemyService.spawn(groupId: string, enemyTypeId: string, position: Vector3): number?
	local group = groups[groupId]
	local typeIndex = typeIndexById[enemyTypeId]
	if group == nil or typeIndex == nil then
		return nil
	end
	local active = 0
	for _ in group.enemies do
		active += 1
	end
	if active >= Combat.Scaling.maxEnemiesPerGroup then
		return nil
	end
	local def = Combat.Enemies[typeIndex]
	local health = math.max(1, math.floor(CombatRules.scaledHealth(def.health, aliveCount(group)) * group.healthFactor))
	local id = group.nextId
	group.nextId += 1
	group.enemies[id] = {
		id = id,
		typeIndex = typeIndex,
		def = def,
		position = clampToBounds(group.bounds, Vector3.new(position.X, group.floorY + def.size.Y / 2, position.Z)),
		yaw = 0,
		health = health,
		maxHealth = health,
		state = "chase",
		stateEnd = 0,
		target = nil,
		boss = if def.boss then BossAI.newState() else nil,
		bossDef = if def.boss then Combat.Bosses[def.id] else nil,
	}
	return id
end

-- État du boss du groupe (vie restante 0 à 1, phase), nil s'il n'y en a pas ou s'il est mort.
function EnemyService.getBoss(groupId: string): { health: number, phase: number }?
	local group = groups[groupId]
	for _, enemy in if group then group.enemies else {} do
		local bossDef = enemy.bossDef
		if enemy.boss ~= nil and bossDef ~= nil then
			local fraction = enemy.health / enemy.maxHealth
			return { health = fraction, phase = CombatRules.bossPhase(fraction, bossDef.phases) }
		end
	end
	return nil
end

function EnemyService.countEnemies(groupId: string): number
	local group = groups[groupId]
	local count = 0
	for _ in if group then group.enemies else {} do
		count += 1
	end
	return count
end

-- Ennemis dans le cône devant un joueur (attaque de mêlée), triés du plus proche au plus lointain. La détection est faite ICI, côté serveur.
function EnemyService.findInArc(
	groupId: string,
	origin: Vector3,
	forward: Vector3,
	range: number,
	halfAngle: number
): { number }
	local group = groups[groupId]
	local found: { { id: number, distance: number } } = {}
	for _, enemy in if group then group.enemies else {} do
		if CombatRules.inArc(origin, forward, enemy.position, range, halfAngle) then
			table.insert(found, { id = enemy.id, distance = horizontalDistance(origin, enemy.position) })
		end
	end
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	local ids = {}
	for _, entry in found do
		table.insert(ids, entry.id)
	end
	return ids
end

-- Ennemis dans un rayon autour d'un point (pouvoir de zone).
function EnemyService.findInRadius(groupId: string, origin: Vector3, radius: number): { number }
	local group = groups[groupId]
	local ids = {}
	for _, enemy in if group then group.enemies else {} do
		if horizontalDistance(origin, enemy.position) <= radius then
			table.insert(ids, enemy.id)
		end
	end
	return ids
end

function EnemyService.onKilled(listener: KilledListener)
	table.insert(killedListeners, listener)
end

-- Inflige des dégâts à un ennemi. Rend true s'il en meurt. Appelé par les services de combat serveur, jamais par le client.
-- Dégâts infligés par chaque joueur depuis le début de SON expédition (récompense conditionnée à une participation réelle : audit 2026-11-05).
local contribution: { [number]: number } = {}

function EnemyService.contribution(player: Player): number
	return contribution[player.UserId] or 0
end

function EnemyService.resetContribution(player: Player)
	contribution[player.UserId] = 0
end

function EnemyService.damage(groupId: string, enemyId: number, amount: number, source: Player?): boolean
	local group = groups[groupId]
	local enemy = if group then group.enemies[enemyId] else nil
	if group == nil or enemy == nil or not (amount > 0) then
		return false
	end
	enemy.health -= amount
	if source ~= nil then
		contribution[source.UserId] = (contribution[source.UserId] or 0) + amount
	end
	if enemy.health > 0 then
		return false
	end
	group.enemies[enemyId] = nil -- l'ennemi disparaît (le client le fait s'estomper : pas de sang)
	for _, listener in killedListeners do
		task.spawn(listener, groupId, enemy.def.id, source)
	end
	return true
end

-- Ce que le boss peut demander au monde (EnemyService reste le seul à toucher aux joueurs et aux ennemis).
local function bossContext(group: Group): BossAI.Context
	return {
		nearestTarget = function(from: Vector3)
			local player, distance = pickTarget(group, from)
			local root = if player ~= nil then getRoot(player) else nil
			return player, if root ~= nil then root.Position else nil, distance
		end,
		playersInZone = function(zone: BossAI.Zone)
			local inside: { Player } = {}
			for _, player in group.players do
				local root = getRoot(player)
				if
					player.Parent == Players
					and root ~= nil
					and HealthService.isTargetable(player)
					and horizontalDistance(root.Position, Vector3.new(zone.x, 0, zone.z)) <= zone.radius
				then
					table.insert(inside, player)
				end
			end
			return inside
		end,
		damagePlayer = function(player: Player, amount: number)
			HealthService.damage(player, amount)
		end,
		spawnAdd = function(typeId: string, position: Vector3)
			EnemyService.spawn(group.id, typeId, position)
		end,
		countEnemies = function()
			return EnemyService.countEnemies(group.id)
		end,
	}
end

local function stepEnemy(group: Group, enemy: Enemy, dt: number, now: number)
	local bossDef = enemy.bossDef
	if enemy.boss ~= nil and bossDef ~= nil then
		BossAI.step(enemy, enemy.boss, bossDef, bossContext(group), dt, now)
		enemy.position = clampToBounds(group.bounds, enemy.position)
		return
	end
	if enemy.state == "windup" then
		if now >= enemy.stateEnd then
			-- Le coup part : touche seulement si la cible est encore ciblable et pas trop loin (sinon c'est raté, le joueur a esquivé ou reculé).
			local target = enemy.target
			local root = if target ~= nil then getRoot(target) else nil
			if
				target ~= nil
				and root ~= nil
				and HealthService.isTargetable(target)
				and horizontalDistance(root.Position, enemy.position) <= enemy.def.attackRange * HIT_TOLERANCE
			then
				HealthService.damage(target, enemy.def.damage)
			end
			enemy.target = nil
			enemy.state = "recover"
			enemy.stateEnd = now + math.max(0.2, enemy.def.attackInterval - enemy.def.windup)
		end
		return
	end
	if enemy.state == "recover" then
		if now >= enemy.stateEnd then
			enemy.state = "chase"
		end
		return
	end

	-- Poursuite en ligne droite vers le joueur debout le plus proche.
	local target, distance = pickTarget(group, enemy.position)
	local root = if target ~= nil then getRoot(target) else nil
	if target == nil or root == nil then
		return
	end
	local toTarget = Vector3.new(root.Position.X - enemy.position.X, 0, root.Position.Z - enemy.position.Z)
	if toTarget.Magnitude > 0.001 then
		enemy.yaw = math.atan2(-toTarget.X, -toTarget.Z)
	end
	if distance <= enemy.def.attackRange * 0.9 then
		enemy.state = "windup"
		enemy.stateEnd = now + enemy.def.windup
		enemy.target = target
		return
	end
	local stepLength = math.min(enemy.def.speed * dt, math.max(0, distance - enemy.def.attackRange * 0.8))
	if stepLength > 0 and toTarget.Magnitude > 0.001 then
		enemy.position = clampToBounds(group.bounds, enemy.position + toTarget.Unit * stepLength)
	end
end

local function tick(dt: number)
	local now = os.clock()
	for groupId, group in groups do
		-- Plus aucun joueur du groupe sur le serveur : l'expédition est abandonnée, on libère le groupe (pas de simulation sans fin).
		local present = false
		for _, player in group.players do
			if player.Parent == Players then
				present = true
				break
			end
		end
		if not present then
			groups[groupId] = nil
			continue
		end
		-- Une erreur sur UN ennemi ne fige ni les autres ni l'instantané envoyé aux joueurs.
		for enemyId, enemy in group.enemies do
			local ok, err = pcall(stepEnemy, group, enemy, dt, now)
			if not ok then
				if enemy.boss ~= nil then
					-- Jamais supprimer le boss sur une erreur (ce serait une fausse victoire) : on le garde, on journalise (au plus une fois par seconde),
					-- et l'expédition finit par le temps écoulé si l'erreur persiste.
					if now - lastBossWarn >= 1 then
						lastBossWarn = now
						warn(`[EnemyService] groupe {groupId}, erreur du boss : {err}`)
					end
				else
					warn(`[EnemyService] groupe {groupId}, ennemi {enemyId} supprimé : {err}`)
					group.enemies[enemyId] = nil
				end
			end
		end
		sendSnapshot(group)
	end
end

-- À appeler après Remotes.create() et HealthService.start().
function EnemyService.start()
	if started then
		return
	end
	started = true
	snapshotRemote = Remotes.get(Remotes.Names.EnemySnapshot)
	task.spawn(function()
		while true do
			local dt = task.wait(TICK)
			if next(groups) ~= nil then
				tick(math.min(dt, 0.3)) -- un gros lag ne téléporte pas les ennemis
			end
		end
	end)
end

return EnemyService
