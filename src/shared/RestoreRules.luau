--!strict

-- Règles PURES de l'Atelier de restauration (refonte 2026-12-19, section 5) : durée, état d'une table, prix de l'instantané, achats.
-- Rien ici ne tire de hasard : la Gangue arrive avec sa rareté déjà décidée par le serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Restore = require(ReplicatedStorage.Shared.Config.Restore)

export type Job = {
	gangueId: string,
	startedAt: number, -- os.time() côté serveur
	duration: number, -- secondes, figées au moment de la pose (une amélioration achetée ensuite n'accélère pas un travail en cours)
}

local RestoreRules = {}

-- Multiplicateur de vitesse : niveau d'amélioration x pass éventuel.
function RestoreRules.speed(speedLevel: number, hasPass: boolean): number
	local level = Restore.SpeedLevels[math.clamp(speedLevel, 1, #Restore.SpeedLevels)]
	return level.factor * (if hasPass then Restore.Rules.passSpeedFactor else 1)
end

-- Durée de restauration d'une Gangue de cette taille. `first` = toute première Gangue du joueur (tutoriel).
function RestoreRules.duration(size: string, speedLevel: number, hasPass: boolean, first: boolean?): number
	if first then
		return Restore.Rules.tutorialSeconds
	end
	local base = Restore.Durations[size] or Restore.Durations.small
	return math.max(1, math.ceil(base / RestoreRules.speed(speedLevel, hasPass)))
end

function RestoreRules.remaining(job: Job, now: number): number
	return math.max(0, job.startedAt + job.duration - now)
end

function RestoreRules.isDone(job: Job, now: number): boolean
	return RestoreRules.remaining(job, now) <= 0
end

-- Prix en Robux de l'instantané pour ce temps restant (0 = déjà fini, rien à vendre).
function RestoreRules.instantRobux(remaining: number): number
	if remaining <= 0 then
		return 0
	end
	for _, tier in Restore.Rules.instantTiers do
		if remaining <= tier.upTo then
			return tier.robux
		end
	end
	return Restore.Rules.instantMaxRobux
end

-- Prix de la table suivante (nil = maximum atteint). `owned` = tables déjà possédées.
function RestoreRules.nextTablePrice(owned: number, coinScale: number): number?
	if owned >= Restore.Tables.maxCount then
		return nil
	end
	local price = Restore.Tables.prices[owned - Restore.Tables.startCount + 1]
	if price == nil then
		return nil
	end
	return price * coinScale
end

function RestoreRules.nextSpeedPrice(speedLevel: number, coinScale: number): number?
	local nextLevel = Restore.SpeedLevels[speedLevel + 1]
	if nextLevel == nil then
		return nil
	end
	return nextLevel.price * coinScale
end

-- Première table libre (1..owned), ou nil si toutes sont occupées. `jobs` : index de table -> travail en cours.
function RestoreRules.freeTable(jobs: { [number]: Job? }, owned: number): number?
	for index = 1, owned do
		if jobs[index] == nil then
			return index
		end
	end
	return nil
end

return RestoreRules
