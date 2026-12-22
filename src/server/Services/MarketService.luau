--!strict

-- Marché du serveur (refonte 2026-12-19, section 9, « le Bazar ») : un joueur met une relique en vente à un prix ENCADRÉ (50 % à 300 % de sa valeur
-- de référence), les autres joueurs du serveur l'achètent. Une taxe de 10 % disparaît (puits de pièces).
-- Les annonces vivent dans la mémoire du serveur : elles disparaissent quand le vendeur s'en va (la relique n'a jamais quitté sa sauvegarde).
-- À l'achat, TOUT est revérifié (relique encore là, pas en cours de vol, pas exigée pour la Renommée, place chez l'acheteur, pièces), puis
-- pièces et relique bougent dans le même pas d'exécution, sans yield : rien ne peut être perdu ni dupliqué.
-- Interrupteur : Settings.Features.market. Testé à deux clients le 2026-12-22 (tools/studio/duo_server.luau).
-- RÉSERVE (2026-12-22) : on peut aussi vendre une relique de sa Réserve (`fromReserve`, identifiant d'entrée) ; l'acheteur au musée plein la
-- reçoit dans SA Réserve (en attente d'une vitrine) au lieu d'un refus. Une entrée mise en vente devient « rangée » (ne part pas seule en vitrine).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local TradeRules = require(ReplicatedStorage.Shared.TradeRules)

local DataService = require(script.Parent.DataService)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local EconomyService = require(script.Parent.EconomyService)
local CrateService = require(script.Parent.CrateService)
local MuseumService = require(script.Parent.MuseumService)
local PolicyService = require(script.Parent.PolicyService)

local MarketService = {}

type Listing = {
	id: string,
	seller: Player,
	relicId: string, -- identifiant de la relique du musée, ou de l'entrée de Réserve si fromReserve
	fromReserve: boolean,
	itemId: string,
	mutationId: string?,
	price: number,
	listedAt: number,
}

local listings: { [string]: Listing } = {}
local lastAction: { [Player]: number } = {}

local notifyRemote: RemoteEvent
local stateRemote: RemoteEvent

local ACTION_COOLDOWN = 1

local function enabled(): boolean
	return Settings.Features.market == true
end

local function notify(player: Player, key: string, ...: any)
	notifyRemote:FireClient(player, key, ...)
end

local function allowed(player: Player): boolean
	local now = os.clock()
	if now - (lastAction[player] or -math.huge) < ACTION_COOLDOWN then
		return false
	end
	lastAction[player] = now
	return true
end

-- Valeur de référence : prix de la rareté x multiplicateur de la mutation.
function MarketService.referenceValue(itemId: string, mutationId: string?): number?
	local price = RelicInfo.getPrice(itemId)
	if price == nil then
		return nil
	end
	local mutation = if mutationId ~= nil then RelicInfo.getMutation(mutationId) else nil
	return TradeRules.referenceValue(price, if mutation ~= nil then mutation.multiplier else nil)
end

local function countFor(player: Player): number
	local n = 0
	for _, listing in listings do
		if listing.seller == player then
			n += 1
		end
	end
	return n
end

local function listedRelic(relicId: string): Listing?
	for _, listing in listings do
		if listing.relicId == relicId then
			return listing
		end
	end
	return nil
end

-- Une annonce est-elle encore valable ? (vendeur présent, relique toujours à lui et identique)
local function stillValid(listing: Listing): boolean
	if listing.seller.Parent ~= Players then
		return false
	end
	local data = DataService.get(listing.seller)
	if data == nil then
		return false
	end
	local record: { item: string, mutation: string? }? = nil
	if listing.fromReserve then
		local index = ReserveRules.indexOf(data.loot.reserve, listing.relicId)
		record = if index ~= nil then data.loot.reserve[index] else nil
	else
		record = data.relics[listing.relicId]
	end
	return record ~= nil and record.item == listing.itemId and record.mutation == listing.mutationId
end

type PublicListing = {
	id: string,
	seller: string,
	sellerUserId: number,
	relicId: string,
	itemId: string,
	mutationId: string?,
	price: number,
}

local function publish()
	local list: { PublicListing } = {}
	for id, listing in listings do
		if stillValid(listing) then
			table.insert(list, {
				id = id,
				seller = listing.seller.DisplayName,
				sellerUserId = listing.seller.UserId,
				relicId = listing.relicId,
				itemId = listing.itemId,
				mutationId = listing.mutationId,
				price = listing.price,
			})
		else
			listings[id] = nil
		end
	end
	table.sort(list, function(a: PublicListing, b: PublicListing): boolean
		return a.price < b.price
	end)
	stateRemote:FireAllClients(list)
end

-- Le client désigne la relique par sa VITRINE (les socles affichent Slot, pas l'identifiant) ; le serveur retrouve la relique dans la sauvegarde.
-- `slot` : un numéro de vitrine (relique du musée) OU l'identifiant d'une entrée de la Réserve (texte).
local function handleList(player: Player, slot: any, price: any)
	if not enabled() or (type(slot) ~= "number" and type(slot) ~= "string") or not allowed(player) then
		return
	end
	if type(slot) == "string" and #slot > 64 then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local fromReserve = type(slot) == "string"
	local relicId: string? = nil
	local record: { item: string, mutation: string?, paid: boolean?, kept: boolean? }? = nil
	if fromReserve then
		local index = ReserveRules.indexOf(data.loot.reserve, slot)
		if index ~= nil then
			relicId, record = slot, data.loot.reserve[index]
		end
	else
		for id, candidate in data.relics do
			if candidate.slot == slot then
				relicId, record = id, candidate
				break
			end
		end
	end
	if relicId == nil or record == nil then
		notify(player, "err.trade.notOwned")
		return
	end
	local refusal = TradeRules.canList(
		{ coins = data.coins, playTime = DataService.getPlayTime(player) or data.playTime, relics = {} },
		countFor(player)
	)
	if refusal ~= nil then
		notify(player, refusal)
		return
	end
	if listedRelic(relicId) ~= nil then
		return
	end
	if not fromReserve and MuseumService.isLocked(relicId) then
		notify(player, "err.trade.locked")
		return
	end
	if RelicInfo.isUnique(record.item) then
		notify(player, "err.trade.unique")
		return
	end
	-- Les reliques exigées par le Rebirth ne comptent que dans le musée : seules celles-là sont protégées de la vente.
	if not fromReserve and RebirthRules.isRequiredItem(record.item, data.rebirths) then
		notify(player, "err.trade.protected")
		return
	end
	local reference = MarketService.referenceValue(record.item, record.mutation)
	if reference == nil then
		return
	end
	local priceRefusal = TradeRules.validateListingPrice(price, reference)
	if priceRefusal ~= nil then
		local low, high = TradeRules.priceBand(reference)
		notify(player, priceRefusal, low, high)
		return
	end
	local id = HttpService:GenerateGUID(false)
	listings[id] = {
		id = id,
		seller = player,
		relicId = relicId,
		fromReserve = fromReserve,
		itemId = record.item,
		mutationId = record.mutation,
		price = price,
		listedAt = os.time(),
	}
	if fromReserve then
		record.kept = true -- en vente : elle ne part plus seule en vitrine
		CrateService.publish(player)
	end
	notify(player, "ok.market.listed")
	publish()
end

local function handleCancel(player: Player, listingId: any)
	if type(listingId) ~= "string" then
		return
	end
	local listing = listings[listingId]
	if listing ~= nil and listing.seller == player then
		listings[listingId] = nil
		publish()
	end
end

local function handleBuy(player: Player, listingId: any)
	if not enabled() or type(listingId) ~= "string" or not allowed(player) then
		return
	end
	local listing = listings[listingId]
	if listing == nil or not stillValid(listing) then
		listings[listingId] = nil
		notify(player, "err.market.gone")
		publish()
		return
	end
	local seller = listing.seller
	if seller == player then
		return
	end
	local buyerData, sellerData = DataService.get(player), DataService.get(seller)
	if buyerData == nil or sellerData == nil then
		return
	end
	local record: { item: string, mutation: string?, paid: boolean? }
	if listing.fromReserve then
		local index = ReserveRules.indexOf(sellerData.loot.reserve, listing.relicId) :: number -- stillValid l'a vérifié
		record = sellerData.loot.reserve[index]
	else
		record = sellerData.relics[listing.relicId]
	end
	if not listing.fromReserve and MuseumService.isLocked(listing.relicId) then
		notify(player, "err.trade.locked")
		return
	end
	if not listing.fromReserve and RebirthRules.isRequiredItem(record.item, sellerData.rebirths) then
		listings[listingId] = nil
		notify(player, "err.market.gone")
		publish()
		return
	end
	if record.paid == true and not (PolicyService.mayTrade(player, true) and PolicyService.mayTrade(seller, true)) then
		notify(player, "err.trade.paidBlocked")
		return
	end
	if buyerData.coins < listing.price then
		notify(player, "err.trade.noCoins")
		return
	end
	-- Vendeur au plafond de pièces : il ne serait pas payé, donc la vente est refusée avant de toucher à quoi que ce soit.
	if not EconomyService.canReceive(seller, TradeRules.sellerProceeds(listing.price)) then
		notify(player, "err.tryAgain")
		return
	end
	-- Section sans yield : débit, transfert, crédit (tout ce qui peut refuser est vérifié au-dessus).
	if not EconomyService.spend(player, listing.price) then
		notify(player, "err.trade.noCoins")
		return
	end
	-- Retrait chez le vendeur puis pose chez l'acheteur (vitrine libre, sinon SA Réserve : jamais de refus « musée plein »), sans yield.
	local item, mutation, paid = record.item, record.mutation, record.paid
	if listing.fromReserve then
		ReserveRules.take(sellerData.loot.reserve, listing.relicId)
	else
		sellerData.relics[listing.relicId] = nil
	end
	local placed = CrateService.grantRelic(player, buyerData, item, mutation, paid) -- la marque « payée » suit (PolicyService)
	EconomyService.add(seller, TradeRules.sellerProceeds(listing.price))
	AnalyticsHub.event(player, "MarketBought", listing.price) -- valeur : prix payé (pour régler la fourchette et la taxe)
	listings[listingId] = nil
	MuseumService.refreshDisplay(player)
	MuseumService.refreshDisplay(seller)
	EconomyService.refreshIncome(player)
	EconomyService.refreshIncome(seller)
	CrateService.publish(seller)
	notify(player, if placed then "ok.market.bought" else "ok.reserve.bought")
	notify(seller, "ok.market.sold", Format.number(TradeRules.sellerProceeds(listing.price)))
	publish()
	task.spawn(function()
		DataService.saveNow(seller)
		DataService.saveNow(player)
	end)
end

function MarketService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	stateRemote = Remotes.get(Remotes.Names.MarketState)
	Remotes.get(Remotes.Names.MarketList).OnServerEvent:Connect(handleList)
	Remotes.get(Remotes.Names.MarketCancel).OnServerEvent:Connect(handleCancel)
	Remotes.get(Remotes.Names.MarketBuy).OnServerEvent:Connect(handleBuy)
	Remotes.get(Remotes.Names.MarketRequest).OnServerEvent:Connect(function(player: Player)
		if enabled() and allowed(player) then
			publish()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local changed = false
		for id, listing in listings do
			if listing.seller == player then
				listings[id] = nil
				changed = true
			end
		end
		lastAction[player] = nil
		if changed then
			publish()
		end
	end)
end

function MarketService.start()
	if not enabled() then
		return
	end
	-- Ménage régulier : une relique vendue autrement, volée ou perdue à la Renommée retire son annonce.
	task.spawn(function()
		while true do
			task.wait(15)
			local stale = false
			for _, listing in listings do
				if not stillValid(listing) then
					stale = true
					break
				end
			end
			if stale then
				publish()
			end
		end
	end)
end

return MarketService
