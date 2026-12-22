--!strict

-- Échange direct entre deux joueurs du même serveur (refonte 2026-12-19, section 9) : reliques ET pièces, double confirmation, délai de 5 s
-- après chaque changement (TradeRules). Au moment de l'échange, le serveur REVALIDE tout sur les sauvegardes actuelles, puis déplace pièces et
-- reliques dans le même pas d'exécution, sans yield : rien ne peut être perdu ni dupliqué. Les pièces passent par EconomyService.
-- Interrupteur : Settings.Features.trade. ÉCRIT SANS STUDIO (2026-12-19) : à tester à deux avant d'activer.
--
-- Politique Roblox : si l'un des deux joueurs n'a pas le droit d'échanger des objets payants (PolicyService), les reliques sorties d'une caisse
-- PAYÉE (record.paid, posé par CrateService) ne s'échangent pas ; les autres reliques et les pièces restent échangeables.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)
local TradeRules = require(ReplicatedStorage.Shared.TradeRules)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local PolicyService = require(script.Parent.PolicyService)
local StealService = require(script.Parent.StealService)

local TradeService = {}

type Trade = {
	id: string,
	players: { Player }, -- [1] = celui qui a proposé, [2] = l'autre
	session: TradeRules.Session,
}

local trades: { [string]: Trade } = {}
local tradeOf: { [Player]: string } = {}
local invites: { [Player]: { from: Player, at: number } } = {} -- invitation reçue (une à la fois)
local lastRequest: { [Player]: number } = {}

local notifyRemote: RemoteEvent
local incomingRemote: RemoteEvent
local stateRemote: RemoteEvent

local INVITE_SECONDS = 30

local function enabled(): boolean
	return Settings.Features.trade == true
end

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function owner(player: Player): TradeRules.Owner?
	local data = DataService.get(player)
	if data == nil then
		return nil
	end
	local relics: { [string]: TradeRules.RelicView } = {}
	for id, record in data.relics do
		relics[id] = {
			slot = record.slot,
			locked = MuseumService.isLocked(id),
			unique = RelicInfo.isUnique(record.item),
			protected = RebirthRules.isRequiredItem(record.item, data.rebirths),
			paid = record.paid == true, -- sortie d'une caisse payée (CrateService) : bloquée si PolicyService l'interdit
		}
	end
	return { coins = data.coins, playTime = DataService.getPlayTime(player) or data.playTime, relics = relics }
end

local function paidAllowed(a: Player, b: Player): boolean
	return PolicyService.mayTrade(a, true) and PolicyService.mayTrade(b, true)
end

local function sideOf(trade: Trade, player: Player): number
	return if trade.players[1] == player then 1 else 2
end

local function describe(
	player: Player,
	offer: TradeRules.Offer
): { { id: string, itemId: string, mutationId: string? } }
	local data = DataService.get(player)
	local out = {}
	if data == nil then
		return out
	end
	for _, id in offer.relics do
		local record = data.relics[id]
		if record ~= nil then
			table.insert(out, { id = id, itemId = record.item, mutationId = record.mutation })
		end
	end
	return out
end

local function publish(trade: Trade)
	for side, player in trade.players do
		local other = trade.players[3 - side]
		local data = DataService.get(player)
		local myRelics = {}
		if data ~= nil then
			for id, record in data.relics do
				if
					not RebirthRules.isRequiredItem(record.item, data.rebirths) and not RelicInfo.isUnique(record.item)
				then
					table.insert(myRelics, { id = id, itemId = record.item, mutationId = record.mutation })
				end
			end
		end
		stateRemote:FireClient(player, {
			partner = other.DisplayName,
			mine = { relics = describe(player, trade.session.offers[side]), coins = trade.session.offers[side].coins },
			theirs = {
				relics = describe(other, trade.session.offers[3 - side]),
				coins = trade.session.offers[3 - side].coins,
			},
			myRelics = myRelics,
			waitSeconds = math.max(0, trade.session.lockedUntil - os.clock()),
			confirmed = { me = trade.session.confirmed[side], them = trade.session.confirmed[3 - side] },
		})
	end
end

