--!strict

-- Boutique Robux côté SERVEUR : passes permanents (game passes) et packs de pièces (produits). Le client n'envoie qu'une intention (ShopBuy : genre + identifiant d'article) ; le serveur
-- vérifie que l'article existe dans Config/Products, que l'identifiant Roblox est renseigné, que le passe n'est pas déjà possédé, puis ouvre lui-même la fenêtre d'achat de Roblox.
-- La possession d'un passe vient UNIQUEMENT de Roblox (UserOwnsGamePassAsync à l'arrivée, PromptGamePassPurchaseFinished après un achat) ; elle est recopiée dans data.passes.
-- Un produit (pack de pièces) est versé dans ProcessReceipt, de façon IDEMPOTENTE : l'identifiant de reçu est noté dans data.receipts AVANT de répondre « accordé », et un reçu déjà noté
-- n'est jamais versé deux fois. On ne répond « accordé » qu'une fois le profil sauvegardé. Aucune immunité au vol, aucune caisse ni Fragment n'est vendu ici.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ProductRules = require(ReplicatedStorage.Shared.ProductRules)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AlarmRules = require(ReplicatedStorage.Shared.AlarmRules)
local AlarmService = require(script.Parent.AlarmService)
local BoostService = require(script.Parent.BoostService)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MovementService = require(script.Parent.MovementService)
local MuseumService = require(script.Parent.MuseumService)
local PitService = require(script.Parent.PitService)
local SeasonService = require(script.Parent.SeasonService)

local PROMPT_COOLDOWN = 1.5 -- secondes entre deux demandes d'achat d'un même joueur

local MonetizationService = {}

local lastPrompt: { [Player]: number } = {}
local inFlight: { [string]: boolean } = {} -- reçus dont la sauvegarde est en cours (jamais confirmés deux fois en parallèle)
local notifyRemote: RemoteEvent
local MAX_TICKETS = 9999 -- plafond de tickets de la sauvegarde (le même que DailyService)
local alarmBuys: { [number]: { number } } = {} -- par UserId : heures (os.time()) des « Alarme instantanée » achetées, pour la limite par heure
local passSpeed: { [Player]: number } = {} -- vitesse payante (multiplicateur) de chaque joueur
local passActive: { [Player]: boolean } = {} -- le multiplicateur est-il appliqué en ce moment ? (coupé près du tapis)

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local updateBeltZone: () -> () -- défini plus bas (publish l'appelle)

-- Attributs d'affichage (Pass_<id> = true) : le client grise « Possédé ». Le serveur ne les relit jamais.
local function publish(player: Player, data: DataService.PlayerData)
	for _, pass in Products.Passes do
		player:SetAttribute("Pass_" .. pass.id, if ProductRules.owns(data.passes, pass.id) then true else nil)
	end
	-- Vitesse payante : multiplicateur nommé « pass » (le serveur seul décide ; ignoré pendant le port d'une relique volée, voir MovementService).
	local speed = ProductRules.speedMultiplier(data.passes)
	passSpeed[player] = speed
	passActive[player] = true
	MovementService.setMultiplier(player, "pass", speed)
	player:SetAttribute("StarterBought", if data.starterBought then true else nil)
	updateBeltZone() -- une vitesse (ré)accordée près du tapis est recoupée tout de suite, pas 0,25 s plus tard
end

-- Le pass Vitesse ne donne AUCUN avantage sur le tapis disputé (analyse du 2026-11-14) : dans la zone du tapis (l'anneau et sa marge d'achat) la vitesse payante est coupée, elle
-- revient dès qu'on s'en éloigne. Évalué par le serveur, deux fois par seconde.
updateBeltZone = function()
	local ring = Settings.Conveyor.ring
	local margin = Settings.Conveyor.buyRange + Settings.Conveyor.speedPassBeltMargin
	for player, speed in passSpeed do
		if speed ~= 1 and player.Parent == Players then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root ~= nil and root:IsA("BasePart") then
				local dx, dz = root.Position.X - ring.centerX, root.Position.Z - ring.centerZ
				local nearBelt = math.abs(math.sqrt(dx * dx + dz * dz) - ring.radius) <= margin
				local shouldBeActive = not nearBelt
				if passActive[player] ~= shouldBeActive then
					passActive[player] = shouldBeActive
					MovementService.setMultiplier(player, "pass", if shouldBeActive then speed else 1)
				end
			end
		end
	end
end

-- Applique tout ce qu'un passe change visiblement : vitrines (socles), revenu affiché.
local function applyEffects(player: Player)
	MuseumService.ensurePedestals(player)
	MuseumService.refreshDisplay(player)
	EconomyService.refreshIncome(player)
end

-- Marque un passe comme possédé. Rend true si c'est NOUVEAU.
local function grantPass(player: Player, passId: string): boolean
	local data = DataService.get(player)
	if data == nil or ProductRules.getPass(passId) == nil or data.passes[passId] == true then
		return false
	end
	data.passes[passId] = true
	publish(player, data)
	applyEffects(player)
	return true
end

-- Possession réelle d'un passe chez Roblox (lecture seule, protégée par pcall). false si l'appel échoue : on n'accorde jamais sur un doute.
local function ownsOnRoblox(player: Player, gamePassId: number): boolean
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamePassId)
	end)
	return ok and owns == true
