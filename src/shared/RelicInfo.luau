--!strict

-- Accès par identifiant aux données de Relics et Mutations, et calculs dérivés (prix, revenu).
-- Fonctions pures, partagées serveur/client. Retournent nil pour un identifiant inconnu : la sauvegarde
-- ne perd jamais une relique dont l'item aurait disparu de la config, le code appelant doit gérer nil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)

local itemsById: { [string]: Relics.Item } = {}
for _, item in Relics.Items do
	itemsById[item.id] = item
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

-- Prix en pièces : celui de la rareté (la mutation ne change pas le prix).
function RelicInfo.getPrice(itemId: string): number?
	local rarity = RelicInfo.getItemRarity(itemId)
	return if rarity then rarity.price else nil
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
	return math.floor(rarity.income * multiplier)
end

return RelicInfo
