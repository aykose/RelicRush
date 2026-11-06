--!strict

-- Potions de chance de SERVEUR : état en mémoire (fin d'effet en os.time(), multiplicateur). Une potion achetée prolonge la durée (jamais la puissance) ; le multiplicateur de chance de
-- rareté est plafonné par Config/Boosts. Le tapis lit `rarityLuck()` à chaque spawn. L'état n'est PAS sauvegardé (un redémarrage de serveur l'arrête : sans risque, le temps acheté
-- est perdu seulement si le serveur ferme). La fin d'effet est publiée en attribut de Workspace (LuckBoostUntil) pour l'affichage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)

local BoostService = {}

local activeUntil = 0
local multiplier = 1

-- Multiplicateur de chance de rareté actuellement actif (1 si aucune potion).
function BoostService.rarityLuck(): number
	if os.time() < activeUntil then
		return math.clamp(multiplier, 1, Boosts.Rules.maxMultiplier)
	end
	return 1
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
