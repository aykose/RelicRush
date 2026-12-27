--!strict

-- Gestes de la pioche : courbes pures, sans Roblox, testées par Lune. PickaxeView les applique au corps.
-- 2026-12-27 : tout est refait en plus souple (élan, impact, temps d'arrêt, retour). Le contact arrive un peu APRÈS le clic :
-- PitView et CombatFx attendent ce moment (contactDelay) pour la fissure, la casse et les étincelles.

local SwingRules = {}

SwingRules.CONTACT = 0.36 -- part du coup avant l'impact (élan compris)
SwingRules.IMPACT_HOLD = 0.1 -- part du coup où la pioche reste dans le bloc
SwingRules.RETURN_END = 0.94 -- la pioche est revenue en haut un peu avant la fin
SwingRules.WINDUP = 1.3 -- force de l'élan (recul avant de frapper)
SwingRules.MAX_DURATION = 0.5 -- s : une pioche lente ne donne pas un geste mou
SwingRules.MIN_AMPLITUDE = 0.55
SwingRules.FADE_IN = 0.12 -- s
SwingRules.HOLD = 0.35 -- s : temps pendant lequel la pioche reste levée après le dernier coup
SwingRules.FADE_OUT = 0.35 -- s

SwingRules.ATTACK_DURATION = 0.74 -- s : plus court que l'attente entre deux coups (Combat.Player.attackInterval)
SwingRules.ATTACK_CONTACT = 0.36
SwingRules.POWER_DURATION = 1 -- s
SwingRules.POWER_CONTACT = 0.44
SwingRules.SPIN_START = 0.16 -- part du geste passée à prendre l'élan
SwingRules.SPIN_END = 0.78 -- part du geste où le tour est fini ; ensuite la pioche revient en garde
SwingRules.COIL = 0.06 -- tour en arrière pendant l'élan
SwingRules.OVERSHOOT = 0.03 -- tour en trop, rattrapé en douceur
SwingRules.BLEND = 0.12 -- s pour passer d'un geste au suivant sans saut

function SwingRules.smooth(value: number): number
	local k = math.clamp(value, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Durée d'un coup pour une cadence donnée (coups par seconde) : jamais plus longue que l'attente entre deux coups.
function SwingRules.duration(speed: number): number
	return math.min(SwingRules.MAX_DURATION, 1 / math.max(0.1, speed))
end

-- Hauteur de la levée : une pioche rapide lève moins haut, donc les bras ne s'affolent pas (même vitesse de mouvement à tous les niveaux).
function SwingRules.amplitude(duration: number): number
	return math.clamp(duration / SwingRules.MAX_DURATION, SwingRules.MIN_AMPLITUDE, 1)
end

-- Secondes entre le départ du geste et le contact : fissure, casse, étincelles et son attendent ce moment.
function SwingRules.contactDelay(duration: number, contact: number?): number
	return duration * (contact or SwingRules.CONTACT)
end

-- 0 = pioche levée, 1 = impact, un peu négatif = élan. `elapsed` : secondes depuis le début du coup.
function SwingRules.strike(elapsed: number, duration: number, contact: number?): number
	local t = math.clamp(elapsed / duration, 0, 1)
	local hit = contact or SwingRules.CONTACT
	if t <= hit then
		local k = t / hit
		return k * k * ((SwingRules.WINDUP + 1) * k - SwingRules.WINDUP)
	end
	local held = hit + SwingRules.IMPACT_HOLD
	if t <= held then
		return 1 - 0.05 * math.sin((t - hit) / SwingRules.IMPACT_HOLD * math.pi) -- petit rebond
	end
	return 1 - SwingRules.smooth((t - held) / (SwingRules.RETURN_END - held))
end

-- Coup circulaire : part du tour déjà faite. Recul (élan), tour souple, léger dépassement, puis exactement 1.
function SwingRules.spin(elapsed: number, duration: number): number
	local t = math.clamp(elapsed / duration, 0, 1)
	if t < SwingRules.SPIN_START then
		return -SwingRules.COIL * SwingRules.smooth(t / SwingRules.SPIN_START)
	elseif t < SwingRules.SPIN_END then
		local k = SwingRules.smooth((t - SwingRules.SPIN_START) / (SwingRules.SPIN_END - SwingRules.SPIN_START))
		return -SwingRules.COIL + (1 + SwingRules.OVERSHOOT + SwingRules.COIL) * k
	end
	return 1 + SwingRules.OVERSHOOT * (1 - SwingRules.smooth((t - SwingRules.SPIN_END) / (1 - SwingRules.SPIN_END)))
end

-- Coup circulaire : 1 = bras et pioche tendus, 0 = en garde.
function SwingRules.reach(elapsed: number, duration: number): number
	local t = elapsed / duration
	local back = (t - SwingRules.SPIN_END) / (1 - SwingRules.SPIN_END)
	return math.min(SwingRules.smooth(t / 0.24), 1 - SwingRules.smooth(back))
end

-- Pouvoir : hauteur du saut (0 à 1), retombé pile au contact.
function SwingRules.hop(elapsed: number, duration: number): number
	local from = 0.1
	local k = math.clamp((elapsed / duration - from) / (SwingRules.POWER_CONTACT - from), 0, 1)
	return 4 * k * (1 - k)
end

-- Poids de l'animation sur le corps (0 = marche normale). `sinceStart` : depuis la sortie de la pioche, `sinceHit` : depuis le dernier coup.
function SwingRules.weight(sinceStart: number, sinceHit: number, duration: number): number
	local fadeIn = SwingRules.smooth(sinceStart / SwingRules.FADE_IN)
	local fadeOut = 1 - SwingRules.smooth((sinceHit - duration - SwingRules.HOLD) / SwingRules.FADE_OUT)
	return math.min(fadeIn, fadeOut)
end

function SwingRules.finished(sinceHit: number, duration: number): boolean
	return sinceHit >= duration + SwingRules.HOLD + SwingRules.FADE_OUT
end

return SwingRules
