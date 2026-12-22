--!strict
-- RÉSERVE du musée (retours du propriétaire, 2026-12-22) : ranger une relique, l'exposer (vitrine libre ou ÉCHANGE avec une
-- relique posée), la vendre. Le client n'envoie que des intentions ; tout est revalidé ici sur la SAUVEGARDE. Chaque action fait
-- une seule écriture sans yield (ReserveRules) : jamais de relique perdue ni dupliquée. La Réserve ne rapporte rien et ne se vole
-- jamais (elle n'est pas dans data.relics). Les entrées « en attente » sont posées toutes seules par CrateService.flushReserve.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local QuestService = require(script.Parent.QuestService)

local ReserveService = {}

local MAX_ID_LENGTH = 64
local lastAction: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function newId(): string
	return HttpService:GenerateGUID(false)
end

local function validId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID_LENGTH
end

local function validSlot(value: any): boolean
	return type(value) == "number" and value == math.floor(value) and value >= 1 and value <= 1000
end

-- Cadence par joueur ; rend les données si l'action peut continuer.
local function begin(player: Player): DataService.PlayerData?
	local clock = os.clock()
	if clock - (lastAction[player] or -math.huge) < Settings.Reserve.actionCooldown then
		return nil
	end
	lastAction[player] = clock
	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		return nil
	end
	return data
end

local function finish(player: Player)
	MuseumService.refreshDisplay(player)
	EconomyService.refreshIncome(player)
	CrateService.publish(player)
end

-- Relique posée sur cette vitrine ou ce coffre, nil sinon.
local function relicAt(data: DataService.PlayerData, slot: number): (string?, DataService.RelicRecord?)
	for id, record in data.relics do
		if record.slot == slot then
			return id, record
		end
	end
	return nil, nil
end

-- Ranger : (slot, itemId). L'item évite qu'une demande en retard range une AUTRE relique arrivée entre-temps sur ce socle.
local function handleStore(player: Player, slot: any, itemId: any)
	if not validSlot(slot) or not validId(itemId) then
		return
	end
	local data = begin(player)
	if data == nil or not MuseumService.slotInUse(data, slot) then
		return
	end
	local relicId, record = relicAt(data, slot)
	if relicId == nil or record == nil or record.item ~= itemId or MuseumService.isLocked(relicId) then
		notify(player, "err.reserve.cannotStore")
		return
	end
	if ReserveRules.store(data.relics, data.loot.reserve, relicId, Settings.Reserve.maxEntries, newId) == nil then
		notify(player, "err.reserve.full")
		return
	end
	finish(player)
	notify(player, "ok.reserve.stored")
end

-- Exposer : (entryId, slot?). Sans vitrine : la première libre. Avec une vitrine occupée : ÉCHANGE (la relique posée va dans la
-- Réserve à la place de l'entrée). Les coffres sont acceptés comme destination (ils restent jamais volables).
local function handleExpose(player: Player, entryId: any, slot: any)
	if not validId(entryId) or (slot ~= nil and not validSlot(slot)) then
		return
	end
	local data = begin(player)
	if data == nil then
		return
	end
	local target: number? = slot
	if target == nil then
		target = MuseumService.findFreeSlot(data)
		if target == nil then
			notify(player, "err.museumFull")
			return
		end
	end
	if not MuseumService.slotInUse(data, target) then
		return
	end
	local occupantId = relicAt(data, target)
	if occupantId ~= nil and MuseumService.isLocked(occupantId) then
		notify(player, "err.reserve.cannotStore") -- relique visée par un vol : elle ne bouge pas
		return
	end
	local ok, err = ReserveRules.expose(data.relics, data.loot.reserve, entryId, target, newId(), newId)
	if not ok then
		notify(player, err or "err.tryAgain")
		return
	end
	finish(player)
	notify(player, if occupantId ~= nil then "ok.reserve.swapped" else "ok.reserve.exposed")
end

-- Vendre : (entryId, itemId). Même prix que depuis une vitrine (RelicInfo.getSellPrice). Crédit d'abord, retrait ensuite, sans yield.
local function handleSell(player: Player, entryId: any, itemId: any)
	if not validId(entryId) or not validId(itemId) then
		return
	end
	local data = begin(player)
	if data == nil then
		return
	end
	local index = ReserveRules.indexOf(data.loot.reserve, entryId)
	local entry = if index ~= nil then data.loot.reserve[index] else nil
	if entry == nil or entry.item ~= itemId then
		notify(player, "err.cannotSell")
		return
	end
	local price = RelicInfo.getSellPrice(entry.item, entry.mutation)
	if price == nil or price <= 0 or not EconomyService.add(player, price) then
		notify(player, "err.cannotSell")
		return
	end
	ReserveRules.take(data.loot.reserve, entryId)
	CrateService.publish(player)
	QuestService.onRelicSold(player)
	notify(player, "ok.sold")
end

-- À appeler après Remotes.create().
function ReserveService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.ReserveStore).OnServerEvent:Connect(handleStore)
	Remotes.get(Remotes.Names.ReserveExpose).OnServerEvent:Connect(handleExpose)
	Remotes.get(Remotes.Names.ReserveSell).OnServerEvent:Connect(handleSell)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		lastAction[player] = nil
	end)
end

return ReserveService
