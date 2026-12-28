--!strict

-- Pièces et revenu. SEUL endroit où data.coins change : tout débit/crédit passe par spend / add, qui refusent
-- les montants invalides (négatif, NaN, infini, non entier, zéro). Les valeurs sont recopiées en attributs
-- du joueur (Coins, IncomePerSecond) pour l'affichage client ; le client ne peut pas les modifier côté serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local ProductRules = require(ReplicatedStorage.Shared.ProductRules)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local FriendService = require(script.Parent.FriendService)
local MuseumService = require(script.Parent.MuseumService)

local MAX_COINS = 2 ^ 53 - 1 -- au-delà, les entiers ne sont plus exacts en Luau

local EconomyService = {}

-- Montant valide : entier strictement positif, fini, représentable exactement.
function EconomyService.isValidAmount(amount: any): boolean
	return type(amount) == "number"
		and amount == amount -- exclut NaN
		and amount > 0
		and amount <= MAX_COINS
		and amount == math.floor(amount)
end

-- Multiplicateur de revenu du joueur : Rebirth (+8 % par niveau) PLUS le bonus des passes de la boutique (VIP : +50 %), en addition. Le bonus de set du Catalogue est appliqué par relique (MuseumService.getIncomeData), seulement aux reliques de son Aile. Amis et événements viendront ici.
-- Multiplicateur PERMANENT du revenu : Rebirth et passes. C'est le seul qui compte pour le revenu HORS LIGNE (le bonus d'amis dépend de qui est connecté, résolu en arrière-plan : le mettre dans
-- le crédit hors ligne donnerait un résultat dépendant d'une course au chargement).
local function permanentMultiplier(player: Player): number
	local data = DataService.get(player)
	if data == nil then
		return 1
	end
	return ProductRules.totalIncomeMultiplier(data.rebirths, data.passes) * NewYearRules.clockMultiplier(data.newYear)
end

-- Multiplicateur du revenu EN LIGNE : permanent x bonus d'amis (+10 % par ami présent, max +50 %). L'événement Heure Dorée (x2) n'y est PAS : il ne s'applique qu'au tick de revenu
-- (payIncome), pour ne pas fausser la valeur des packs, des récompenses en minutes de revenu ni le prix de l'alarme.
local function getMultiplier(player: Player): number
	return permanentMultiplier(player) * (1 + FriendService.bonus(player))
end

-- Revenu gagné hors ligne : plafonné à offlineCapHours, 0 si l'horodatage est absent ou dans le futur.
function EconomyService.offlineEarnings(
	incomePerSecond: number,
	lastSeen: number,
	now: number,
	multiplier: number,
	capHours: number?
): number
	if lastSeen <= 0 or now <= lastSeen or incomePerSecond <= 0 or multiplier <= 0 then
		return 0
	end
	local seconds = math.min(now - lastSeen, (capHours or Settings.Economy.offlineCapHours) * 3600)
	local earned = math.floor(incomePerSecond * seconds * multiplier)
	if earned ~= earned then -- NaN (configuration erronée)
		return 0
	end
	return math.min(earned, MAX_COINS)
end

local function setCoins(player: Player, data: DataService.PlayerData, coins: number)
	data.coins = math.min(coins, MAX_COINS)
	player:SetAttribute("Coins", data.coins)
end

-- Remet les pièces au montant de départ (Rebirth). Seule autre écriture de data.coins avec spend / add.
function EconomyService.resetCoins(player: Player)
	local data = DataService.get(player)
	if data ~= nil then
		setCoins(player, data, Settings.Economy.startingCoins)
	end
end

function EconomyService.getCoins(player: Player): number
	local data = DataService.get(player)
	return if data then data.coins else 0
end

function EconomyService.canAfford(player: Player, amount: number): boolean
	local data = DataService.get(player)
	return data ~= nil and EconomyService.isValidAmount(amount) and data.coins >= amount
end

