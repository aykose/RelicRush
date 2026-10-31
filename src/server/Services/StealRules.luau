--!strict

-- Règles du vol, en fonctions pures (aucun accès au jeu) pour pouvoir les tester sans deuxième joueur. Le serveur
-- (StealService) construit le contexte à partir de SES données et appelle check ; le client n'y a aucune part.
-- check rend la clé de traduction du premier refus, ou nil si le vol est permis. L'ordre des tests compte : les refus
-- « de principe » viennent avant les protections, pour que le message soit le plus utile au joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)

export type Context = {
	now: number, -- os.time()
	thiefStealTimes: { number }, -- horodatages (os.time) des vols réussis de ce voleur
	thiefIsVictim: boolean,
	thiefIsCarrying: boolean,
	thiefStunned: boolean, -- étourdi par un filet
	thiefShielded: boolean, -- le voleur est lui-même sous alarme : on ne vole pas à l'abri
	thiefSuspicious: boolean, -- violation de mouvement récente (garde de mouvement)
	victimBeingRobbed: boolean, -- un port est déjà en cours contre cette victime
	relicLocked: boolean, -- déjà visée ou déjà volée par quelqu'un
	slotOpen: boolean, -- vitrine ouverte (les coffres ne sont jamais volables)
	distance: number, -- voleur - socle, en studs (NaN refuse)
	victimSessionAge: number, -- secondes depuis l'arrivée de la victime sur le serveur
	victimPlayTime: number, -- secondes de jeu cumulées de la victime
	victimProtectedUntil: number, -- os.time jusqu'auquel elle est protégée (0 = jamais volée)
	victimShielded: boolean, -- alarme active
}

local StealRules = {}

-- Nombre de vols réussis dans la fenêtre glissante.
function StealRules.recentCount(times: { number }, now: number): number
	local count = 0
	for _, time in times do
		if now - time < Settings.Steal.windowSeconds then
			count += 1
		end
	end
	return count
end

-- Retire les horodatages sortis de la fenêtre (garde la table petite).
function StealRules.prune(times: { number }, now: number)
	for index = #times, 1, -1 do
		if now - times[index] >= Settings.Steal.windowSeconds then
			table.remove(times, index)
		end
	end
end

function StealRules.check(ctx: Context): string?
	if ctx.thiefIsVictim then
		return "err.steal.own"
	end
	if ctx.thiefStunned then
		return "err.steal.stunned"
	end
	if ctx.thiefSuspicious then
		return "err.steal.suspicious"
	end
	if ctx.thiefShielded then
		return "err.steal.thiefAlarm"
	end
	if ctx.thiefIsCarrying or ctx.relicLocked then
		return "err.steal.busy"
	end
	if not ctx.slotOpen then
		return "err.steal.vault"
	end
	-- Écrit en positif : une distance NaN fait échouer la comparaison, donc le refus est le comportement par défaut.
	if not (ctx.distance <= Settings.Steal.range) then
		return "err.tooFar"
	end
	if ctx.victimSessionAge < Settings.Steal.arrivalProtection then
		return "err.steal.protected"
	end
	if ctx.victimPlayTime < Settings.Steal.newPlayerMinutes * 60 then
		return "err.steal.newPlayer"
	end
	if ctx.now < ctx.victimProtectedUntil or ctx.victimBeingRobbed then
		return "err.steal.protected"
	end
	if ctx.victimShielded then
		return "err.steal.alarm"
	end
	if StealRules.recentCount(ctx.thiefStealTimes, ctx.now) >= Settings.Steal.maxPerWindow then
		return "err.steal.limit"
	end
	return nil
end

return StealRules
