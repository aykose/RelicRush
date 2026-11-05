--!strict

-- Matchmaking par niveau de Rebirth (brief : « Matchmaking par niveau de Rebirth »). Chaque serveur a un PALIER (MatchmakingRules.bracketFor) : celui de son premier joueur (ou, pour un
-- serveur réservé, celui inscrit dans MemoryStore par le serveur qui l'a réservé). Un joueur d'un autre palier est envoyé vers un serveur du bon palier : un serveur annoncé dans
-- MemoryStore (battement toutes les 30 s, expire seul) ou, à défaut, un NOUVEAU serveur réservé. Ainsi tout le monde sur le tapis peut acheter toutes les reliques qui y passent.
--
-- SÉCURITÉ (audit 2026-11-05) : AUCUNE donnée venant du client n'est crue. Le palier ne vient jamais du TeleportData (falsifiable) : il vient de la sauvegarde du premier joueur ou de
-- MemoryStore (écrit par un serveur) ; le nombre de renvois est compté côté serveur (MemoryStore, par UserId, 2 minutes) ; la place est RÉSERVÉE de façon atomique (UpdateAsync) avant
-- d'envoyer le joueur, donc une rafale d'arrivées ne dépasse pas la capacité. Les amis présents restent ensemble. Le palier du serveur est oublié quand il se vide.
-- Inactif dans Studio et si Settings.Matchmaking.enabled est faux ; chaque appel Roblox est protégé. Non testable dans Studio : à valider sur un jeu publié.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local MatchmakingRules = require(ReplicatedStorage.Shared.MatchmakingRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)

local MatchmakingService = {}

local MAX_HOPS = 2
local HOPS_TTL = 120 -- secondes
local ROOM_ENTRY_TTL = 600 -- un serveur réservé annoncé par son créateur reste lisible 10 minutes
local serverBracket: number? = nil
local sentAway: { [Player]: boolean } = {}

local function enabled(): boolean
	return Settings.Matchmaking.enabled and not RunService:IsStudio()
end

local function getMap(name: string): MemoryStoreSortedMap?
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap(name)
	end)
	return if ok then map else nil
end

-- Code d'accès de CE serveur s'il est réservé (nil pour un serveur public) : inscrit par le serveur qui l'a réservé (clé = PrivateServerId, que le client ne peut pas choisir).
local function ownRoomEntry(): { [string]: any }?
	if game.PrivateServerId == "" then
		return nil
	end
	local rooms = getMap("MatchRooms_v1")
	if rooms == nil then
		return nil
	end
	local ok, value = pcall(function()
		return rooms:GetAsync("room:" .. game.PrivateServerId)
	end)
	return if ok and type(value) == "table" then value else nil
end

local function announce()
	local bracket = serverBracket
	local rooms = getMap("MatchRooms_v1")
	if bracket == nil or rooms == nil then
		return
	end
	local entry = ownRoomEntry()
	pcall(function()
		rooms:SetAsync(game.JobId, {
			bracket = bracket,
			count = #Players:GetPlayers(),
			updated = os.time(),
			code = if entry ~= nil and type(entry.code) == "string" then entry.code else nil,
		}, Settings.Matchmaking.roomTtlSeconds)
	end)
end

local function listRooms(): { MatchmakingRules.Room }
	local list: { MatchmakingRules.Room } = {}
	local rooms = getMap("MatchRooms_v1")
	if rooms == nil then
		return list
	end
	local ok, items = pcall(function()
		return rooms:GetRangeAsync(Enum.SortDirection.Ascending, 100)
	end)
	if not ok or type(items) ~= "table" then
		return list
	end
	for _, item in items do
		local value = item.value
		if
			type(item.key) == "string"
			and string.sub(item.key, 1, 5) ~= "room:"
			and type(value) == "table"
			and type(value.bracket) == "number"
			and type(value.count) == "number"
		then
			table.insert(list, {
				id = item.key,
				bracket = value.bracket,
				count = value.count,
				updated = if type(value.updated) == "number" then value.updated else 0,
				code = if type(value.code) == "string" then value.code else nil,
			})
		end
	end
	return list
end

