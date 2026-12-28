--!strict

-- Potions de chance de SERVEUR : état en mémoire (fin d'effet en os.time(), multiplicateur). Une potion achetée prolonge la durée (jamais la puissance) ; le multiplicateur de chance de
-- rareté est plafonné par Config/Boosts. Le tapis lit `rarityLuck()` à chaque spawn. L'état n'est PAS sauvegardé (un redémarrage de serveur l'arrête : sans risque, le temps acheté
-- est perdu seulement si le serveur ferme). La fin d'effet est publiée en attribut de Workspace (LuckBoostUntil) pour l'affichage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)

local BoostService = {}

local activeUntil = 0
local multiplier = 1
-- Chance d'ÉVÉNEMENT de serveur (pluie de météorites) : additive avec la potion (Config/Boosts : x2 + x2 = x3), jamais multiplicative.
local eventLuck = 1
local eventUntil = 0

-- Multiplicateur de chance de rareté actuellement actif (1 si aucune potion).
function BoostService.rarityLuck(): number
	local now = os.time()
	local total = 1
	if now < activeUntil then
		total += math.max(multiplier, 1) - 1
	end
	if now < eventUntil then
		total += math.max(eventLuck, 1) - 1
	end
	total += NewYearRules.luckMultiplier(EventClock.now()) - 1
	return math.clamp(total, 1, Boosts.Rules.maxMultiplier)
end

-- Chance d'un événement de serveur jusqu'à `untilTime` (os.time()) ; factor 1 ou untilTime 0 l'arrête. Appelé par EventService seulement.
function BoostService.setEventLuck(factor: number, untilTime: number)
	eventLuck = factor
	eventUntil = untilTime
end

-- Active ou prolonge l'effet. Rend la nouvelle fin d'effet (os.time()).
-- `maxRemainingMinutes` (optionnel) : la fin d'effet ne dépasse jamais now + ce plafond. Les sources GRATUITES (récompense de connexion) s'en servent pour ne pas empiler des heures de chance
-- qui dévalueraient les potions payantes ; les potions payantes ne passent pas de plafond.
function BoostService.activate(minutes: number, factor: number, maxRemainingMinutes: number?): number
	local now = os.time()
	local base = math.max(activeUntil, now)
	activeUntil = base + math.floor(minutes * 60)
	if maxRemainingMinutes ~= nil then
		activeUntil = math.max(base, math.min(activeUntil, now + math.floor(maxRemainingMinutes * 60)))
	end
	multiplier = math.max(if now < base then multiplier else 1, factor)
	workspace:SetAttribute("LuckBoostUntil", activeUntil)
	return activeUntil
end

return BoostService
