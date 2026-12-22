--!strict

-- Tapis roulant, côté serveur (option B) : le serveur ne garde que {id, relique, spawnTime}. La position est une
-- fonction du temps serveur (ConveyorPath), les clients animent leurs propres modèles. Le serveur est seul juge
-- de l'achat. handleBuy n'a aucun yield : vérifications, débit et pose en vitrine sont atomiques, donc un seul
-- gagnant par relique.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConveyorPath = require(ReplicatedStorage.Shared.ConveyorPath)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local MatchmakingRules = require(ReplicatedStorage.Shared.MatchmakingRules)
local SecretRules = require(ReplicatedStorage.Shared.SecretRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local BoostService = require(script.Parent.BoostService)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MovementGuard = require(script.Parent.MovementGuard)
local MuseumService = require(script.Parent.MuseumService)
local RelicFactory = require(script.Parent.RelicFactory)
local TutorialService = require(script.Parent.TutorialService)
local QuestService = require(script.Parent.QuestService)
local SeasonService = require(script.Parent.SeasonService)
local HttpService = game:GetService("HttpService")

type BeltRelic = {
	id: string,
	itemId: string,
	mutationId: string?,
	spawnTime: number, -- workspace:GetServerTimeNow()
	phase: number, -- décalage d'angle du point d'apparition (degrés, tiré par le serveur ; 0 = départ fixe)
	taken: boolean,
}

local MAX_ID_LENGTH = 64
local SNAPSHOT_COOLDOWN = 2 -- secondes entre deux RequestSnapshot d'un même joueur

local ConveyorService = {}

local started = false
local belt: { [string]: BeltRelic } = {}
local lastBuyRequest: { [Player]: number } = {}
local lastSnapshotRequest: { [Player]: number } = {}
local lastReplace: { [Player]: number } = {}

local buyRemote: RemoteEvent
local snapshotRemote: RemoteEvent
local spawnedRemote: RemoteEvent
local takenRemote: RemoteEvent
local notifyRemote: RemoteEvent
local boughtRemote: RemoteEvent
local announceRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function toPayload(relic: BeltRelic)
	return {
		id = relic.id,
		itemId = relic.itemId,
		mutationId = relic.mutationId,
		spawnTime = relic.spawnTime,
		phase = relic.phase,
	}
end

-- Retire du tapis les reliques arrivées au bout.
local function removeExpired(now: number)
	for id, relic in belt do
		if not ConveyorPath.isOnBelt(relic.spawnTime, now) then
			belt[id] = nil
		end
	end
end

-- Aile du prochain spawn : tirée parmi les Ailes ACTIVES que TOUS les joueurs du serveur ont débloquées (le tapis est partagé, personne ne doit voir passer une relique qu'il ne peut pas
-- acheter). Avec le matchmaking par palier (MatchmakingService), tous les joueurs d'un serveur ont les mêmes Ailes ; cette règle protège aussi un serveur resté mixte.
local function pickWing(): string
	local levels: { number } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil then
			table.insert(levels, data.rebirths)
		end
	end
	local common = MatchmakingRules.commonWings(levels)
	return MatchmakingRules.pickWing(common, Settings.Conveyor.newestWingShare, math.random())
end

local function spawnRelic(forcedItem: string?)
	local now = workspace:GetServerTimeNow()
	removeExpired(now)
	local roll = RelicFactory.roll({ wing = pickWing(), rarityLuck = BoostService.rarityLuck() })
	local relic: BeltRelic = {
		id = HttpService:GenerateGUID(false),
		itemId = forcedItem or roll.itemId,
		mutationId = roll.mutationId,
		spawnTime = now,
		phase = if Settings.Conveyor.randomStart then math.random() * 360 else 0,
		taken = false,
	}
	belt[relic.id] = relic
	spawnedRemote:FireAllClients(toPayload(relic))
	local rarity = RelicInfo.getItemRarity(relic.itemId)
	if rarity ~= nil and rarity.announce then
		announceRemote:FireAllClients({ itemId = relic.itemId, mutationId = relic.mutationId })
	end
end

-- Relique que le joueur propose de remplacer (musée plein). Rend (id, enregistrement, prix de revente) ou nil. Refus : vitrine
-- invalide ou vide, item différent de celui que le joueur croit voir, relique verrouillée (vol). Toute rareté et toute mutation
-- sont acceptées (décision du propriétaire, 2026-12-22 : avant, ni mutée, ni Légendaire+, ni exigée par le Rebirth). Les coffres ne sont jamais concernés.
local function resolveReplacement(
	data: DataService.PlayerData,
	slot: any,
	itemId: any
): (string?, DataService.RelicRecord?, number)
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 1000 then
		return nil, nil, 0
	end
	if type(itemId) ~= "string" or #itemId == 0 or #itemId > MAX_ID_LENGTH then
		return nil, nil, 0
	end
	if not MuseumService.canUseSlot(data, slot) then
		return nil, nil, 0
	end
	for id, record in data.relics do
		if record.slot == slot then
			if record.item ~= itemId or MuseumService.isLocked(id) then
				return nil, nil, 0
			end
			local sellPrice = RelicInfo.getSellPrice(record.item, record.mutation)
			if sellPrice == nil or sellPrice <= 0 then
				return nil, nil, 0
			end
			return id, record, sellPrice
		end
	end
	return nil, nil, 0
end

local function handleBuy(player: Player, relicId: any, replaceSlot: any, replaceItem: any)
	-- 1. Argument : un texte de longueur raisonnable, sinon on ignore sans répondre.
	if type(relicId) ~= "string" or #relicId == 0 or #relicId > MAX_ID_LENGTH then
		return
	end

	-- 2. Cadence : une demande toutes les buyCooldown secondes par joueur.
	local clock = os.clock()
	if clock - (lastBuyRequest[player] or -math.huge) < Settings.Conveyor.buyCooldown then
		return
	end
	lastBuyRequest[player] = clock

	-- 3. La relique existe, n'est pas prise et est encore sur le tapis.
	local serverNow = workspace:GetServerTimeNow()
	local relic = belt[relicId]
	if relic == nil or relic.taken or not ConveyorPath.isOnBelt(relic.spawnTime, serverNow) then
		notify(player, "err.alreadyTaken")
		return
	end

	-- 4. Distance : personnage vivant, à moins de buyRange de la position calculée par la formule.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		notify(player, "err.tooFar")
		return
	end
	-- La position du joueur vient de son client : on ne s'y fie que si le garde de mouvement la juge plausible. Sans cela, un
	-- téléport suffirait à atteindre une relique rare avant tout le monde.
	if not MovementGuard.checkNow(player, true) then
		notify(player, "err.tooFar")
		return
	end
	local relicPosition = ConveyorPath.getPosition(relic.spawnTime, serverNow, relic.phase)
	local distance = (root.Position - relicPosition).Magnitude
	-- Écrit en positif : un NaN fait échouer la comparaison, donc le refus est le comportement par défaut.
	if not (distance <= Settings.Conveyor.buyRange + Settings.Conveyor.buyTolerance) then
		notify(player, "err.tooFar")
		return
	end

	-- 5. Profil chargé, vitrine libre, fonds suffisants. Le prix vient de la config, jamais du client.
	local data = DataService.get(player)
	local price = RelicInfo.getPrice(relic.itemId)
	if data == nil or price == nil then
		notify(player, "err.tryAgain")
		return
	end
	if not MuseumService.hasMuseum(player) then
		notify(player, "err.noMuseum")
		return
	end
	-- Seules les reliques des Ailes débloquées (par Rebirth) s'achètent : décidé ici, jamais par le client.
	local item = RelicInfo.getItem(relic.itemId)
	if item == nil or not WingRules.isUnlocked(item.wing, data.rebirths) then
		notify(player, "err.wingLocked")
		return
	end
	-- Musée plein : seul un remplacement explicite (vitrine choisie par le joueur) permet d'acheter. Le serveur retrouve la
	-- relique dans la SAUVEGARDE, applique les protections et calcule lui-même le prix de revente (50 %).
	local replaceId: string? = nil
	local replaceRecord: DataService.RelicRecord? = nil
	local refund = 0
	-- « Mettre en Réserve » (2026-12-22) : musée plein, achat sans rien vendre ; la relique attend une vitrine dans la Réserve.
	local toReserve = replaceSlot == "reserve" and MuseumService.findFreeSlot(data) == nil
	if toReserve then
		if #data.loot.reserve >= Settings.Reserve.maxEntries then
			notify(player, "err.reserve.full")
			return
		end
		if not EconomyService.canAfford(player, price) then
			notify(player, "err.notEnoughCoins")
			return
		end
	elseif MuseumService.findFreeSlot(data) == nil then
		if replaceSlot == nil then
			notify(player, "err.museumFull")
			return
		end
		-- Un remplacement est une vente : même cadence que SellService (sinon les quêtes « vendre » seraient gonflées).
		if clock - (lastReplace[player] or -math.huge) < Settings.Museum.sellCooldown then
			return
		end
		replaceId, replaceRecord, refund = resolveReplacement(data, replaceSlot, replaceItem)
		if replaceId == nil or replaceRecord == nil then
			notify(player, "err.cannotReplace")
			return
		end
		-- Fonds : pièces actuelles + revente doivent couvrir le prix.
		if EconomyService.getCoins(player) + refund < price then
			notify(player, "err.notEnoughCoins")
			return
		end
	elseif not EconomyService.canAfford(player, price) then
		notify(player, "err.notEnoughCoins")
		return
	end

	-- 6. Validation : la relique est marquée prise avant le débit, aucun yield entre ces étapes. Remplacement : revente,
	-- retrait, débit et pose se font ensemble ; au moindre échec tout est rétabli (jamais de relique perdue).
	relic.taken = true
	local function rollback()
		if replaceId ~= nil and replaceRecord ~= nil then
			data.relics[replaceId] = replaceRecord
			if not EconomyService.spend(player, refund) then
				warn(`[ConveyorService] annulation de revente échouée pour {player.Name} ({refund} pièces)`)
			end
			MuseumService.refreshDisplay(player)
		end
		relic.taken = false
	end
	if replaceId ~= nil then
		local credited = EconomyService.add(player, refund)
		if not credited or not MuseumService.removeRelic(player, replaceId) then
			-- Échec : la relique est toujours là. On ne reprend les pièces que si elles ont bien été créditées.
			if credited then
				EconomyService.spend(player, refund)
			end
			relic.taken = false
			notify(player, "err.tryAgain")
			return
		end
	end
	if not EconomyService.spend(player, price) then
		rollback()
		notify(player, "err.notEnoughCoins")
		return
	end
	-- Très rarement, la relique achetée est sa variante secrète : on ne le découvre qu'en la posant.
	local gotId = SecretRules.rollFor(data :: any, relic.itemId, math.random())
	-- Pour le retour d'achat : l'item est-il nouveau au Catalogue, et est-ce la première fois de cette rareté ? (calculé AVANT la pose ; affichage seulement)
	local newCodex = data.codex[gotId] ~= true
	local boughtRarity = RelicInfo.getItemRarity(relic.itemId)
	local newRarity = boughtRarity ~= nil
	for knownId in data.codex do
		local known = RelicInfo.getItemRarity(knownId)
		if known ~= nil and boughtRarity ~= nil and known.id == boughtRarity.id then
			newRarity = false
			break
		end
	end
	local ownedId: string?, errorKey: string? = nil, nil
	if toReserve then
		CrateService.grantRelic(player, data, gotId, relic.mutationId) -- jamais d'échec : vitrine libre sinon Réserve
		ownedId = "reserve"
		notify(player, "ok.reserve.bought")
	else
		ownedId, errorKey = MuseumService.addRelic(player, gotId, relic.mutationId)
	end
	if ownedId == nil then
		-- Remboursement : ne devrait pas arriver après findFreeSlot (aucun yield). On journalise si ça échoue.
		if not EconomyService.add(player, price) then
			warn(`[ConveyorService] remboursement échoué pour {player.Name} ({price} pièces)`)
		end
		rollback()
		notify(player, errorKey or "err.tryAgain")
		return
	end
	if replaceId ~= nil then
		lastReplace[player] = clock
		QuestService.onRelicSold(player)
	end

	belt[relicId] = nil
	if boughtRarity ~= nil and boughtRarity.order >= 3 then
		AnalyticsHub.event(player, "BoughtRarePlus", boughtRarity.order) -- seulement Rare et plus : pas un événement par achat
	end
	-- Retour d'affichage : jamais bloquant pour la suite de l'achat (revenu, quêtes, annonce aux autres joueurs).
	pcall(function()
		boughtRemote:FireClient(player, {
			itemId = gotId,
			mutationId = relic.mutationId,
			newCodex = newCodex,
			newRarity = newRarity,
		})
	end)
	EconomyService.refreshIncome(player)
	SeasonService.onRelicBought(player, relic.itemId)
	QuestService.onRelicBought(player, relic.itemId)
	takenRemote:FireAllClients(relicId, player.UserId)
	TutorialService.complete(player, "buy") -- étape « achète une relique » : validée ICI, par le serveur
end

local function handleSnapshotRequest(player: Player)
	local clock = os.clock()
	if clock - (lastSnapshotRequest[player] or -math.huge) < SNAPSHOT_COOLDOWN then
		return
	end
	lastSnapshotRequest[player] = clock

	local now = workspace:GetServerTimeNow()
	local list = {}
	for _, relic in belt do
		if not relic.taken and ConveyorPath.isOnBelt(relic.spawnTime, now) then
			table.insert(list, toPayload(relic))
		end
	end
	snapshotRemote:FireClient(player, list)
end

-- Tests Studio (DevHooks) : pose cette relique au début du tapis.
function ConveyorService.debugSpawn(itemId: string)
	spawnRelic(itemId)
end

-- À appeler après Remotes.create(). Branche les messages du client.
function ConveyorService.init()
	buyRemote = Remotes.get(Remotes.Names.BuyRelic)
	snapshotRemote = Remotes.get(Remotes.Names.ConveyorSnapshot)
	spawnedRemote = Remotes.get(Remotes.Names.RelicSpawned)
	takenRemote = Remotes.get(Remotes.Names.RelicTaken)
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	boughtRemote = Remotes.get(Remotes.Names.RelicBought)
	announceRemote = Remotes.get(Remotes.Names.Announce)

	local conveyor = workspace:WaitForChild("Conveyor", 10)
	assert(conveyor, "ConveyorService: Workspace.Conveyor introuvable")
	conveyor:WaitForChild("ConveyorStart") -- le décor doit exister (la position des reliques vient de ConveyorPath)

	buyRemote.OnServerEvent:Connect(handleBuy)
	Remotes.get(Remotes.Names.RequestSnapshot).OnServerEvent:Connect(handleSnapshotRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastBuyRequest[player] = nil
		lastSnapshotRequest[player] = nil
		lastReplace[player] = nil
	end)
end

-- Fait apparaître une relique toutes les spawnInterval secondes.
function ConveyorService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			-- Une erreur de génération (config, Remote) ne doit jamais arrêter le tapis pour toute la partie.
			local ok, err = pcall(spawnRelic)
			if not ok then
				warn(`[ConveyorService] génération d'une relique échouée : {err}`)
			end
			task.wait(
				if Settings.Features.pit then Settings.Conveyor.bazaarSpawnInterval else Settings.Conveyor.spawnInterval
			)
		end
	end)
end

return ConveyorService