-- Débite le joueur. Rend true si le débit a eu lieu. Aucun yield : vérification et débit sont atomiques.
function EconomyService.spend(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if data == nil or not EconomyService.isValidAmount(amount) or data.coins < amount then
		return false
	end
	setCoins(player, data, data.coins - amount)
	return true
end

-- Le crédit passerait-il ? (plafond de pièces) À vérifier AVANT de retirer une relique vendue à un autre joueur.
function EconomyService.canReceive(player: Player, amount: number): boolean
	local data = DataService.get(player)
	return data ~= nil and EconomyService.isValidAmount(amount) and data.coins + amount <= MAX_COINS
end

-- Crédite le joueur. Rend true si le crédit a eu lieu.
function EconomyService.add(player: Player, amount: number): boolean
	local data = DataService.get(player)
	-- Refus au-delà du plafond : l'appelant (vente, remboursement) ne doit pas retirer un objet sans être payé en entier.
	if data == nil or not EconomyService.isValidAmount(amount) or data.coins + amount > MAX_COINS then
		return false
	end
	setCoins(player, data, data.coins + amount)
	return true
end

-- À rappeler quand les reliques en vitrine changent (achat, vol, retrait).
-- Revenu par seconde RÉEL du joueur (reliques en vitrine x multiplicateurs). C'est lui qui sert à fixer le prix de l'alarme :
-- sinon, dès que le revenu est multiplié (Rebirth, passes...), l'alarme deviendrait trop bon marché.
function EconomyService.getEffectiveIncome(player: Player): number
	return MuseumService.getIncome(player) * getMultiplier(player)
end

function EconomyService.refreshIncome(player: Player)
	player:SetAttribute("IncomePerSecond", EconomyService.getEffectiveIncome(player))
end

-- Écouteurs du revenu versé par le tick (player, pièces gagnées). Évite une dépendance circulaire avec QuestService, qui lui-même crédite via EconomyService.
local incomeListeners: { (Player, number) -> () } = {}

function EconomyService.onIncome(listener: (Player, number) -> ())
	table.insert(incomeListeners, listener)
end

-- Une seule fois par session : le crédit hors ligne ne doit jamais être versé deux fois.
local credited: { [Player]: boolean } = {}
-- Fractions de pièce non versées au tick précédent (multiplicateurs fractionnaires : Rebirth, VIP...).
local remainders: { [Player]: number } = {}
local started = false

local function onLoaded(player: Player, data: DataService.PlayerData)
	if credited[player] then
		return
	end
	credited[player] = true
	local now = os.time()
	local earned = EconomyService.offlineEarnings(
		MuseumService.getIncomeData(data),
		data.lastSeen,
		now,
		permanentMultiplier(player),
		ProductRules.offlineCapHours(
			data.passes,
			math.min(
				Settings.Economy.offlineCapHours,
				Settings.Economy.offlineBaseHours + Settings.Economy.offlineHoursPerRebirth * data.rebirths
			)
		)
	)
	-- lastSeen avancé dans la même section sans yield : crédit et horodatage sont sauvegardés ensemble.
	data.lastSeen = now
	setCoins(player, data, data.coins + earned)
	-- Pour l'interface (message de bienvenue) ; remis à 0 si rien n'a été gagné.
	player:SetAttribute("OfflineEarned", earned)
	EconomyService.refreshIncome(player)
end

-- À appeler avant DataService.start().
function EconomyService.init()
	DataService.onLoaded(onLoaded)
	DataService.onRemoving(function(player)
		credited[player] = nil
		remainders[player] = nil
	end)
end

-- Verse le revenu d'un joueur pour un tick, en conservant la fraction de pièce restante.
local function payIncome(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local income = MuseumService.getIncomeData(data)
		* getMultiplier(player)
		* EventService.incomeMultiplier()
		* NewYearRules.incomeMultiplier(EventClock.now())
		* Settings.Economy.tickInterval
	local total = (remainders[player] or 0) + income
	local whole = math.floor(total)
	remainders[player] = total - whole
	if whole > 0 then
		setCoins(player, data, data.coins + whole)
		-- Seul le revenu des vitrines est annoncé aux écouteurs (quêtes) : jamais les ventes, cadeaux, packs ni récompenses.
		for _, listener in incomeListeners do
			listener(player, whole)
		end
	end
end

-- Verse le revenu de chaque joueur toutes les tickInterval secondes. Une erreur sur un joueur n'arrête pas la boucle.
function EconomyService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(Settings.Economy.tickInterval)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(payIncome, player)
				if not ok then
					warn(`[EconomyService] versement du revenu échoué pour {player.Name} : {err}`)
				end
			end
		end
	end)
end

return EconomyService