local function close(trade: Trade, key: string?)
	trades[trade.id] = nil
	for _, player in trade.players do
		tradeOf[player] = nil
		if player.Parent == Players then
			stateRemote:FireClient(player, nil)
			if key ~= nil then
				notify(player, key)
			end
		end
	end
end

local function busy(player: Player): boolean
	return tradeOf[player] ~= nil or StealService.isBusy(player)
end

local function handleRequest(player: Player, targetUserId: any)
	if not enabled() or type(targetUserId) ~= "number" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Social2.Trade.requestCooldownSeconds then
		return
	end
	lastRequest[player] = now
	local target = Players:GetPlayerByUserId(targetUserId)
	if target == nil or target == player then
		return
	end
	local mine, theirs = owner(player), owner(target)
	if mine == nil or theirs == nil then
		return
	end
	local refusal = TradeRules.canTrade(mine)
	if refusal ~= nil then
		notify(player, refusal)
		return
	end
	if TradeRules.canTrade(theirs) ~= nil or busy(player) or busy(target) then
		notify(player, "err.trade.busy")
		return
	end
	invites[target] = { from = player, at = now }
	incomingRemote:FireClient(target, player.DisplayName, player.UserId)
end

local function handleRespond(player: Player, accept: any)
	if not enabled() then
		return
	end
	local invite = invites[player]
	invites[player] = nil
	if invite == nil or os.clock() - invite.at > INVITE_SECONDS then
		return
	end
	local from = invite.from
	if accept ~= true then
		if from.Parent == Players then
			notify(from, "err.trade.declined")
		end
		return
	end
	if from.Parent ~= Players or busy(from) or busy(player) then
		notify(player, "err.trade.busy")
		return
	end
	local trade: Trade = {
		id = HttpService:GenerateGUID(false),
		players = { from, player },
		session = TradeRules.newSession(os.clock()),
	}
	trades[trade.id] = trade
	tradeOf[from] = trade.id
	tradeOf[player] = trade.id
	publish(trade)
end

local function current(player: Player): Trade?
	local id = tradeOf[player]
	return if id ~= nil then trades[id] else nil
end

local function handleOffer(player: Player, relicIds: any, coins: any)
	local trade = current(player)
	if trade == nil or type(relicIds) ~= "table" then
		return
	end
	local list: { string } = {}
	for _, id in relicIds do
		if type(id) ~= "string" or #list >= Social2.Trade.maxRelicsPerSide then
			return
		end
		table.insert(list, id)
	end
	local offer: TradeRules.Offer = { relics = list, coins = coins }
	local view = owner(player)
	if view == nil then
		return
	end
	local refusal = TradeRules.validateOffer(offer, view, paidAllowed(trade.players[1], trade.players[2]))
	if refusal ~= nil then
		notify(player, refusal)
		return
	end
	TradeRules.setOffer(trade.session, sideOf(trade, player), offer, os.clock())
	publish(trade)
end

