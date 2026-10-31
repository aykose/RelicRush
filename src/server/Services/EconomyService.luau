--!strict

-- Pièces et revenu. SEUL endroit où data.coins change : tout débit/crédit passe par spend / add, qui refusent
-- les montants invalides (négatif, NaN, infini, non entier, zéro). Les valeurs sont recopiées en attributs
-- du joueur (Coins, IncomePerSecond) pour l'affichage client ; le client ne peut pas les modifier côté serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)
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

-- Multiplicateur de revenu du joueur. 1 pour l'instant ; Rebirth, amis, passes et événements viendront ici.
local function getMultiplier(_player: Player): number
	return 1
end

-- Revenu gagné hors ligne : plafonné à offlineCapHours, 0 si l'horodatage est absent ou dans le futur.
function EconomyService.offlineEarnings(
	incomePerSecond: number,
	lastSeen: number,
	now: number,
	multiplier: number
): number
	if lastSeen <= 0 or now <= lastSeen then
		return 0
	end
	local seconds = math.min(now - lastSeen, Settings.Economy.offlineCapHours * 3600)
	return math.floor(incomePerSecond * seconds * multiplier)
end

local function setCoins(player: Player, data: DataService.PlayerData, coins: number)
	data.coins = math.min(coins, MAX_COINS)
	player:SetAttribute("Coins", data.coins)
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

-- Crédite le joueur. Rend true si le crédit a eu lieu.
function EconomyService.add(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if data == nil or not EconomyService.isValidAmount(amount) then
		return false
	end
	setCoins(player, data, data.coins + amount)
	return true
end

-- À rappeler quand les reliques en vitrine changent (achat, vol, retrait).
function EconomyService.refreshIncome(player: Player)
	player:SetAttribute("IncomePerSecond", MuseumService.getIncome(player) * getMultiplier(player))
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	local multiplier = getMultiplier(player)
	local earned =
		EconomyService.offlineEarnings(MuseumService.getIncomeData(data), data.lastSeen, os.time(), multiplier)
	if earned > 0 then
		setCoins(player, data, data.coins + earned)
	else
		setCoins(player, data, data.coins)
	end
	-- Pour l'interface (message de bienvenue) ; remis à 0 si rien n'a été gagné.
	player:SetAttribute("OfflineEarned", earned)
	EconomyService.refreshIncome(player)
end

-- À appeler avant DataService.start().
function EconomyService.init()
	DataService.onLoaded(onLoaded)
end

-- Verse le revenu de chaque joueur toutes les tickInterval secondes.
function EconomyService.start()
	task.spawn(function()
		while true do
			task.wait(Settings.Economy.tickInterval)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data ~= nil then
					local income = MuseumService.getIncomeData(data)
						* getMultiplier(player)
						* Settings.Economy.tickInterval
					if income > 0 then
						setCoins(player, data, data.coins + math.floor(income))
					end
				end
			end
		end
	end)
end

return EconomyService
