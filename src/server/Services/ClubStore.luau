--!strict

-- Stockage des Clubs, partagé par TOUS les serveurs. Deux DataStores : un Club par clé, et la liste des Clubs ouverts triée par dernière activité.
-- Toute écriture passe par UpdateAsync : deux serveurs ne s'effacent jamais l'un l'autre.
-- Studio : en mémoire (l'accès aux DataStores y est coupé, et un test ne touche jamais aux vrais Clubs).
-- shortcut: les UserId des membres ne sont pas déclarés à Roblox (limite par clé) ; une demande d'effacement d'un joueur se traite à la main.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local ClubRules = require(game:GetService("ReplicatedStorage").Shared.ClubRules)

type Club = ClubRules.Club

local STUDIO = RunService:IsStudio()
local CLUBS, LISTED = "Clubs_v1", "ClubsOpen_v1"

-- Jamais la copie gardée par Roblox : périmée, elle ferait croire qu'un nouveau membre a été exclu.
local FRESH = Instance.new("DataStoreGetOptions")
FRESH.UseCache = false

local ClubStore = {}

local memory: { [string]: string } = {} -- Studio : JSON, comme le vrai (jamais la même table des deux côtés)
local memoryListed: { [string]: number } = {}

local function guard<T...>(what: string, action: () -> T...): (boolean, T...)
	local results = table.pack(pcall(action))
	if not results[1] then
		warn(`[ClubStore] {what} : {results[2]}`)
		return false, nil :: any
	end
	return (table.unpack :: any)(results, 1, results.n) -- jamais « unpack(...) :: any » : ce cast ne garde que la première valeur
end

-- (true, Club ou nil) ou (false) si Roblox ne répond pas.
function ClubStore.read(id: string): (boolean, Club?)
	return guard("lecture " .. id, function(): Club?
		if STUDIO then
			return if memory[id] ~= nil then HttpService:JSONDecode(memory[id]) else nil
		end
		return (DataStoreService:GetDataStore(CLUBS):GetAsync(id, FRESH)) :: any
	end)
end

-- `transform` reçoit le Club (ou nil) et rend ce qu'il faut écrire (nil = ne rien écrire). Il peut être appelé plusieurs fois : aucun effet de bord.
-- Rend (true, Club écrit ou nil) ou (false).
function ClubStore.update(id: string, transform: (Club?) -> Club?): (boolean, Club?)
	return guard("écriture " .. id, function(): Club?
		if STUDIO then
			local written = transform(if memory[id] ~= nil then HttpService:JSONDecode(memory[id]) else nil)
			if written ~= nil then
				memory[id] = HttpService:JSONEncode(written)
			end
			return written
		end
		local written: Club? = nil
		DataStoreService:GetDataStore(CLUBS):UpdateAsync(id, function(current: any)
			written = transform(current)
			return written
		end)
		return written
	end)
end

function ClubStore.remove(id: string)
	guard("effacement " .. id, function()
		if STUDIO then
			memory[id] = nil
		else
			DataStoreService:GetDataStore(CLUBS):RemoveAsync(id)
		end
	end)
end

-- `at` : heure de la dernière activité ; nil = retirer de la liste (fermé, plein ou effacé).
function ClubStore.list(id: string, at: number?)
	guard("liste " .. id, function()
		if STUDIO then
			memoryListed[id] = at
		elseif at ~= nil then
			DataStoreService:GetOrderedDataStore(LISTED):SetAsync(id, at)
		else
			DataStoreService:GetOrderedDataStore(LISTED):RemoveAsync(id)
		end
	end)
end

-- Identifiants des Clubs ouverts, le plus actif d'abord.
function ClubStore.listed(limit: number): (boolean, { string }?)
	return guard("lecture de la liste", function(): { string }?
		local ids: { string } = {}
		if STUDIO then
			for id in memoryListed do
				table.insert(ids, id)
			end
			table.sort(ids, function(a, b)
				return memoryListed[a] > memoryListed[b]
			end)
			return table.move(ids, 1, math.min(limit, #ids), 1, {})
		end
		for _, entry in DataStoreService:GetOrderedDataStore(LISTED):GetSortedAsync(false, limit):GetCurrentPage() do
			table.insert(ids, entry.key)
		end
		return ids
	end)
end

return ClubStore
