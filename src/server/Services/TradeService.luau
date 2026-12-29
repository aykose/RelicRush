--!strict

-- Échange direct entre deux joueurs du même serveur (refonte 2026-12-19, section 9) : reliques contre reliques, double confirmation, délai de 5 s
-- après chaque changement (TradeRules). Au moment de l'échange, le serveur REVALIDE tout sur les sauvegardes actuelles, puis déplace
-- les reliques dans le même pas d'exécution, sans yield : rien ne peut être perdu ni dupliqué. Pas de pièces (Config/Social2.Trade).
-- Interrupteur : Settings.Features.trade (coupé = aucune demande acceptée, donc aucun échange possible).
-- Musée et Réserve (2026-12-29) : on propose depuis les deux ; musée plein = la relique reçue va en Réserve, comme au Marché.
--
-- Politique Roblox : si l'un des deux joueurs n'a pas le droit d'échanger des objets payants (PolicyService), les reliques sorties d'une caisse
-- PAYÉE (record.paid, posé par CrateService) ne s'échangent pas ; les autres restent échangeables.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)
local TradeRules = require(ReplicatedStorage.Shared.TradeRules)

local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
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

local INVITE_SECONDS = Social2.Trade.inviteSeconds
local READY_CHECK_SECONDS = 10 -- rythme de mise à jour de TradeReady

local function enabled(): boolean
	return Settings.Features.trade == true
end

local function newId(): string
	return HttpService:GenerateGUID(false)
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
	for _, entry in data.loot.reserve do
		if entry.id ~= nil then
			-- Les reliques exigées par la Renommée ne comptent que dans le musée : la Réserve n'est jamais protégée (comme au Marché).
			relics[entry.id] = { unique = RelicInfo.isUnique(entry.item), paid = entry.paid == true }
		end
	end
	return { playTime = DataService.getPlayTime(player) or data.playTime, relics = relics }
end

local function paidAllowed(a: Player, b: Player): boolean
	return PolicyService.mayTrade(a, true) and PolicyService.mayTrade(b, true)
end

local function sideOf(trade: Trade, player: Player): number
	return if trade.players[1] == player then 1 else 2
end

-- La relique `id` de cette sauvegarde, dans le musée ou dans la Réserve.
local function find(data: DataService.PlayerData, id: string): { item: string, mutation: string? }?
	local record = data.relics[id]
	if record ~= nil then
		return record
	end
	local index = ReserveRules.indexOf(data.loot.reserve, id)
	return if index ~= nil then data.loot.reserve[index] else nil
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
		local record = find(data, id)
		if record ~= nil then
			table.insert(out, { id = id, itemId = record.item, mutationId = record.mutation })
		end
	end
	return out
end

local function publish(trade: Trade)
	local paid = paidAllowed(trade.players[1], trade.players[2])
	for side, player in trade.players do
		local other = trade.players[3 - side]
		-- Seulement ce qui peut vraiment partir : ni unique, ni exigée, ni en cours de vol, ni payée si la politique l'interdit.
		local data, view = DataService.get(player), owner(player)
		local myRelics = {}
		if data ~= nil and view ~= nil then
			for id, relic in view.relics do
				local record = find(data, id)
				if
					record ~= nil
					and not (relic.unique or relic.protected or relic.locked)
					and (paid or not relic.paid)
				then
					table.insert(myRelics, {
						id = id,
						itemId = record.item,
						mutationId = record.mutation,
						reserve = data.relics[id] == nil,
					})
				end
			end
		end
		stateRemote:FireClient(player, {
			partner = other.DisplayName,
			partnerUserId = other.UserId,
			mine = describe(player, trade.session.offers[side]),
			theirs = describe(other, trade.session.offers[3 - side]),
			myRelics = myRelics,
			readyAt = Workspace:GetServerTimeNow() + math.max(0, trade.session.lockedUntil - os.clock()),
			confirmed = { me = trade.session.confirmed[side], them = trade.session.confirmed[3 - side] },
		})
	end
end

local function close(trade: Trade, key: string?)
	trades[trade.id] = nil
	for _, player in trade.players do
		tradeOf[player] = nil
		player:SetAttribute("Trading", nil)
		if player.Parent == Players then
			stateRemote:FireClient(player, nil)
			if key ~= nil then
				notify(player, key)
			end
		end
	end
end

local function busy(player: Player): boolean
	return tradeOf[player] ~= nil
		or StealService.isBusy(player)
		or player:GetAttribute("ExpeditionState") == "inExpedition"
end