-- L'échange lui-même : tout est revérifié, puis appliqué SANS yield. Rend la clé d'erreur ou nil.
local function execute(trade: Trade): string?
	local a, b = trade.players[1], trade.players[2]
	local dataA, dataB = DataService.get(a), DataService.get(b)
	local viewA, viewB = owner(a), owner(b)
	if dataA == nil or dataB == nil or viewA == nil or viewB == nil then
		return "err.tryAgain"
	end
	local offerA, offerB = trade.session.offers[1], trade.session.offers[2]
	local paid = paidAllowed(a, b)
	local refusal = TradeRules.validateOffer(offerA, viewA, paid) or TradeRules.validateOffer(offerB, viewB, paid)
	if refusal ~= nil then
		return refusal
	end
	-- Place : chacun doit pouvoir poser ce qu'il reçoit (les vitrines libérées par ce qu'il donne comptent).
	if MuseumService.freeSlotCount(dataA) + #offerA.relics < #offerB.relics then
		return "err.trade.full"
	end
	if MuseumService.freeSlotCount(dataB) + #offerB.relics < #offerA.relics then
		return "err.trade.full"
	end
	-- Au plafond de pièces, un crédit serait refusé et les pièces perdues : on refuse avant.
	if
		(offerA.coins > 0 and not EconomyService.canReceive(b, offerA.coins))
		or (offerB.coins > 0 and not EconomyService.canReceive(a, offerB.coins))
	then
		return "err.tryAgain"
	end
	-- Pièces : débit des deux, puis crédit croisé. Un débit refusé annule tout (remboursement du premier).
	if offerA.coins > 0 and not EconomyService.spend(a, offerA.coins) then
		return "err.trade.noCoins"
	end
	if offerB.coins > 0 and not EconomyService.spend(b, offerB.coins) then
		if offerA.coins > 0 then
			EconomyService.add(a, offerA.coins)
		end
		return "err.trade.noCoins"
	end
	if offerA.coins > 0 then
		EconomyService.add(b, offerA.coins)
	end
	if offerB.coins > 0 then
		EconomyService.add(a, offerB.coins)
	end
	-- Reliques : on retire tout ce qui part, PUIS on pose chez l'autre (les vitrines libérées servent tout de suite).
	type Moving = { id: string, item: string, mutation: string?, paid: boolean? }
	local fromA: { Moving } = {}
	local fromB: { Moving } = {}
	for _, id in offerA.relics do
		local record = dataA.relics[id]
		table.insert(fromA, { id = id, item = record.item, mutation = record.mutation, paid = record.paid })
		dataA.relics[id] = nil
	end
	for _, id in offerB.relics do
		local record = dataB.relics[id]
		table.insert(fromB, { id = id, item = record.item, mutation = record.mutation, paid = record.paid })
		dataB.relics[id] = nil
	end
	local function place(data: DataService.PlayerData, list: { Moving })
		for _, entry in list do
			CodexRules.discover(data.codex, entry.item) -- une relique reçue compte au Catalogue, comme un achat
			local slot = MuseumService.findFreeSlot(data)
			if slot ~= nil then
				data.relics[entry.id] = { item = entry.item, mutation = entry.mutation, slot = slot, paid = entry.paid }
			else
				table.insert(data.loot.reserve, { item = entry.item, mutation = entry.mutation, paid = entry.paid }) -- garde-fou : jamais perdue
			end
		end
	end
	place(dataB, fromA)
	place(dataA, fromB)
	return nil
end

local function handleConfirm(player: Player)
	local trade = current(player)
	if trade == nil then
		return
	end
	if not TradeRules.confirm(trade.session, sideOf(trade, player), os.clock()) then
		return
	end
	if not TradeRules.isReady(trade.session) then
		publish(trade)
		return
	end
	local refusal = execute(trade)
	if refusal ~= nil then
		close(trade, refusal)
		return
	end
	local a, b = trade.players[1], trade.players[2]
	close(trade, "ok.trade.done")
	for _, player2 in { a, b } do
		MuseumService.refreshDisplay(player2)
		EconomyService.refreshIncome(player2)
	end
	-- Sauvegarde immédiate des deux (après l'échange : un plantage plus tard ne peut au pire que dupliquer, jamais perdre).
	task.spawn(function()
		DataService.saveNow(b)
		DataService.saveNow(a)
	end)
end

local function handleCancel(player: Player)
	invites[player] = nil
	local trade = current(player)
	if trade ~= nil then
		close(trade, "err.trade.cancelled")
	end
end

function TradeService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	incomingRemote = Remotes.get(Remotes.Names.TradeIncoming)
	stateRemote = Remotes.get(Remotes.Names.TradeState)
	Remotes.get(Remotes.Names.TradeRequest).OnServerEvent:Connect(handleRequest)
	Remotes.get(Remotes.Names.TradeRespond).OnServerEvent:Connect(handleRespond)
	Remotes.get(Remotes.Names.TradeOffer).OnServerEvent:Connect(handleOffer)
	Remotes.get(Remotes.Names.TradeConfirm).OnServerEvent:Connect(handleConfirm)
	Remotes.get(Remotes.Names.TradeCancel).OnServerEvent:Connect(handleCancel)
	Players.PlayerRemoving:Connect(function(player)
		handleCancel(player)
		lastRequest[player] = nil
	end)
end

-- Un joueur qui part en expédition ou commence un vol ferme son échange (appelé par les services concernés si besoin).
function TradeService.cancelFor(player: Player)
	handleCancel(player)
end

return TradeService
