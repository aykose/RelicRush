--!strict

-- Règles pures du Rebirth, partagées serveur (qui décide) et client (qui affiche l'écran de confirmation). Aucun accès au
-- jeu ni à la sauvegarde : tout arrive par argument, donc tout est testable sans joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Config.Cosmetics)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local RebirthRules = {}

-- Pièces nécessaires pour passer du niveau `level` au suivant.
function RebirthRules.threshold(level: number): number
	return math.floor(Settings.Rebirth.baseThreshold * Settings.Rebirth.thresholdFactor ^ level)
end

-- Multiplicateur de revenu permanent d'un niveau de Rebirth.
function RebirthRules.incomeMultiplier(level: number): number
	return 1 + Settings.Rebirth.incomeBonus * level
end

-- Nombre de vitrines d'un niveau de Rebirth (plafonné).
function RebirthRules.slotsFor(level: number): number
	return math.min(Settings.Museum.startingSlots + Settings.Rebirth.slotsPerRebirth * level, Settings.Museum.maxSlots)
end

function RebirthRules.canRebirth(coins: number, level: number): boolean
	return coins >= RebirthRules.threshold(level)
end

-- Cette relique survit au Rebirth. Un item inconnu de la config est GARDÉ : on ne perd jamais une relique par erreur.
function RebirthRules.isKept(itemId: string): boolean
	local rarity = RelicInfo.getItemRarity(itemId)
	return rarity == nil or rarity.order >= Settings.Rebirth.keepFromOrder
end

-- Reliques qui seront perdues, et nombre de reliques gardées. relics : table de sauvegarde (id -> { item = ... }).
function RebirthRules.plan(relics: { [string]: { item: string } }): ({ string }, number)
	local lost: { string } = {}
	local kept = 0
	for id, record in relics do
		if RebirthRules.isKept(record.item) then
			kept += 1
		else
			table.insert(lost, id)
		end
	end
	return lost, kept
end

-- Cosmétique offert en atteignant ce niveau, nil s'il n'y en a pas.
function RebirthRules.rewardFor(level: number): Cosmetics.Cosmetic?
	for _, reward in Cosmetics.Rewards do
		if reward.rebirth == level then
			return reward
		end
	end
	return nil
end

return RebirthRules
