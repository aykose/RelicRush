--!strict

-- Règles pures du combat, partagées serveur (qui décide) et client (qui affiche : zone annoncée, barre de recharge). Aucun accès au jeu :
-- tout arrive par argument, donc tout est testable sans joueur. Les comparaisons sont écrites en positif : une valeur NaN refuse toujours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)

local CombatRules = {}

-- Multiplicateur de difficulté pour `players` joueurs dans le groupe (1 = solo).
function CombatRules.healthScale(players: number): number
	local count = math.clamp(math.floor(players), 1, Combat.Expedition.maxPlayers)
	return 1 + Combat.Scaling.hpPerExtraPlayer * (count - 1)
end

function CombatRules.scaledHealth(baseHealth: number, players: number): number
	return math.ceil(baseHealth * CombatRules.healthScale(players))
end

-- Nombre d'ennemis d'une vague de base selon le groupe, plafonné.
function CombatRules.enemyCount(baseCount: number, players: number): number
	local count = math.clamp(math.floor(players), 1, Combat.Expedition.maxPlayers)
	local scaled = math.ceil(baseCount * (1 + Combat.Scaling.countPerExtraPlayer * (count - 1)))
	return math.min(scaled, Combat.Scaling.maxEnemiesPerGroup)
end

-- Le coup au contact touche : la cible est à portée (distance horizontale) ET dans le cône devant l'attaquant.
-- forward : direction du regard (la composante verticale est ignorée).
function CombatRules.inArc(
	origin: Vector3,
	forward: Vector3,
	target: Vector3,
	range: number,
	halfAngleDegrees: number
): boolean
	local toTarget = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local distance = toTarget.Magnitude
	if not (distance <= range) then
		return false
	end
	if distance < 0.001 then
		return true -- sur l'attaquant lui-même
	end
	local flatForward = Vector3.new(forward.X, 0, forward.Z)
	if not (flatForward.Magnitude > 0.001) then
		return false
	end
	local cosine = toTarget.Unit:Dot(flatForward.Unit)
	return cosine >= math.cos(math.rad(halfAngleDegrees))
end

-- Le délai est écoulé (prêt à agir). lastAt = -math.huge si jamais utilisé.
function CombatRules.isReady(now: number, lastAt: number, cooldown: number): boolean
	return now - lastAt >= cooldown
end

-- Le joueur est invulnérable (esquive en cours ou tout juste finie).
function CombatRules.isInvulnerable(now: number, dodgeStartedAt: number): boolean
	return now - dodgeStartedAt < Combat.Player.dodgeInvulnerability
end

-- Dégâts effectivement subis : jamais négatifs, rien pendant l'invulnérabilité, la santé ne passe pas sous 0.
function CombatRules.applyDamage(health: number, damage: number, invulnerable: boolean): number
	if invulnerable or not (damage > 0) then
		return health
	end
	return math.max(0, health - damage)
end

-- Soins : jamais au-delà du maximum, jamais sur un joueur KO (santé 0, il faut le réanimer).
function CombatRules.applyHeal(health: number, heal: number): number
	if not (health > 0) or not (heal > 0) then
		return health
	end
	return math.min(Combat.Player.maxHealth, health + heal)
end

-- Progression de la réanimation d'un joueur KO : elle avance tant qu'un coéquipier debout est à portée, et REPART À ZÉRO dès qu'il s'éloigne.
function CombatRules.reviveProgress(progress: number, dt: number, helped: boolean): number
	if helped and dt > 0 then
		return progress + dt
	end
	return 0
end

-- Phase du boss (1, 2...) selon sa vie restante (0 à 1) : on passe à la phase i dès que la vie tombe à thresholds[i] ou moins.
function CombatRules.bossPhase(healthFraction: number, thresholds: { number }): number
	local phase = 1
	for index = 2, #thresholds do
		if healthFraction <= thresholds[index] then
			phase = index
		end
	end
	return phase
end

-- En phase 2 et plus, le boss enchaîne ses attaques plus vite (délai x0,7 par phase) et se déplace plus vite (+25 % par phase).
function CombatRules.bossCooldownFactor(phase: number): number
	return math.max(0.4, 1 - 0.3 * (phase - 1))
end

function CombatRules.bossSpeedFactor(phase: number): number
	return 1 + 0.25 * (phase - 1)
end

-- Santé rendue à la réanimation.
function CombatRules.reviveHealth(): number
	return math.max(1, math.floor(Combat.Player.maxHealth * Combat.Player.reviveHealthFraction))
end

return CombatRules