end

-- Même lecture, mais NIL quand l'appel échoue : on ne retire jamais un passe sur un doute réseau (audit 2026-11-05 : un passe remboursé doit finir par être retiré).
local function checkOwnership(player: Player, gamePassId: number): boolean?
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamePassId)
	end)
	if not ok then
		return nil
	end
	return owns == true
end

-- Retire un passe que Roblox ne confirme plus (remboursé, révoqué). Rend true si quelque chose a changé.
local function revokePass(player: Player, passId: string): boolean
	local data = DataService.get(player)
	if data == nil or data.passes[passId] ~= true then
		return false
	end
	data.passes[passId] = nil
	publish(player, data)
	applyEffects(player)
	return true
end

-- Fin de la fenêtre d'achat : l'événement ne prouve RIEN à lui seul (un client truqué peut le simuler) ; on ne l'utilise que comme signal pour
-- interroger Roblox, et on n'accorde le passe que si Roblox confirme la possession (quelques essais : la mise à jour de leur côté peut tarder).
local function onPassFinished(player: Player, gamePassId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	local isSeasonPass = gamePassId > 0 and gamePassId == Season.Current.premiumGamePassId
	local pass = ProductRules.getPassByGamePassId(gamePassId)
	if pass == nil and not isSeasonPass then
		return
	end
	task.spawn(function()
		for attempt = 1, 4 do
			if player.Parent ~= Players then
				return
			end
			if ownsOnRoblox(player, gamePassId) then
				local granted = if isSeasonPass
					then SeasonService.setPremium(player)
					else grantPass(player, (pass :: any).id)
				if granted then
					DataService.saveNow(player)
					notify(player, "ok.shop.purchased")
				end
				return
			end
			task.wait(attempt * 1.5)
		end
	end)
end

-- À l'arrivée : recopie de la possession réelle chez Roblox (un joueur qui a acheté sur une autre session ou un autre serveur).
local function onLoaded(player: Player, data: DataService.PlayerData)
	publish(player, data)
	task.spawn(function()
		for _, pass in Products.Passes do
			if pass.gamePassId > 0 then
				local owns = checkOwnership(player, pass.gamePassId) -- true / false / nil (réseau : on ne touche à rien)
				if player.Parent ~= Players then
					return
				end
				if owns == true and data.passes[pass.id] ~= true then
					grantPass(player, pass.id)
				elseif owns == false and data.passes[pass.id] == true then
					revokePass(player, pass.id)
				end
			end
		end
		local seasonPassId = Season.Current.premiumGamePassId
		if
			seasonPassId > 0
			and not data.season.premium
			and ownsOnRoblox(player, seasonPassId)
			and player.Parent == Players
		then
			SeasonService.setPremium(player)
		end
	end)
end

-- Achats d'« Alarme instantanée » de la dernière heure (les plus anciens sont oubliés).
local function recentAlarmBuys(userId: number): number
	local list = alarmBuys[userId] or {}
	local now = os.time()
	local kept: { number } = {}
	for _, time in list do
		if now - time < 3600 then
			table.insert(kept, time)
		end
	end
	alarmBuys[userId] = kept
	return #kept
end

-- Verse un objet à effet immédiat. Rend false (RIEN de versé) si ce n'est pas possible : le reçu n'est alors pas noté, Roblox le représentera.
local function grantItem(player: Player, data: DataService.PlayerData, item: Products.Item): boolean
	-- Contenu ALÉATOIRE payant : revérifié ICI, à la livraison (un client peut ouvrir lui-même la fenêtre d'achat d'un produit connu en contournant handleBuy). Région restreinte ou règle
	-- inconnue : rien n'est versé et le reçu n'est pas noté.
	if item.random == true and player:GetAttribute("PaidRandomRestricted") ~= false then
		return false
	end
	if item.kind == "tickets" then
		local count = item.count or 0
		if count < 1 then
			return false
		end
		-- Pas de plafond ici : un achat DÉJÀ PAYÉ ne doit jamais rester bloqué (le plafond n'est qu'un garde-fou de la fenêtre d'achat, voir handleBuy).
		data.digs.tickets += count
		player:SetAttribute("ExpeditionTickets", data.digs.tickets)
		return true
	elseif item.kind == "alarm" then
		-- Remplace seulement l'ATTENTE de la recharge gratuite : le délai après un bouclier (AlarmService) reste appliqué, aucune immunité en plus.
		data.alarmFreeAt = os.time()
		local list = alarmBuys[player.UserId] or {}
		table.insert(list, os.time())
		alarmBuys[player.UserId] = list
		AlarmService.refresh(player)
		return true
	elseif item.kind == "crates" then
		return CrateService.addCrates(player, "basic", item.count or 0, true) -- payées : reliques marquées pour PolicyService
	elseif item.kind == "restore" then
		return PitService.finishLongestRestore(player) -- rien en restauration : rien versé, le reçu reste à traiter
	end
	return false
end

-- Reçu d'un produit : verse le pack une seule fois (idempotent), puis sauvegarde avant de répondre.
local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService.get(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local receiptId = tostring(info.PurchaseId)
	if inFlight[receiptId] then
		-- Le même reçu est déjà en cours de sauvegarde (Roblox le rappelle) : on ne confirme rien avant la fin de la première écriture.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(data.receipts, receiptId) ~= nil then
		-- Déjà versé (reçu noté) : rien à verser, mais on ne confirme qu'une fois le profil réellement sauvegardé.
		inFlight[receiptId] = true
		local saved = DataService.saveNow(player)
		inFlight[receiptId] = nil
		return if saved
			then Enum.ProductPurchaseDecision.PurchaseGranted
			else Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local pack = ProductRules.getPackByProductId(info.ProductId)
	local potion = if pack == nil then ProductRules.getPotionByProductId(info.ProductId) else nil
	local item = if pack == nil and potion == nil then ProductRules.getItemByProductId(info.ProductId) else nil
	if pack == nil and potion == nil and item == nil then
		warn(`[MonetizationService] produit inconnu {tostring(info.ProductId)}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Versement et notation du reçu dans la même section, SANS yield : jamais l'un sans l'autre.
	if pack ~= nil then
		-- Un pack ne verse jamais plus d'une part du seuil du Rebirth en cours (ne saute pas de niveau).
		local amount = ProductRules.coinsForPack(
			pack,
			EconomyService.getEffectiveIncome(player),
			RebirthRules.threshold(data.rebirths)
		)
		if not EconomyService.add(player, amount) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Offre unique : les tickets ne sont versés qu'à la PREMIÈRE fois (un second achat éventuel donne les pièces, mais plus de tickets), avec la marque « achetée » dans la même section.
		if pack.oneTime == true then
			if not data.starterBought and (pack.tickets or 0) > 0 then
				data.digs.tickets += pack.tickets or 0
				player:SetAttribute("ExpeditionTickets", data.digs.tickets)
			end
			data.starterBought = true
			player:SetAttribute("StarterBought", true)
		end
	elseif item ~= nil then
		if not grantItem(player, data, item) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	elseif potion ~= nil then
		BoostService.activate(potion.minutes, potion.multiplier)
		for _, other in Players:GetPlayers() do
			notify(other, "ok.luckPotion") -- tout le serveur en profite : tout le serveur le sait
		end
	end
	table.insert(data.receipts, receiptId)
	while #data.receipts > Products.ReceiptLogSize do
		table.remove(data.receipts, 1)
	end
	inFlight[receiptId] = true
	local saved = DataService.saveNow(player)
	inFlight[receiptId] = nil
	if not saved then
		-- Non sauvegardé : on redemandera le reçu ; il est déjà noté, donc il ne sera pas versé une 2e fois (et ne sera confirmé qu'après une sauvegarde réussie).
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	notify(player, "ok.shop.purchased")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Intention du client : ouvrir la fenêtre d'achat Roblox d'un article de la boutique.
local function handleBuy(player: Player, kind: any, id: any)
	if type(kind) ~= "string" or type(id) ~= "string" or #id > 32 then
		return
	end
	local clock = os.clock()
	if clock - (lastPrompt[player] or -math.huge) < PROMPT_COOLDOWN then
		return
	end
	lastPrompt[player] = clock
	local data = DataService.get(player)
	if data == nil then
		notify(player, "err.tryAgain")
		return
	end
	if kind == "pass" then
		local pass = ProductRules.getPass(id)
		if pass == nil then
			return
		end
		if pass.gamePassId <= 0 then
			notify(player, "err.shop.unavailable")
		elseif ProductRules.owns(data.passes, id) then
			notify(player, "err.shop.owned")
		else
			MarketplaceService:PromptGamePassPurchase(player, pass.gamePassId)
		end
	elseif kind == "season" then
		if id ~= "premium" then
			return
		end
		local phase = SeasonRules.phase(os.time())
		if Season.Current.premiumGamePassId <= 0 then
			notify(player, "err.shop.unavailable")
		elseif phase ~= "active" and phase ~= "grace" then
			notify(player, "err.season.closed")
		elseif data.season.premium then
			notify(player, "err.shop.owned")
		else
			MarketplaceService:PromptGamePassPurchase(player, Season.Current.premiumGamePassId)
		end
	elseif kind == "potion" then
		local potion = ProductRules.getPotion(id)
		if potion == nil then
			return
		end
		if potion.productId <= 0 then
			notify(player, "err.shop.unavailable")
		else
			MarketplaceService:PromptProductPurchase(player, potion.productId)
		end
	elseif kind == "item" then
		local item = ProductRules.getItem(id)
		if item == nil then
			return
		end
		if item.productId <= 0 then
			notify(player, "err.shop.unavailable")
		elseif item.random == true and player:GetAttribute("PaidRandomRestricted") ~= false then
			notify(player, "err.shop.restricted") -- contenu aléatoire payant refusé (région restreinte) ou règles pas encore connues : jamais ouvert par défaut
		elseif
			(item.kind == "tickets" and data.digs.tickets + (item.count or 0) > MAX_TICKETS)
			or (item.kind == "crates" and not CrateService.canAddCrates(player, item.count or 0))
		then
			notify(player, "err.shop.full") -- plafond atteint : on ne laisse pas payer ce qui ne pourrait pas être versé
		elseif item.kind == "restore" and not PitService.hasRestoring(player) then
			notify(player, "err.shop.nothing") -- aucune restauration en cours : on ne laisse pas payer pour rien
		elseif item.kind == "alarm" and AlarmRules.isFreeReady(data.alarmFreeAt, os.time()) then
			notify(player, "err.shop.alarmReady") -- la gratuite est déjà disponible : rien à acheter
		elseif item.kind == "alarm" and recentAlarmBuys(player.UserId) >= (item.maxPerHour or 3) then
			notify(player, "err.shop.limit")
		else
			MarketplaceService:PromptProductPurchase(player, item.productId)
		end
	elseif kind == "pack" then
		local pack = ProductRules.getPack(id)
		if pack == nil then
			return
		end
		if pack.productId <= 0 then
			notify(player, "err.shop.unavailable")
		elseif pack.oneTime == true and (data == nil or data.starterBought) then
			notify(player, "err.shop.owned") -- offre unique déjà prise : la fenêtre d'achat n'est même pas ouverte
		else
			MarketplaceService:PromptProductPurchase(player, pack.productId)
		end
	end
end

-- À appeler après Remotes.create(), avant DataService.start().
function MonetizationService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.ShopBuy).OnServerEvent:Connect(handleBuy)
	DataService.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		lastPrompt[player] = nil
		passSpeed[player] = nil
		passActive[player] = nil
		alarmBuys[player.UserId] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(updateBeltZone)
			if not ok then
				warn(`[MonetizationService] zone du tapis : {err}`)
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassFinished)
	MarketplaceService.ProcessReceipt = processReceipt
end

return MonetizationService