-- Réserve UNE place dans un serveur annoncé (atomique) : rend false s'il est plein ou a disparu.
local function reserveSeat(room: MatchmakingRules.Room): boolean
	local rooms = getMap("MatchRooms_v1")
	if rooms == nil then
		return false
	end
	local ok, result = pcall(function()
		return rooms:UpdateAsync(room.id, function(value)
			if
				type(value) ~= "table"
				or type(value.count) ~= "number"
				or value.count >= Settings.Matchmaking.roomSize
			then
				return nil -- plein ou disparu : on n'écrit rien
			end
			value.count += 1
			return value
		end, Settings.Matchmaking.roomTtlSeconds)
	end)
	return ok and result ~= nil
end

local function readHops(userId: number): number
	local map = getMap("MatchHops_v1")
	if map == nil then
		return MAX_HOPS -- doute : on ne renvoie pas
	end
	local ok, value = pcall(function()
		return map:GetAsync(tostring(userId))
	end)
	return if ok and type(value) == "number" then value else 0
end

local function addHop(userId: number, hops: number)
	local map = getMap("MatchHops_v1")
	if map ~= nil then
		pcall(function()
			map:SetAsync(tostring(userId), hops + 1, HOPS_TTL)
		end)
	end
end

local function sendTo(player: Player, bracket: number, hops: number)
	local rooms = listRooms()
	local target: MatchmakingRules.Room? = nil
	-- Plusieurs essais : une place prise entre-temps par un autre joueur n'empêche pas de trouver la suivante.
	for _ = 1, 3 do
		local candidate = MatchmakingRules.pickRoom(
			rooms,
			bracket,
			os.time(),
			Settings.Matchmaking.roomTtlSeconds,
			Settings.Matchmaking.roomSize,
			game.JobId
		)
		if candidate == nil then
			break
		end
		if reserveSeat(candidate) then
			target = candidate
			break
		end
		for index, room in rooms do
			if room.id == candidate.id then
				table.remove(rooms, index)
				break
			end
		end
	end
	addHop(player.UserId, hops)
	local ok, err = pcall(function()
		if target ~= nil and target.code ~= nil then
			TeleportService:TeleportToPrivateServer(game.PlaceId, target.code, { player })
		elseif target ~= nil then
			TeleportService:TeleportToPlaceInstance(game.PlaceId, target.id, player)
		else
			-- Nouveau serveur réservé : son créateur inscrit palier et code sous la clé PrivateServerId (jamais dans le TeleportData).
			local code, privateServerId = TeleportService:ReserveServer(game.PlaceId)
			local map = getMap("MatchRooms_v1")
			if map ~= nil then
				map:SetAsync("room:" .. privateServerId, { bracket = bracket, code = code }, ROOM_ENTRY_TTL)
			end
			TeleportService:TeleportToPrivateServer(game.PlaceId, code, { player })
		end
	end)
	if not ok then
		warn(`[MatchmakingService] renvoi impossible pour {player.Name} : {err}`)
		sentAway[player] = nil -- le joueur reste ici ; pas de boucle
	end
end

-- Un ami déjà présent sur ce serveur : on reste ensemble, même si les paliers diffèrent.
local function hasFriendHere(player: Player): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, friends = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and friends then
				return true
			end
		end
	end
	return false
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	if not enabled() then
		return
	end
	local bracket = MatchmakingRules.bracketFor(data.rebirths)
	if serverBracket == nil then
		-- Premier joueur : le palier du serveur vient de la sauvegarde (ou, serveur réservé, de l'entrée écrite par le serveur qui l'a réservé), jamais du client.
		local entry = ownRoomEntry()
		serverBracket = if entry ~= nil and type(entry.bracket) == "number" then entry.bracket else bracket
		announce()
	end
	if bracket == serverBracket or sentAway[player] then
		return
	end
	local hops = readHops(player.UserId)
	if hops >= MAX_HOPS or hasFriendHere(player) then
		return
	end
	sentAway[player] = true
	task.spawn(sendTo, player, bracket, hops)
end

function MatchmakingService.currentBracket(): number?
	return serverBracket
end

function MatchmakingService.init()
	DataService.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		sentAway[player] = nil
		if #Players:GetPlayers() <= 1 then
			serverBracket = nil -- serveur vide : le prochain premier joueur redonne le palier
		end
	end)
end

function MatchmakingService.start()
	if not enabled() then
		return
	end
	task.spawn(function()
		while true do
			task.wait(Settings.Matchmaking.heartbeatSeconds)
			announce()
		end
	end)
	game:BindToClose(function()
		local rooms = getMap("MatchRooms_v1")
		if rooms ~= nil then
			pcall(function()
				rooms:RemoveAsync(game.JobId)
			end)
		end
	end)
end

return MatchmakingService
