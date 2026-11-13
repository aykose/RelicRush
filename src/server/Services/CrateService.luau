--!strict

-- Caisses de reliques : stock non ouvert, achat en Fragments, ouverture (tirage avec pitié), réserve de reliques sans vitrine. Le client n'envoie que des
-- intentions (CrateBuy, CrateOpen avec un identifiant de caisse et un nombre) ; tout est contrôlé ici. Règles du projet :
--   * l'ouverture est UNE section sans yield : stock débité, pitié mise à jour, reliques posées ou mises en réserve, historique écrit ; jamais de relique perdue ;
--   * une relique qui n'a pas de vitrine libre va en RÉSERVE (sauvegardée) et se pose dès qu'une vitrine se libère ;
--   * les caisses non ouvertes et la réserve sont plafonnées pour borner la taille du profil, et on refuse d'ouvrir si la réserve ne peut pas tout contenir ;
--   * les chances sont celles de Config/Crates (affichées par le client avant l'ouverture) ; aucune caisse ne se paie en Robux.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)
local MuseumService = require(script.Parent.MuseumService)
local RelicFactory = require(script.Parent.RelicFactory)

local MAX_RESERVE = 200 -- relique en attente de vitrine, au plus
local ACTION_THROTTLE = 1 -- secondes entre deux achats / ouvertures d'un même joueur
local FLUSH_INTERVAL = 5

local CrateService = {}

-- Ailes que ce niveau de Rebirth a débloquées : la caisse universelle ne tire que dedans.
local function unlockedWings(rebirths: number): { string }
	local list: { string } = {}
	for _, wing in Wings.List do
		if WingRules.isUnlocked(wing.id, rebirths) then
			table.insert(list, wing.id)
		end
	end
	return list
end

local rng = Random.new()
local lastAction: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local resultRemote: RemoteEvent
local notifyRemote: RemoteEvent
local started = false

local rarityOrder: { [string]: number } = {}
local rarityIdByOrder: { [number]: string } = {}
for _, rarity in Relics.Rarities do
	rarityOrder[rarity.id] = rarity.order
	rarityIdByOrder[rarity.order] = rarity.id
end

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

-- Attributs d'affichage : stock de chaque caisse, taille de la réserve, compteurs de pitié (« a,b »).
function CrateService.publish(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	for _, crate in Crates.List do
		player:SetAttribute("Crate_" .. crate.id, data.loot.crates[crate.id] or 0)
		player:SetAttribute(
			"Pity_" .. crate.id,
			table.concat(data.loot.pity[crate.id] or CrateRules.newPity(crate), ",")
		)
	end
	player:SetAttribute("ReserveCount", #data.loot.reserve)
end

local function totalUnopened(data: DataService.PlayerData): number
	local total = 0
	for _, count in data.loot.crates do
		total += count
	end
	return total
end

-- Ajoute des caisses au stock (récompense d'expédition, achat). Refuse au-delà du plafond de stock. CrateService est le SEUL module qui écrit data.loot.crates
-- (ajout ici, retrait à l'ouverture) : tools/check.sh le vérifie.
function CrateService.addCrates(player: Player, crateId: string, count: number): boolean
	local data = DataService.get(player)
	if data == nil or CrateRules.getCrate(crateId) == nil or count ~= math.floor(count) or count < 1 then
		return false
	end
	if totalUnopened(data) + count > Crates.Rewards.maxUnopenedCrates then
		return false
	end
	data.loot.crates[crateId] = (data.loot.crates[crateId] or 0) + count
	CrateService.publish(player)
	return true
end

-- Pose une relique : vitrine libre, sinon réserve (jamais perdue). Rend true si elle est visible dans le musée.
local function placeOrReserve(
	player: Player,
	data: DataService.PlayerData,
	itemId: string,
	mutationId: string?
): boolean
	local relicId = MuseumService.addRelic(player, itemId, mutationId)
	if relicId ~= nil then
		return true
	end
	table.insert(data.loot.reserve, { item = itemId, mutation = mutationId })
	return false
end

-- Pose les reliques de la réserve dans les vitrines libres. Appelée régulièrement et au chargement.
-- Offre une relique (récompense spéciale) : vitrine libre sinon réserve, jamais perdue.
function CrateService.grantRelic(
	player: Player,
	data: DataService.PlayerData,
	itemId: string,
	mutationId: string?
): boolean
	return placeOrReserve(player, data, itemId, mutationId)
end

-- Place pour `count` caisses de plus dans le stock : la même règle que addCrates, SANS rien écrire (la récompense de connexion vérifie tout avant de verser quoi que ce soit).
function CrateService.canAddCrates(player: Player, count: number): boolean
	local data = DataService.get(player)
	return data ~= nil
		and count == math.floor(count)
		and count >= 1
		and totalUnopened(data) + count <= Crates.Rewards.maxUnopenedCrates
end

-- Une relique offerte peut être reçue : vitrine libre, sinon place dans la réserve (plafonnée). Rien n'est écrit.
function CrateService.canGrantRelic(data: DataService.PlayerData): boolean
	return MuseumService.findFreeSlot(data) ~= nil or #data.loot.reserve < MAX_RESERVE
end

-- Ordre de rareté de la MEILLEURE relique du joueur (vitrines, coffres et réserve) ; nil s'il n'en a aucune. Lit les raretés de la config, jamais une valeur du client.
function CrateService.bestRarityOrder(data: DataService.PlayerData): number?
	local best: number? = nil
	local function consider(itemId: string)
		local rarity = RelicInfo.getItemRarity(itemId)
		if rarity ~= nil and (best == nil or rarity.order > best) then
			best = rarity.order
		end
	end
	for _, record in data.relics do
		consider(record.item)
	end
	for _, entry in data.loot.reserve do
		consider(entry.item)
	end
	return best
end

-- Tire une relique de la rareté d'ordre `order` parmi les Ailes DÉBLOQUÉES du joueur (mutation tirée comme pour une caisse). Si aucune relique de cet ordre n'existe dans ces Ailes, on
-- descend d'un cran jusqu'à en trouver une. Rien n'est écrit. nil seulement si la config n'a aucune relique (ne devrait pas arriver).
function CrateService.rollRelicOfOrder(data: DataService.PlayerData, order: number): (string?, string?)
	local wings = unlockedWings(data.rebirths)
	for wanted = math.max(1, math.floor(order)), 1, -1 do
		local rarityId = rarityIdByOrder[wanted]
		if rarityId ~= nil then
			local roll = RelicFactory.rollFixedRarity(Crates.AnyWing, rarityId, { unlockedWings = wings })
			if roll ~= nil then
				return roll.itemId, roll.mutationId
			end
		end
	end
	return nil, nil
end

function CrateService.flushReserve(player: Player)
	local data = DataService.get(player)
	if data == nil or #data.loot.reserve == 0 or not MuseumService.hasMuseum(player) then
		return
	end
	local moved = 0
	local remaining: { { item: string, mutation: string? } } = {}
	for _, entry in data.loot.reserve do
		if
			MuseumService.findFreeSlot(data) ~= nil
			and MuseumService.addRelic(player, entry.item, entry.mutation) ~= nil
		then
			moved += 1
		else
			-- Plus de vitrine libre, ou entrée impossible à poser (relique retirée de la config) : elle RESTE en réserve sans bloquer les suivantes.
			table.insert(remaining, entry)
		end
	end
	data.loot.reserve = remaining
	if moved > 0 then
		EconomyService.refreshIncome(player)
		CrateService.publish(player)
		notify(player, "ok.crate.reserveFlushed")
	end
end

local function throttled(player: Player): boolean
	local now = os.clock()
	if now - (lastAction[player] or -math.huge) < ACTION_THROTTLE then
		return true
	end
	lastAction[player] = now
	return false
end

local function validCount(count: any): boolean
	return type(count) == "number"
		and count == math.floor(count)
		and count >= 1
		and count <= Crates.Rewards.maxBatchOpen
end

-- Achat d'une caisse (ou de count caisses) contre des Fragments : débit et octroi dans la même section sans yield.
local function handleBuy(player: Player, crateId: any, count: any)
	if type(crateId) ~= "string" or not validCount(count) or throttled(player) or busy[player] then
		return
	end
	local crate = CrateRules.getCrate(crateId)
	local data = DataService.get(player)
	if crate == nil or data == nil then
		return
	end
	if totalUnopened(data) + count > Crates.Rewards.maxUnopenedCrates then
		notify(player, "err.crate.stockFull")
		return
	end
	if not FragmentService.spend(player, crate.priceFragments * count) then
		notify(player, "err.crate.notEnoughFragments")
		return
	end
	if not CrateService.addCrates(player, crateId, count) then
		FragmentService.add(player, crate.priceFragments * count) -- ne devrait pas arriver (plafond déjà vérifié) : on rend les Fragments
		notify(player, "err.tryAgain")
		return
	end
	notify(player, "ok.crate.bought")
end

-- Ouverture : tout le lot est tiré et posé en UNE section sans yield.
local function handleOpen(player: Player, crateId: any, count: any)
	if type(crateId) ~= "string" or not validCount(count) or throttled(player) or busy[player] then
		return
	end
	local crate = CrateRules.getCrate(crateId)
	local data = DataService.get(player)
	if crate == nil or data == nil then
		return
	end
	if (data.loot.crates[crateId] or 0) < count then
		notify(player, "err.crate.noneLeft")
		return
	end
	-- La réserve doit pouvoir tout contenir au pire (aucune vitrine libre) : sinon une relique pourrait être perdue.
	if #data.loot.reserve + math.max(0, count - MuseumService.freeSlotCount(data)) > MAX_RESERVE then
		notify(player, "err.crate.reserveFull")
		return
	end
	busy[player] = true
	local ok, err = pcall(function()
		-- Étape 1 : tirer TOUT sans rien écrire. Une erreur ici (config incohérente) ne coûte rien et ne donne rien : le joueur peut réessayer sans gain.
		local pity = table.clone(data.loot.pity[crateId] or CrateRules.newPity(crate))
		local openableWings = unlockedWings(data.rebirths)
		-- Pitié ciblée : relique exigée manquante garantie après `afterCrates` caisses sans en voir une (compteur dans loot.pity["req"]).
		local owned: { [string]: boolean } = {}
		for _, record in data.relics do
			owned[record.item] = true
		end
		for _, entry in data.loot.reserve do
			owned[entry.item] = true
		end
		local missing = RebirthRules.missingItems(owned, data.rebirths)
		local reqCounter = (data.loot.pity["req"] or { 0 })[1] or 0
		-- Plafond par niveau de Rebirth : au plus autant de pitiés que de reliques exigées (revendre une relique donnée par la pitié ne permet pas de la redemander à l'infini).
		local levelState = data.loot.pity["reqLevel"] or { data.rebirths, 0 }
		if levelState[1] ~= data.rebirths then
			levelState = { data.rebirths, 0 }
		end
		local pityGrants = levelState[2] or 0
		local requirement = RebirthRules.requirement(data.rebirths)
		local pityCap = if requirement ~= nil then #(requirement.relics or {}) else 0
		local rolls: { { itemId: string, mutationId: string?, rarityId: string } } = {}
		for _ = 1, count do
			local rarityId, newPity = CrateRules.roll(crate, pity, function()
				return rng:NextNumber()
			end)
			pity = newPity
			local roll = RelicFactory.rollFixedRarity(crate.wing, rarityId, { unlockedWings = openableWings })
			if roll == nil then
				error(`caisse {crateId} : aucune relique {rarityId} dans l'Aile {crate.wing}`)
			end
			local itemId, mutationId, finalRarity = roll.itemId, roll.mutationId, rarityId
			if owned[itemId] ~= true and table.find(missing, itemId) ~= nil then
				reqCounter = 0 -- une relique exigée est tombée naturellement
			elseif #missing > 0 and pityGrants < pityCap then
				reqCounter += 1
				-- Les reliques exigées modestes d'abord (après 12 caisses) ; une Divine ou Secrète seulement après 40 (sinon la pitié ciblée la rendait presque gratuite).
				local pool: { string } = {}
				for _, candidate in missing do
					local info = RelicInfo.getItem(candidate)
					local order = if info ~= nil then (RelicInfo.getItemRarity(candidate) or { order = 0 }).order else 0
					local need = if order >= Crates.RequiredPity.highOrder
						then Crates.RequiredPity.highAfterCrates
						else Crates.RequiredPity.afterCrates
					if
						info ~= nil
						and info.obtainable ~= false
						and WingRules.isUnlocked(info.wing, data.rebirths)
						and reqCounter >= need
					then
						table.insert(pool, candidate)
					end
				end
				if #pool > 0 then
					local wanted = pool[rng:NextInteger(1, #pool)]
					local info = RelicInfo.getItem(wanted)
					if info ~= nil then
						itemId = wanted
						finalRarity = info.rarity
						mutationId = RelicFactory.rollMutationOnly(info.wing, 1)
						owned[wanted] = true
						table.remove(missing, table.find(missing, wanted) :: number)
						reqCounter = 0
						pityGrants += 1
					end
				end
			end
			table.insert(rolls, { itemId = itemId, mutationId = mutationId, rarityId = finalRarity })
		end
		-- Étape 2 : écrire (stock et pitié d'abord, puis reliques, sans yield). placeOrReserve ne peut pas échouer : sans vitrine, la relique va en réserve.
		data.loot.crates[crateId] = (data.loot.crates[crateId] or 0) - count
		data.loot.pity[crateId] = pity
		data.loot.pity["req"] = { reqCounter }
		data.loot.pity["reqLevel"] = { data.rebirths, pityGrants }
		local results = {}
		for _, roll in rolls do
			local placed = placeOrReserve(player, data, roll.itemId, roll.mutationId)
			table.insert(
				results,
				{ itemId = roll.itemId, mutationId = roll.mutationId, rarityId = roll.rarityId, placed = placed }
			)
			table.insert(data.loot.history, { item = roll.itemId, mutation = roll.mutationId, at = os.time() })
			while #data.loot.history > Crates.Rewards.maxHistory do
				table.remove(data.loot.history, 1)
			end
		end
		EconomyService.refreshIncome(player)
		CrateService.publish(player)
		resultRemote:FireClient(player, crateId, results)
	end)
	busy[player] = nil
	if not ok then
		warn(`[CrateService] ouverture de {player.Name} échouée : {err}`)
		notify(player, "err.tryAgain")
	end
end

-- À appeler après Remotes.create() et MuseumService.init().
function CrateService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	resultRemote = Remotes.get(Remotes.Names.CrateResult)
	Remotes.get(Remotes.Names.CrateBuy).OnServerEvent:Connect(handleBuy)
	Remotes.get(Remotes.Names.CrateOpen).OnServerEvent:Connect(handleOpen)
	DataService.onLoaded(function(player)
		FragmentService.refresh(player)
		CrateService.publish(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
		busy[player] = nil
	end)
end

function CrateService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(FLUSH_INTERVAL)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(CrateService.flushReserve, player)
				if not ok then
					warn(`[CrateService] réserve de {player.Name} : {err}`)
				end
			end
		end
	end)
end

return CrateService
