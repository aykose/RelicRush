--!strict

-- Caisses de reliques : stock non ouvert, achat en Fragments, ouverture (tirage avec pitié), réserve de reliques sans vitrine. Le client n'envoie que des
-- intentions (CrateBuy, CrateOpen avec un identifiant de caisse et un nombre) ; tout est contrôlé ici. Règles du projet :
--   * l'ouverture est UNE section sans yield : stock débité, pitié mise à jour, reliques posées ou mises en réserve, historique écrit ; jamais de relique perdue ;
--   * une relique qui n'a pas de vitrine libre va en RÉSERVE (sauvegardée) et se pose dès qu'une vitrine se libère ;
--   * les caisses non ouvertes et la réserve sont plafonnées pour borner la taille du profil, et on refuse d'ouvrir si la réserve ne peut pas tout contenir ;
--   * les chances sont celles de Config/Crates (affichées par le client avant l'ouverture) ; aucune caisse ne se paie en Robux.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local SecretRules = require(ReplicatedStorage.Shared.SecretRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)
local FunnelService = require(script.Parent.FunnelService)
local NewYearPoints = require(script.Parent.NewYearPoints)
local MuseumService = require(script.Parent.MuseumService)
local RelicFactory = require(script.Parent.RelicFactory)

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
for _, rarity in Relics.Rarities do
	rarityOrder[rarity.id] = rarity.order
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
	-- Contenu de la Réserve pour sa fenêtre (ReserveUI) : « id|relique|mutation|rangée » (ReserveRules.encode). Les entrées ajoutées
	-- ailleurs (échange, Atelier) reçoivent ici leur identifiant.
	ReserveRules.ensureIds(data.loot.reserve, function(): string
		return HttpService:GenerateGUID(false)
	end)
	player:SetAttribute("ReserveItems", ReserveRules.encode(data.loot.reserve, Settings.Reserve.maxEntries))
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
-- `paid` : caisses achetées en Robux (comptées dans loot.paidCrates, ouvertes en premier ; leurs reliques sont marquées).
function CrateService.addCrates(player: Player, crateId: string, count: number, paid: boolean?): boolean
	local data = DataService.get(player)
	if data == nil or CrateRules.getCrate(crateId) == nil or count ~= math.floor(count) or count < 1 then
		return false
	end
	if totalUnopened(data) + count > Crates.Rewards.maxUnopenedCrates then
		return false
	end
	data.loot.crates[crateId] = (data.loot.crates[crateId] or 0) + count
	if paid == true then
		data.loot.paidCrates[crateId] = (data.loot.paidCrates[crateId] or 0) + count
	end
	CrateService.publish(player)
	return true
end

-- Pose une relique : vitrine libre, sinon réserve (jamais perdue). Rend true si elle est visible dans le musée.
local function placeOrReserve(
	player: Player,
	data: DataService.PlayerData,
	itemId: string,
	mutationId: string?,
	paid: boolean?
): boolean
	local relicId = MuseumService.addRelic(player, itemId, mutationId, paid)
	if relicId ~= nil then
		return true
	end
	table.insert(data.loot.reserve, {
		id = HttpService:GenerateGUID(false),
		item = itemId,
		mutation = mutationId,
		paid = if paid == true then true else nil,
	})
	CodexRules.discover(data.codex, itemId)
	MuseumService.publishCodex(player)
	CrateService.publish(player)
	return false
end

-- Pose les reliques de la réserve dans les vitrines libres. Appelée régulièrement et au chargement.
-- Offre une relique (récompense spéciale) : vitrine libre sinon réserve, jamais perdue.
function CrateService.grantRelic(
	player: Player,
	data: DataService.PlayerData,
	itemId: string,
	mutationId: string?,
	paid: boolean?
): boolean
	return placeOrReserve(player, data, itemId, mutationId, paid)
end

-- Place pour `count` caisses de plus dans le stock : la même règle que addCrates, SANS rien écrire (la récompense de connexion vérifie tout avant de verser quoi que ce soit).
function CrateService.canAddCrates(player: Player, count: number): boolean
	local data = DataService.get(player)
	return data ~= nil
		and count == math.floor(count)
		and count >= 1
		and totalUnopened(data) + count <= Crates.Rewards.maxUnopenedCrates
end

function CrateService.flushReserve(player: Player)
	local data = DataService.get(player)
	if data == nil or #data.loot.reserve == 0 or not MuseumService.hasMuseum(player) then
		return
	end
	-- Entrées ajoutées sans identifiant (échange, ancienne sauvegarde) : on les publie pour que la fenêtre puisse les désigner.
	local fresh = ReserveRules.ensureIds(data.loot.reserve, function(): string
		return HttpService:GenerateGUID(false)
	end) > 0
	local moved = 0
	local remaining: { { id: string?, item: string, mutation: string?, paid: boolean?, kept: boolean? } } = {}
	for _, entry in data.loot.reserve do
		-- Seules les entrées EN ATTENTE sont posées toutes seules : une relique rangée par le joueur reste dans la Réserve.
		if
			ReserveRules.isPending(entry)
			and MuseumService.findFreeSlot(data) ~= nil
			and MuseumService.addRelic(player, entry.item, entry.mutation, entry.paid) ~= nil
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
	elseif fresh then
		CrateService.publish(player)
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
	if crate.buyable == false then
		return -- récompense seulement : jamais contre des Fragments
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
local function handleOpen(player: Player, crateId: any, count: any, wingId: any)
	if type(crateId) ~= "string" or not validCount(count) or throttled(player) or busy[player] then
		return
	end
	local crate = CrateRules.getCrate(crateId)
	local data = DataService.get(player)
	if crate == nil or data == nil then
		return
	end
	-- Caisse « Aile au choix » : le client donne l'Aile voulue, le SERVEUR la vérifie (une Aile existante, activée ET débloquée par le niveau de Rebirth du joueur) ; sinon rien n'est ouvert.
	-- Les autres caisses ignorent cet argument.
	local wingChoice: string? = nil
	if crate.wing == Crates.ChooseWing then
		if type(wingId) ~= "string" or not WingRules.isUnlocked(wingId, data.rebirths) then
			notify(player, "err.crate.wing")
			return
		end
		wingChoice = wingId
	end
	if (data.loot.crates[crateId] or 0) < count then
		notify(player, "err.crate.noneLeft")
		return
	end
	-- La réserve doit pouvoir tout contenir au pire (aucune vitrine libre) : sinon une relique pourrait être perdue.
	if #data.loot.reserve + math.max(0, count - MuseumService.freeSlotCount(data)) > Settings.Reserve.maxEntries then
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
			local rollWing = if wingChoice ~= nil then wingChoice else crate.wing
			local roll = RelicFactory.rollFixedRarity(rollWing, rarityId, { unlockedWings = openableWings })
			if roll == nil then
				error(`caisse {crateId} : aucune relique {rarityId} dans l'Aile {rollWing}`)
			end
			local itemId, mutationId, finalRarity = roll.itemId, roll.mutationId, rarityId
			local required = table.find(missing, itemId) ~= nil -- exigée par le Rebirth : jamais remplacée par sa variante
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
						and (wingChoice == nil or info.wing == wingChoice) -- caisse ciblée : la pitié ne sort pas de l'Aile choisie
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
						required = true
						mutationId = RelicFactory.rollMutationOnly(info.wing, 1)
						owned[wanted] = true
						table.remove(missing, table.find(missing, wanted) :: number)
						reqCounter = 0
						pityGrants += 1
					end
				end
			end
			if not required then
				itemId = SecretRules.rollVariant(data.codex, itemId, rng:NextNumber())
			end
			table.insert(rolls, { itemId = itemId, mutationId = mutationId, rarityId = finalRarity })
		end
		-- Étape 2 : écrire (stock et pitié d'abord, puis reliques, sans yield). placeOrReserve ne peut pas échouer : sans vitrine, la relique va en réserve.
		data.loot.crates[crateId] = (data.loot.crates[crateId] or 0) - count
		-- Les caisses PAYÉES partent en premier : leurs reliques sont marquées (PolicyService peut en interdire l'échange).
		local paidLeft = math.min(data.loot.paidCrates[crateId] or 0, count)
		local remainingPaid = (data.loot.paidCrates[crateId] or 0) - paidLeft
		data.loot.paidCrates[crateId] = if remainingPaid > 0 then remainingPaid else nil
		data.loot.pity[crateId] = pity
		data.loot.pity["req"] = { reqCounter }
		data.loot.pity["reqLevel"] = { data.rebirths, pityGrants }
		local results = {}
		for index, roll in rolls do
			local known = data.codex[roll.itemId] == true -- lu AVANT la pose, qui l'inscrit au Catalogue
			local placed = placeOrReserve(player, data, roll.itemId, roll.mutationId, index <= paidLeft)
			table.insert(results, {
				itemId = roll.itemId,
				mutationId = roll.mutationId,
				rarityId = roll.rarityId,
				placed = placed,
				known = known,
			})
			table.insert(data.loot.history, { item = roll.itemId, mutation = roll.mutationId, at = os.time() })
			while #data.loot.history > Crates.Rewards.maxHistory do
				table.remove(data.loot.history, 1)
			end
		end
		EconomyService.refreshIncome(player)
		CrateService.publish(player)
		resultRemote:FireClient(player, crateId, results)
		FunnelService.crateOpened(player)
		NewYearPoints.add(player, "crate")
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
