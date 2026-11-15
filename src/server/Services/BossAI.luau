--!strict

-- Cerveau d'un boss (Anubis, le Conservateur Fantôme...) : ses données viennent de Combat.Bosses : une machine à états appelée par EnemyService à chaque pas de simulation. Anubis poursuit le joueur debout le plus proche, puis
-- choisit une attaque parmi celles dont le délai est écoulé. Chaque attaque est ANNONCÉE : une zone rouge est publiée aux clients pendant `telegraph`
-- secondes (le joueur peut en sortir ou esquiver), puis les dégâts sont appliqués aux joueurs encore dans la zone, via HealthService (jamais ailleurs).
-- Attaques : « slam » (zone sur la position du joueur visé), « sweep » (grande zone autour du boss), « summon » (fait apparaître des scarabées). À moins de
-- 50 % de vie (phase 2) il va plus vite et enchaîne plus souvent. Tout est serveur ; ce module ne connaît ni les Remotes ni le client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)

export type Zone = { x: number, z: number, radius: number }

export type State = {
	ready: { [string]: number }, -- os.clock() à partir duquel chaque attaque est de nouveau disponible
	attack: Combat.BossAttack?, -- attaque annoncée en cours
	impactAt: number,
	zone: Zone?,
	recoverUntil: number, -- après un coup, le boss souffle un instant
}

-- Ce dont le boss a besoin du monde, fourni par EnemyService (le boss ne le connaît pas directement).
export type Context = {
	nearestTarget: (Vector3) -> (Player?, Vector3?, number), -- joueur debout le plus proche : joueur, position, distance horizontale
	playersInZone: (Zone) -> { Player },
	damagePlayer: (Player, number) -> (),
	spawnAdd: (string, Vector3) -> (),
	countEnemies: () -> number,
}

local RECOVER = 0.7 -- pause après une attaque
local STOP_DISTANCE = 4.5 -- le boss s'arrête à cette distance (centre à centre) : à portée de la mêlée du joueur (6 studs)

local BossAI = {}

function BossAI.newState(): State
	return { ready = {}, attack = nil, impactAt = 0, zone = nil, recoverUntil = 0 }
end

-- Choisit une attaque disponible qui a du sens vu la situation.
local function chooseAttack(
	boss: Combat.BossDef,
	state: State,
	now: number,
	targetDistance: number,
	enemyCount: number
): Combat.BossAttack?
	local options: { Combat.BossAttack } = {}
	for _, attack in boss.attacks do
		if now >= (state.ready[attack.id] or 0) then
			local useful = true
			if attack.id == "summon" then
				useful = enemyCount <= 2
			elseif attack.id == "sweep" then
				useful = targetDistance <= attack.radius + 2
			elseif attack.id == "slam" then
				useful = targetDistance <= 30
			end
			if useful then
				table.insert(options, attack)
			end
		end
	end
	if #options == 0 then
		return nil
	end
	return options[math.random(1, #options)]
end

-- Un pas de simulation du boss. enemy : sa table de données dans EnemyService (position, yaw, health...). Retourne rien : modifie enemy et state.
function BossAI.step(
	enemy: { position: Vector3, yaw: number, health: number, maxHealth: number },
	state: State,
	boss: Combat.BossDef,
	context: Context,
	dt: number,
	now: number
)
	local phase = CombatRules.bossPhase(enemy.health / enemy.maxHealth, boss.phases)

	-- Attaque annoncée en cours : on attend l'impact (le boss reste immobile pendant l'annonce).
	local current = state.attack
	if current ~= nil then
		if now >= state.impactAt then
			state.attack = nil
			local zone = state.zone
			state.zone = nil
			state.recoverUntil = now + RECOVER
			state.ready[current.id] = now + current.cooldown * CombatRules.bossCooldownFactor(phase)
			if current.id == "summon" then
				for index = 1, boss.summonCount do
					local angle = (index / boss.summonCount) * math.pi * 2
					context.spawnAdd(
						boss.summonType,
						enemy.position + Vector3.new(math.cos(angle) * 8, 0, math.sin(angle) * 8)
					)
				end
			elseif zone ~= nil then
				for _, player in context.playersInZone(zone) do
					context.damagePlayer(player, current.damage)
				end
			end
		end
		return
	end
	if now < state.recoverUntil then
		return
	end

	local target, targetPosition, distance = context.nearestTarget(enemy.position)
	if target == nil or targetPosition == nil then
		return
	end
	local toTarget = Vector3.new(targetPosition.X - enemy.position.X, 0, targetPosition.Z - enemy.position.Z)
	if toTarget.Magnitude > 0.001 then
		enemy.yaw = math.atan2(-toTarget.X, -toTarget.Z)
	end

	local attack = chooseAttack(boss, state, now, distance, context.countEnemies())
	if attack ~= nil then
		state.attack = attack
		state.impactAt = now + attack.telegraph
		if attack.id == "slam" then
			state.zone = { x = targetPosition.X, z = targetPosition.Z, radius = attack.radius }
		elseif attack.id == "sweep" then
			state.zone = { x = enemy.position.X, z = enemy.position.Z, radius = attack.radius }
		else
			state.zone = nil -- l'invocation n'a pas de zone : le boss lève les bras (annonce par le drapeau windup)
		end
		return
	end

	-- Aucune attaque prête : le boss se rapproche (plus vite en phase 2) sans jamais monter sur le joueur.
	if distance > STOP_DISTANCE and toTarget.Magnitude > 0.001 then
		local speed = boss.speed * CombatRules.bossSpeedFactor(phase)
		local step = math.min(speed * dt, distance - STOP_DISTANCE)
		enemy.position += toTarget.Unit * step
	end
end

return BossAI
