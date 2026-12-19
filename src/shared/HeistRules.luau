--!strict

-- Règles PURES de la Nuit des Voleurs (refonte 2026-12-19, section 7). Le calendrier ne dépend que de l'heure UTC : serveur et client
-- calculent la même chose sans message réseau, et tous les serveurs sont synchronisés.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

export type Phase = {
	active: boolean,
	warning: boolean, -- la Nuit commence dans moins de warnSeconds
	startsIn: number, -- secondes avant le prochain début (0 si active)
	endsIn: number, -- secondes avant la fin (0 si pas active)
}

local HeistRules = {}

function HeistRules.phase(now: number): Phase
	local config = Social2.Heist
	local position = (now - config.offsetSeconds) % config.periodSeconds
	if position < config.durationSeconds then
		return { active = true, warning = false, startsIn = 0, endsIn = config.durationSeconds - position }
	end
	local startsIn = config.periodSeconds - position
	return { active = false, warning = startsIn <= config.warnSeconds, startsIn = startsIn, endsIn = 0 }
end

function HeistRules.isActive(now: number): boolean
	return HeistRules.phase(now).active
end

-- Prime d'un défenseur qui attrape un voleur au filet pendant la Nuit.
function HeistRules.bounty(defenderIncomePerSecond: number): number
	local config = Social2.Heist
	return math.max(config.bountyMin, math.floor(math.max(0, defenderIncomePerSecond) * config.bountyIncomeSeconds))
end

return HeistRules
