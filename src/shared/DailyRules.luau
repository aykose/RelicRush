--!strict

-- Règles PURES de la récompense de connexion, partagées serveur / client. Aucune écriture hors de la table `state` passée en argument (data.daily). Le serveur est la seule autorité :
-- le client ne fait qu'afficher. Le jour est le numéro de jour UTC calculé par le serveur (os.time()), jamais une valeur du client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)

local DailyRules = {}

export type State = {
	next: number, -- jour du cycle à réclamer (1 à cycleLength) ; ne recule JAMAIS quand un jour est raté (pause sans perte)
	last: number, -- numéro de jour UTC de la dernière réclamation (0 = jamais)
	boost: number, -- récompenses « Bon retour » encore à réclamer (0 = aucune)
	boostDay: number, -- numéro de jour UTC du dernier déclenchement du « Bon retour » (0 = jamais) : sert au délai entre deux boosts
}

local DAY = 86400

function DailyRules.newState(): State
	return { next = 1, last = 0, boost = 0, boostDay = 0 }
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

-- Jours ENTIERS ratés depuis la dernière réclamation : réclamée hier = 0, avant-hier = 1... Jamais réclamée (profil neuf) = 0 (un nouveau joueur n'est pas « de retour »).
function DailyRules.missedDays(state: State, now: number): number
	if state.last <= 0 then
		return 0
	end
	return math.max(0, DailyRules.dayNumber(now) - state.last - 1)
end

-- Le « Bon retour » démarre-t-il à la prochaine réclamation ? Absence assez longue, aucun boost déjà en cours, et le dernier déclenchement date d'assez longtemps.
function DailyRules.startsBoost(state: State, now: number): boolean
	local config = DailyReward.Comeback
	if state.boost > 0 or DailyRules.missedDays(state, now) < config.minMissedDays then
		return false
	end
	return state.boostDay <= 0 or DailyRules.dayNumber(now) - state.boostDay >= config.cooldownDays
end

-- Nombre de récompenses boostées qui attendent le joueur MAINTENANT (celles en cours, ou toutes celles du boost qui démarre à la prochaine réclamation). Sert à l'affichage et au calcul.
function DailyRules.pendingBoost(state: State, now: number): number
	if state.boost > 0 then
		return state.boost
	end
	return if DailyRules.startsBoost(state, now) then DailyReward.Comeback.claims else 0
end

-- Multiplicateur de la PROCHAINE réclamation (1 sans boost). Pur : n'écrit rien ; l'écriture se fait par commitBoost une fois le versement réussi.
function DailyRules.claimMultiplier(state: State, now: number): number
	return if DailyRules.pendingBoost(state, now) > 0 then DailyReward.Comeback.multiplier else 1
end

-- Élément multiplié (pièces, Fragments, tickets, potion) ; les caisses et tout élément inconnu restent identiques. Rend une COPIE.
function DailyRules.scaledPart(part: DailyReward.Part, multiplier: number): DailyReward.Part
	local copy: DailyReward.Part = table.clone(part)
	if multiplier == multiplier and multiplier > 1 then
		if part.kind == "coins" or part.kind == "luck" then
			copy.minutes = (part.minutes or 0) * multiplier
		elseif part.kind == "fragments" or part.kind == "tickets" then
			copy.count = (part.count or 0) * multiplier
		end
	end
	return copy
end

-- Récompense du jour du cycle avec le multiplicateur de la réclamation (copie ; nil si le jour est invalide).
function DailyRules.rewardFor(day: number, multiplier: number): DailyReward.Reward?
	local base = DailyReward.Days[day]
	if base == nil then
		return nil
	end
	local parts: { DailyReward.Part } = {}
	for _, part in base.parts do
		table.insert(parts, DailyRules.scaledPart(part, multiplier))
	end
	return { parts = parts }
end

-- Écrit le boost APRÈS un versement réussi (même section sans yield) : démarre le « Bon retour » si `started`, puis consomme une récompense boostée.
function DailyRules.commitBoost(state: State, now: number, started: boolean)
	if started then
		state.boost = DailyReward.Comeback.claims
		state.boostDay = DailyRules.dayNumber(now)
	end
	if state.boost > 0 then
		state.boost -= 1
	end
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

return DailyRules
