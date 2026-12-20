--!strict

-- Règles pures des expéditions (Fouilles) : qui peut partir, constitution des groupes de la file anonyme, mise à jour après une expédition terminée.
-- Aucun accès au jeu ni à la sauvegarde : tout arrive par argument, donc tout est testable. Partagé serveur (qui décide) et client (qui affiche
-- le délai restant). « Jour » = jour UTC (os.time() // 86400).
--
-- Règle (brief) : 1 expédition GRATUITE par jour ; ensuite un DÉLAI de cooldownSeconds entre deux expéditions, qu'un TICKET permet d'ignorer.
-- Un ticket n'est consommé qu'à la fin VALIDÉE de l'expédition, jamais avant (voir ExpeditionLobbyService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)

export type Digs = {
	freeDay: number, -- numéro du jour de la dernière expédition gratuite
	cooldownUntil: number, -- os.time() avant lequel la prochaine expédition (sans ticket) est refusée
	tickets: number, -- tickets de fouille possédés
	reserved: boolean, -- une expédition est en cours avec un ticket réservé (rien n'est encore consommé)
}

export type Check = {
	ok: boolean,
	kind: string?, -- "free" (gratuite du jour), "ready" (délai écoulé), "ticket" (ticket nécessaire)
	waitSeconds: number, -- secondes restantes avant la prochaine expédition sans ticket (0 si possible)
}

export type Waiting = { id: number, joinedAt: number }

local ExpeditionRules = {}

function ExpeditionRules.dayNumber(now: number): number
	return math.floor(now / 86400)
end

-- Le joueur peut-il partir maintenant ? kind indique comment (la gratuite du jour est toujours préférée, puis le délai écoulé, puis un ticket).
function ExpeditionRules.check(digs: Digs, now: number): Check
	if digs.reserved then
		return { ok = false, kind = nil, waitSeconds = 0 } -- déjà en expédition
	end
	if digs.freeDay ~= ExpeditionRules.dayNumber(now) then
		return { ok = true, kind = "free", waitSeconds = 0 }
	end
	local wait = math.max(0, digs.cooldownUntil - now)
	if wait <= 0 then
		return { ok = true, kind = "ready", waitSeconds = 0 }
	end
	if digs.tickets > 0 then
		return { ok = true, kind = "ticket", waitSeconds = wait }
	end
	return { ok = false, kind = nil, waitSeconds = wait }
end

-- État après une expédition TERMINÉE (validée) : la gratuite du jour est prise, le délai repart, un ticket est consommé s'il a servi.
-- `cooldownFactor` : facteur du délai (pass « Fouilles Plus » : 0,5), 1 par défaut.
function ExpeditionRules.afterCompletion(
	digs: Digs,
	now: number,
	kind: string,
	startedAt: number?,
	cooldownFactor: number?
): Digs
	return {
		-- La gratuite compte pour le jour du DÉPART (une expédition qui franchit minuit ne se trompe pas de jour).
		freeDay = if kind == "free" then ExpeditionRules.dayNumber(startedAt or now) else digs.freeDay,
		cooldownUntil = now + math.floor(Combat.Expedition.cooldownSeconds * (cooldownFactor or 1)),
		tickets = if kind == "ticket" then math.max(0, digs.tickets - 1) else digs.tickets,
		reserved = false,
	}
end

-- Secondes avant le départ forcé de l'équipe qui se forme (porte du Tombeau), depuis l'heure d'entrée en file (temps serveur partagé).
function ExpeditionRules.queueLeft(queuedAt: number, now: number): number
	return math.max(0, math.ceil(Combat.Expedition.queueWaitSeconds - (now - queuedAt)))
end

-- File anonyme : quels joueurs partent maintenant ? waiting est trié par ancienneté (le plus ancien en premier). Un groupe complet part tout de
-- suite ; sinon, quand le plus ancien a attendu queueWaitSeconds, on part avec ce qui est là. Au plus freeArenas groupes, chacun de maxPlayers au plus.
-- Rend la liste des identifiants de chaque groupe à lancer.
function ExpeditionRules.pickGroups(waiting: { Waiting }, now: number, freeArenas: number): { { number } }
	local groups: { { number } } = {}
	local index = 1
	local maxPlayers = Combat.Expedition.maxPlayers
	while index <= #waiting and #groups < freeArenas do
		local remaining = #waiting - index + 1
		local oldest = waiting[index]
		local ready = remaining >= maxPlayers or now - oldest.joinedAt >= Combat.Expedition.queueWaitSeconds
		if not ready then
			break
		end
		local group: { number } = {}
		for offset = 0, math.min(maxPlayers, remaining) - 1 do
			table.insert(group, waiting[index + offset].id)
		end
		table.insert(groups, group)
		index += #group
	end
	return groups
end

return ExpeditionRules