local function hasInvite(player: Player): boolean
	local invite = invites[player]
	return invite ~= nil and invite.from.Parent == Players and os.clock() - invite.at <= INVITE_SECONDS
end

local function near(a: Player, b: Player): boolean
	local rootA = a.Character and a.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rootB = b.Character and b.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return rootA ~= nil
		and rootB ~= nil
		and (rootA.Position - rootB.Position).Magnitude <= Social2.Trade.range + Social2.Trade.rangeTolerance
end

local function handleRequest(player: Player, targetUserId: any)
	if not enabled() or type(targetUserId) ~= "number" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Social2.Trade.requestCooldownSeconds then
		notify(player, "err.trade.cooldown")
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if target == nil or target == player then
		return
	end
	if not near(player, target) then
		notify(player, "err.trade.tooFar")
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
	if TradeRules.canTrade(theirs) ~= nil then
		notify(player, "err.trade.partnerNew")
		return
	end
	-- Une invitation à la fois : une deuxième ne remplace jamais celle qui est affichée (on accepterait quelqu'un d'autre).
	if busy(player) or busy(target) or hasInvite(target) then
		notify(player, "err.trade.busy")
		return
	end
	lastRequest[player] = now -- seulement pour une vraie invitation : une demande refusée ne fait pas attendre
	local invite = { from = player, at = now }
	invites[target] = invite
	task.delay(INVITE_SECONDS, function()
		if invites[target] == invite then
			invites[target] = nil
			if player.Parent == Players then
				notify(player, "err.trade.noAnswer")
			end
		end
	end)
	incomingRemote:FireClient(target, player.DisplayName, player.UserId, INVITE_SECONDS)
	notify(player, "ok.trade.sent")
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
	for _, other in trade.players do
		other:SetAttribute("Trading", true) -- les autres joueurs ne voient plus le bouton « Échanger » sur eux
	end
	publish(trade)
end

local function current(player: Player): Trade?
	local id = tradeOf[player]
	return if id ~= nil then trades[id] else nil
end

local function handleOffer(player: Player, relicIds: any)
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
	local offer: TradeRules.Offer = { relics = list }
	local view = owner(player)
	if view == nil then
		return
	end
	local refusal = TradeRules.validateOffer(offer, view, paidAllowed(trade.players[1], trade.players[2]))
	if refusal ~= nil then
		notify(player, refusal)
		publish(trade) -- l'écran du joueur revient à la vraie offre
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
	-- Reliques : on retire tout ce qui part, PUIS on pose chez l'autre (les vitrines libérées servent tout de suite).
	local fromA = TradeRules.takeOut(dataA.relics, dataA.loot.reserve, offerA.relics)
	local fromB = TradeRules.takeOut(dataB.relics, dataB.loot.reserve, offerB.relics)
	local function place(data: DataService.PlayerData, list: { TradeRules.Moving })
		for _, entry in list do
			CodexRules.discover(data.codex, entry.item) -- une relique reçue compte au Catalogue, comme un achat
		end
		TradeRules.putIn(data.relics, data.loot.reserve, list, function(): number?
			return MuseumService.findFreeSlot(data)
		end, newId)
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
	for side, player2 in { a, b } do
		AnalyticsHub.event(player2, "TradeDone", #trade.session.offers[side].relics) -- valeur : reliques données
		MuseumService.publishCodex(player2)
		CrateService.publish(player2) -- la Réserve a pu changer
		MuseumService.refreshDisplay(player2)
		EconomyService.refreshIncome(player2)
	end
	-- Sauvegarde immédiate des deux, EN MÊME TEMPS : le moment où une seule des deux est écrite reste le plus court possible.
	task.spawn(DataService.saveNow, a)
	task.spawn(DataService.saveNow, b)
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
	-- Partir en Fouille ferme l'échange : la fenêtre y est cachée, l'autre joueur attendrait pour rien.
	local function watch(player: Player)
		player:GetAttributeChangedSignal("ExpeditionState"):Connect(function()
			if player:GetAttribute("ExpeditionState") == "inExpedition" then
				handleCancel(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

-- Attribut TradeReady : ce joueur a assez joué pour échanger. Le bouton ne se montre qu'entre deux joueurs prêts.
function TradeService.start()
	if not enabled() then
		return
	end
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local view = owner(player)
				local ready = view ~= nil and TradeRules.canTrade(view) == nil
				if (player:GetAttribute("TradeReady") == true) ~= ready then
					player:SetAttribute("TradeReady", ready)
				end
			end
			task.wait(READY_CHECK_SECONDS)
		end
	end)
end

return TradeService
