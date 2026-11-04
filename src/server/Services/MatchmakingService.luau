--!strict

-- Matchmaking par niveau de Rebirth (brief : « Matchmaking par niveau de Rebirth »). Chaque serveur a un PALIER (MatchmakingRules.bracketFor) : celui de son premier joueur, ou celui
-- transmis par le téléportage. Un joueur dont le palier est différent est envoyé vers un serveur du bon palier : un serveur du même palier annoncé dans MemoryStore (battement toutes les
-- 30 s, expire seul) ou, à défaut, un NOUVEAU serveur réservé. Ainsi, tout le monde sur le tapis peut acheter toutes les reliques qui y passent.
-- Garde-fous : inactif dans Studio et si Settings.Matchmaking.enabled est faux ; chaque appel Roblox est protégé (un échec laisse le joueur là où il est) ; au plus 2 renvois par
-- joueur (pas de boucle). Le palier d'un joueur n'est relu qu'à l'arrivée : un Rebirth en cours de partie ne l'expulse jamais. Non testable dans Studio : à valider sur un jeu publié.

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
local serverBracket: number? = nil
local roomCode: string? = nil -- code d'accès de CE serveur s'il est réservé (transmis par le téléportage)
local sentAway: { [Player]: boolean } = {}

local function enabled(): boolean
	return Settings.Matchmaking.enabled and not RunService:IsStudio()
end

local function getMap(): MemoryStoreSortedMap?
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap("MatchRooms_v1")
	end)
	return if ok then map else nil
end

-- Annonce CE serveur (palier, nombre de joueurs). L'entrée expire seule si le serveur disparaît.
local function announce()
	local bracket = serverBracket
	local map = getMap()
	if bracket == nil or map == nil then
		return
	end
	pcall(function()
		map:SetAsync(game.JobId, {
			bracket = bracket,
			count = #Players:GetPlayers(),
			updated = os.time(),
			code = roomCode,
		}, Settings.Matchmaking.roomTtlSeconds)
	end)
end

local function listRooms(): { MatchmakingRules.Room }
	local rooms: { MatchmakingRules.Room } = {}
	local map = getMap()
	if map == nil then
		return rooms
	end
	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, 100)
	end)
	if not ok or type(items) ~= "table" then
		return rooms
	end
	for _, item in items do
		local value = item.value
		if type(value) == "table" and type(value.bracket) == "number" and type(value.count) == "number" then
			table.insert(rooms, {
				id = item.key,
				bracket = value.bracket,
				count = value.count,
				updated = if type(value.updated) == "number" then value.updated else 0,
				code = if type(value.code) == "string" then value.code else nil,
			})
		end
	end
	return rooms
end

local function sendTo(player: Player, bracket: number, hops: number)
	local room = MatchmakingRules.pickRoom(
		listRooms(),
		bracket,
		os.time(),
		Settings.Matchmaking.roomTtlSeconds,
		Settings.Matchmaking.roomSize,
		game.JobId
	)
	local teleportData: { [string]: any } = { bracket = bracket, hops = hops + 1 }
	local ok, err = pcall(function()
		if room ~= nil and room.code ~= nil then
			teleportData.roomCode = room.code
			TeleportService:TeleportToPrivateServer(game.PlaceId, room.code, { player }, nil, teleportData)
		elseif room ~= nil then
			TeleportService:TeleportToPlaceInstance(game.PlaceId, room.id, player, nil, teleportData)
		else
			local code = TeleportService:ReserveServer(game.PlaceId)
			teleportData.roomCode = code
			TeleportService:TeleportToPrivateServer(game.PlaceId, code, { player }, nil, teleportData)
		end
	end)
	if not ok then
		warn(`[MatchmakingService] renvoi impossible pour {player.Name} : {err}`)
		sentAway[player] = nil -- le joueur reste ici ; pas de boucle
	end
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	if not enabled() then
		return
	end
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local teleportData: { [string]: any } = if ok
			and type(joinData) == "table"
			and type(joinData.TeleportData) == "table"
		then joinData.TeleportData
		else {}
	local bracket = MatchmakingRules.bracketFor(data.rebirths)
	local hops = if type(teleportData.hops) == "number" then teleportData.hops else 0

	if serverBracket == nil then
		-- Premier joueur : il donne son palier au serveur (ou celui du téléportage).
		serverBracket = if type(teleportData.bracket) == "number" then teleportData.bracket else bracket
		if type(teleportData.roomCode) == "string" then
			roomCode = teleportData.roomCode
		end
		announce()
	end
	if bracket ~= serverBracket and hops < MAX_HOPS and not sentAway[player] then
		sentAway[player] = true
		task.spawn(sendTo, player, bracket, hops)
	end
end

function MatchmakingService.currentBracket(): number?
	return serverBracket
end

function MatchmakingService.init()
	DataService.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		sentAway[player] = nil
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
		local map = getMap()
		if map ~= nil then
			pcall(function()
				map:RemoveAsync(game.JobId)
			end)
		end
	end)
end

return MatchmakingService
