--!strict

-- Coup de pioche (2026-12-23) : courbes pures de l'animation de creusage, sans Roblox, testées par Lune. PickaxeView les applique au corps.
-- Le coup part AU MOMENT du clic (l'impact doit coller à la fissure du bloc), puis la pioche remonte et reste prête pour le suivant.

local SwingRules = {}

SwingRules.STRIKE = 0.28 -- part du coup passée à descendre ; le reste sert à remonter
SwingRules.MAX_DURATION = 0.42 -- s : une pioche lente ne donne pas un geste mou
SwingRules.FADE_IN = 0.06 -- s
SwingRules.HOLD = 0.35 -- s : temps pendant lequel la pioche reste levée après le dernier coup
SwingRules.FADE_OUT = 0.25 -- s

-- Durée d'un coup pour une cadence donnée (coups par seconde) : jamais plus longue que l'attente entre deux coups.
function SwingRules.duration(speed: number): number
	return math.min(SwingRules.MAX_DURATION, 1 / math.max(0.1, speed))
end

-- 0 = pioche levée, 1 = impact. `elapsed` : secondes depuis le début du coup.
function SwingRules.strike(elapsed: number, duration: number): number
	local t = math.clamp(elapsed / duration, 0, 1)
	if t < SwingRules.STRIKE then
		local k = t / SwingRules.STRIKE
		return k * k -- accélère vers le bloc
	end
	local k = (t - SwingRules.STRIKE) / (1 - SwingRules.STRIKE)
	return 1 - k * k * (3 - 2 * k)
end

-- Poids de l'animation sur le corps (0 = marche normale). `sinceStart` : depuis la sortie de la pioche, `sinceHit` : depuis le dernier coup.
function SwingRules.weight(sinceStart: number, sinceHit: number, duration: number): number
	local fadeIn = math.clamp(sinceStart / SwingRules.FADE_IN, 0, 1)
	local fadeOut = 1 - math.clamp((sinceHit - duration - SwingRules.HOLD) / SwingRules.FADE_OUT, 0, 1)
	return math.min(fadeIn, fadeOut)
end

function SwingRules.finished(sinceHit: number, duration: number): boolean
	return sinceHit >= duration + SwingRules.HOLD + SwingRules.FADE_OUT
end

return SwingRules
