--!strict

-- Règles PURES de la boutique, partagées serveur / client : effets des passes possédés et valeur des packs de pièces. Aucune écriture de sauvegarde ici.
-- `passes` est la table de sauvegarde data.passes (identifiant de passe -> true) ; nil ou vide = aucun passe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)

local ProductRules = {}

export type Passes = { [string]: boolean }

local passById: { [string]: Products.Pass } = {}
for _, pass in Products.Passes do
	passById[pass.id] = pass
end
local packById: { [string]: Products.CoinPack } = {}
for _, pack in Products.CoinPacks do
	packById[pack.id] = pack
end

function ProductRules.getPass(id: string): Products.Pass?
	return passById[id]
end

function ProductRules.getPack(id: string): Products.CoinPack?
	return packById[id]
end

-- Le passe dont l'identifiant Roblox est `gamePassId` (0 et inconnus : nil, pour qu'un identifiant vide ne corresponde jamais).
function ProductRules.getPassByGamePassId(gamePassId: number): Products.Pass?
	if gamePassId <= 0 then
		return nil
	end
	for _, pass in Products.Passes do
		if pass.gamePassId == gamePassId then
			return pass
		end
	end
	return nil
end

function ProductRules.getItem(id: string): Products.Item?
	for _, item in Products.Items do
		if item.id == id then
			return item
		end
	end
	return nil
end

function ProductRules.getItemByProductId(productId: number): Products.Item?
	if productId <= 0 then
		return nil
	end
	for _, item in Products.Items do
		if item.productId == productId then
			return item
		end
	end
	return nil
end

-- Facteur du délai entre deux expéditions (passes possédés ; 1 = aucun passe, jamais en dessous de 0,25).
function ProductRules.digCooldownFactor(passes: Passes?): number
	local factor = 1
	for _, pass in Products.Passes do
		if pass.digCooldownFactor ~= nil and ProductRules.owns(passes, pass.id) then
			factor = math.min(factor, pass.digCooldownFactor)
		end
	end
	return math.max(0.25, factor)
end

function ProductRules.getPotion(id: string): Products.Potion?
	for _, potion in Products.Potions do
		if potion.id == id then
			return potion
		end
	end
	return nil
end

function ProductRules.getPotionByProductId(productId: number): Products.Potion?
	if productId <= 0 then
		return nil
	end
	for _, potion in Products.Potions do
		if potion.productId == productId then
			return potion
		end
	end
	return nil
end

function ProductRules.getPackByProductId(productId: number): Products.CoinPack?
	if productId <= 0 then
		return nil
	end
	for _, pack in Products.CoinPacks do
		if pack.productId == productId then
			return pack
		end
	end
	return nil
end

function ProductRules.owns(passes: Passes?, id: string): boolean
	return passes ~= nil and passes[id] == true and passById[id] ~= nil
end

-- Multiplicateur de revenu des passes possédés (ils se multiplient : x2 puis VIP x1,5 = x3).
function ProductRules.incomeMultiplier(passes: Passes?): number
	local multiplier = 1
	for _, pass in Products.Passes do
		if pass.incomeMultiplier ~= nil and ProductRules.owns(passes, pass.id) then
			multiplier *= pass.incomeMultiplier
		end
	end
	return multiplier
end

-- Vitrines en plus données par les passes possédés.
function ProductRules.extraSlots(passes: Passes?): number
	local total = 0
	for _, pass in Products.Passes do
		if pass.extraSlots ~= nil and ProductRules.owns(passes, pass.id) then
			total += pass.extraSlots
		end
	end
	return total
end

-- Multiplicateur de vitesse de marche des passes possédés (ils se multiplient).
function ProductRules.speedMultiplier(passes: Passes?): number
	local multiplier = 1
	for _, pass in Products.Passes do
		if pass.speedMultiplier ~= nil and ProductRules.owns(passes, pass.id) then
			multiplier *= pass.speedMultiplier
		end
	end
	return multiplier
end

-- Coffres en plus donnés par les passes possédés.
function ProductRules.extraVaults(passes: Passes?): number
	local total = 0
	for _, pass in Products.Passes do
		if pass.extraVaults ~= nil and ProductRules.owns(passes, pass.id) then
			total += pass.extraVaults
		end
	end
	return total
end

-- Plafond du revenu hors ligne en heures : le plus grand entre la base et celui des passes possédés.
function ProductRules.offlineCapHours(passes: Passes?, baseHours: number): number
	local hours = baseHours
	for _, pass in Products.Passes do
		if pass.offlineCapHours ~= nil and ProductRules.owns(passes, pass.id) then
			hours = math.max(hours, pass.offlineCapHours)
		end
	end
	return hours
end

-- Pièces versées par un pack : `minutes` de revenu par seconde actuel, avec un minimum, plafonné. Toujours un entier >= 1.
-- `rebirthThreshold` (optionnel) : seuil de pièces du Rebirth en cours ; le pack ne verse jamais plus de Products.MaxPackShareOfThreshold de ce seuil.
function ProductRules.coinsForPack(pack: Products.CoinPack, incomePerSecond: number, rebirthThreshold: number?): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	local amount = math.floor(income * 60 * pack.minutes)
	local value = math.clamp(math.max(amount, pack.minCoins), 1, Products.MaxPackCoins)
	if rebirthThreshold ~= nil and rebirthThreshold > 0 then
		value = math.min(value, math.max(1, math.floor(rebirthThreshold * Products.MaxPackShareOfThreshold)))
	end
	return value
end

return ProductRules
