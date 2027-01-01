--!strict

-- Accès par identifiant aux données de Relics et Mutations, et calculs dérivés (prix, revenu).
-- Fonctions pures, partagées serveur/client. Retournent nil pour un identifiant inconnu : la sauvegarde
-- ne perd jamais une relique dont l'item aurait disparu de la config, le code appelant doit gérer nil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local itemsById: { [string]: Relics.Item } = {}
for _, item in Relics.Items do
	itemsById[item.id] = item
end

-- Relique de base -> sa variante secrète.
local variantByBase: { [string]: string } = {}
for _, item in Relics.Items do
	if item.base ~= nil then
		variantByBase[item.base] = item.id
	end
end

local raritiesById: { [string]: Relics.Rarity } = {}
for _, rarity in Relics.Rarities do
	raritiesById[rarity.id] = rarity
end

local mutationsById: { [string]: Mutations.Mutation } = {}
for _, mutation in Mutations.List do
	mutationsById[mutation.id] = mutation
end

local RelicInfo = {}

function RelicInfo.getItem(itemId: string): Relics.Item?
	return itemsById[itemId]
end

function RelicInfo.getRarity(rarityId: string): Relics.Rarity?
	return raritiesById[rarityId]
end

function RelicInfo.getMutation(mutationId: string): Mutations.Mutation?
	return mutationsById[mutationId]
end

-- Rareté d'un item, nil si l'item ou sa rareté n'existent pas.
function RelicInfo.getItemRarity(itemId: string): Relics.Rarity?
	local item = itemsById[itemId]
	return if item then raritiesById[item.rarity] else nil
end

-- Relique unique de l'Aile Secrète : ni vente, ni vol, gardée au Rebirth (elle ne se regagne pas). L'échange est permis.
function RelicInfo.isUnique(itemId: string): boolean
	local item = itemsById[itemId]
	return item ~= nil and item.unique == true
end

-- Variante secrète de cette relique de base (nil s'il n'y en a pas).
function RelicInfo.variantOf(baseId: string): string?
	return variantByBase[baseId]
end

function RelicInfo.isVariant(itemId: string): boolean
	local item = itemsById[itemId]
	return item ~= nil and item.base ~= nil
end

-- Prix en pièces : celui de la rareté (la mutation ne change pas le prix).
function RelicInfo.getPrice(itemId: string): number?
	local rarity = RelicInfo.getItemRarity(itemId)
	return if rarity then rarity.price else nil
end

-- Prix de revente, nil si l'item est inconnu ou unique (Aile Secrète). Règle unique, utilisée par le serveur (qui décide) et le client (qui
-- affiche) : une fraction du prix de base de la rareté, jamais la valeur d'une mutation (acheter puis revendre perd toujours de
-- l'argent). TOUTE relique se vend, quelles que soient sa rareté et sa mutation (décision du propriétaire, 2026-12-22 ; avant, les
-- mutées et les Légendaire+ étaient refusées). `mutationId` est gardé pour les appelants : il ne change pas le prix.
function RelicInfo.getSellPrice(itemId: string, _mutationId: string?): number?
	local rarity = RelicInfo.getItemRarity(itemId)
	if rarity == nil or RelicInfo.isUnique(itemId) then
		return nil
	end
	return math.floor(rarity.price * Settings.Museum.sellRate)
end

-- Revenu par seconde, entier : revenu de la rareté x multiplicateur de la mutation (1 si aucune).
function RelicInfo.getIncome(itemId: string, mutationId: string?): number?
	local rarity = RelicInfo.getItemRarity(itemId)
	if rarity == nil then
		return nil
	end
	local multiplier = 1
	if mutationId ~= nil then
		local mutation = mutationsById[mutationId]
		if mutation ~= nil then
			multiplier = mutation.multiplier
		end
	end
	local item = itemsById[itemId]
	return math.floor((item.income or rarity.income) * multiplier)
end

return RelicInfo
