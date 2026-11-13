--!strict

-- Règles PURES de la récompense de connexion, partagées serveur / client. Aucune écriture hors de la table `state` passée en argument (data.daily). Le serveur est la seule autorité :
-- le client ne fait qu'afficher. Le jour est le numéro de jour UTC calculé par le serveur (os.time()), jamais une valeur du client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)

local DailyRules = {}

export type State = {
	next: number, -- jour du cycle à réclamer (1 à cycleLength) ; ne recule JAMAIS quand un jour est raté (pause sans perte)
	last: number, -- numéro de jour UTC de la dernière réclamation (0 = jamais)
}

local DAY = 86400

function DailyRules.newState(): State
	return { next = 1, last = 0 }
end

function DailyRules.dayNumber(now: number): number
	return math.floor(now / DAY)
end

-- Secondes avant minuit UTC (la prochaine réclamation).
function DailyRules.secondsToNextDay(now: number): number
	return (DailyRules.dayNumber(now) + 1) * DAY - now
end

-- Peut-on réclamer aujourd'hui ? Une seule fois par jour UTC ; une horloge qui reculerait (last dans le futur) refuse aussi.
function DailyRules.canClaim(state: State, now: number): boolean
	return DailyRules.dayNumber(now) > state.last
end

-- Récompense du jour à réclamer, nil si l'état est invalide.
function DailyRules.rewardAt(day: number): DailyReward.Reward?
	return DailyReward.Days[day]
end

-- Note la réclamation (à appeler APRÈS le versement, dans la même section sans yield).
function DailyRules.markClaimed(state: State, now: number)
	state.last = DailyRules.dayNumber(now)
	state.next = if state.next >= DailyReward.cycleLength then 1 else state.next + 1
end

-- Pièces d'un élément « coins » : `minutes` de revenu actuel, minimum pour les débutants, plafonné à une part du seuil du Rebirth en cours. Jamais NaN ni négatif.
function DailyRules.coinsFor(part: DailyReward.Part, incomePerSecond: number, rebirthThreshold: number): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	local amount = math.max(DailyReward.coinsFloor, math.floor(income * 60 * (part.minutes or 0)))
	local cap = math.floor(rebirthThreshold * DailyReward.maxShareOfThreshold)
	if cap >= DailyReward.coinsFloor then
		amount = math.min(amount, cap)
	end
	return amount
end

-- Ordre de rareté de la relique GARANTIE du jour 7 : celui de la meilleure relique possédée (nil = aucune) moins `offset` crans, borné entre 1 (la plus basse) et `maxOrder`.
-- Sans relique, on offre la rareté la plus basse. Un ordre NaN ou invalide est traité comme « aucune relique ».
function DailyRules.guaranteedOrder(bestOrder: number?, offset: number, maxOrder: number): number
	local best = if type(bestOrder) == "number"
			and bestOrder == bestOrder
			and bestOrder >= 1
		then math.floor(bestOrder)
		else 1
	return math.clamp(best - offset, 1, math.max(1, maxOrder))
end

return DailyRules
