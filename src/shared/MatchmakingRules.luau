--!strict

-- Règles PURES du matchmaking par niveau de Rebirth (partagées serveur / tests ; le client n'en a pas besoin). Un « palier » (bracket) = le nombre d'Ailes actives qu'un joueur a
-- débloquées (Classique seule = palier 1, + Égypte = palier 2...). Dans un même palier, TOUS les joueurs peuvent acheter TOUTES les reliques que le tapis fait apparaître.
-- Aucune lecture de sauvegarde ni appel Roblox ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Wings = require(ReplicatedStorage.Shared.Config.Wings)
local WingRules = require(ReplicatedStorage.Shared.WingRules)

local MatchmakingRules = {}

export type Room = {
	id: string, -- identifiant du serveur (JobId)
	bracket: number,
	count: number, -- joueurs présents au dernier battement
	updated: number, -- os.time() du dernier battement
	code: string?, -- code d'accès d'un serveur réservé (nil = serveur public, joint par JobId)
}

-- Palier d'un niveau de Rebirth : nombre d'Ailes ACTIVES débloquées (au moins 1), sans celles qui gardent les mêmes serveurs (Aztèque).
function MatchmakingRules.bracketFor(rebirths: number): number
	local count = 0
	for _, wing in Wings.List do
		if not wing.sameServers and WingRules.isUnlocked(wing.id, rebirths) then
			count += 1
		end
	end
	return math.max(1, count)
end

-- Ailes que TOUS les joueurs de la liste ont débloquées (celles que le tapis peut faire apparaître sans en frustrer un). Liste vide ou aucune Aile commune : l'Aile de base.
function MatchmakingRules.commonWings(rebirthLevels: { number }): { string }
	local result: { string } = {}
	if #rebirthLevels > 0 then
		for _, wing in Wings.List do
			local everyone = true
			for _, level in rebirthLevels do
				if not WingRules.isUnlocked(wing.id, level) then
					everyone = false
					break
				end
			end
			if everyone then
				table.insert(result, wing.id)
			end
		end
	end
	if #result == 0 then
		table.insert(result, Wings.List[1].id)
	end
	return result
end

-- Choisit l'Aile du prochain spawn parmi les Ailes communes (ordre croissant) : la PLUS RÉCENTE (la dernière) avec la probabilité `newestShare`, les autres se partagent le reste.
-- `roll` : nombre aléatoire dans [0, 1[ (injecté pour les tests).
function MatchmakingRules.pickWing(common: { string }, newestShare: number, roll: number): string
	local count = #common
	if count <= 1 then
		return common[1]
	end
	if roll < newestShare then
		return common[count]
	end
	local others = (roll - newestShare) / math.max(1 - newestShare, 1e-9) -- re-normalisé dans [0, 1[
	return common[math.clamp(math.floor(others * (count - 1)) + 1, 1, count - 1)]
end

-- Serveur où envoyer un joueur de ce palier : même palier, pas plein, battement récent, pas le serveur actuel. On remplit d'abord le plus peuplé (les joueurs se retrouvent).
function MatchmakingRules.pickRoom(
	rooms: { Room },
	bracket: number,
	now: number,
	ttlSeconds: number,
	roomSize: number,
	selfId: string
): Room?
	local best: Room? = nil
	for _, room in rooms do
		if
			room.bracket == bracket
			and room.id ~= selfId
			and room.count < roomSize
			and now - room.updated <= ttlSeconds
		then
			if best == nil or room.count > best.count or (room.count == best.count and room.id < best.id) then
				best = room
			end
		end
	end
	return best
end

return MatchmakingRules
