--!strict

-- Règles du Catalogue (Codex), PURES et partagées serveur / client : découverte d'une relique, comptage par Aile, sets complets, bonus de revenu. Le serveur est la seule autorité
-- (data.codex) ; le client reçoit la liste en attribut et ne fait que l'afficher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Codex = require(ReplicatedStorage.Shared.Config.Codex)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)

local CodexRules = {}

export type Codex = { [string]: boolean } -- identifiant d'item -> découvert

-- Marque un item comme découvert. Rend true si c'est une NOUVELLE découverte (item connu de la config, pas encore dans le Codex).
function CodexRules.discover(codex: Codex, itemId: string): boolean
	if RelicInfo.getItem(itemId) == nil or codex[itemId] == true then
		return false
	end
	codex[itemId] = true
	return true
end

-- Nombre de reliques découvertes par Aile (les items inconnus de la config sont ignorés).
function CodexRules.countByWing(codex: Codex): { [string]: number }
	local counts: { [string]: number } = {}
	if (codex :: any) == nil then
		return counts -- données anciennes ou incomplètes : aucun item découvert
	end
	for itemId, found in codex do
		local item = if found then RelicInfo.getItem(itemId) else nil
		if item ~= nil then
			counts[item.wing] = (counts[item.wing] or 0) + 1
		end
	end
	return counts
end

-- Nombre de sets complets (de Codex.setSize reliques découvertes) toutes Ailes confondues.
function CodexRules.sets(codex: Codex): number
	local total = 0
	for _, count in CodexRules.countByWing(codex) do
		total += count // Codex.setSize
	end
	return total
end

-- Bonus de revenu d'UNE Aile (0,2 = +20 %) : +5 % par set complet de CETTE Aile, applicable UNIQUEMENT au revenu des reliques de cette Aile (décision de l'utilisateur, 2026-11-04).
-- Plafonné par Aile (`Codex.maxBonus`).
function CodexRules.bonusForWing(codex: Codex, wingId: string): number
	if wingId == SecretWing.id then
		return 0 -- Aile Secrète : pour la collection, pas pour le revenu
	end
	local count = CodexRules.countByWing(codex)[wingId] or 0
	return math.min(Codex.maxBonus, (count // Codex.setSize) * Codex.bonusPerSet)
end

-- Bonus de toutes les Ailes d'un coup : identifiant d'Aile -> bonus (seulement celles qui ont au moins un set).
function CodexRules.bonuses(codex: Codex): { [string]: number }
	local result: { [string]: number } = {}
	for wingId, count in CodexRules.countByWing(codex) do
		local sets = count // Codex.setSize
		if sets > 0 and wingId ~= SecretWing.id then
			result[wingId] = math.min(Codex.maxBonus, sets * Codex.bonusPerSet)
		end
	end
	return result
end

-- Liste des items découverts sous forme de texte « a,b,c » (trié) : publiée au client en attribut du joueur.
function CodexRules.encode(codex: Codex): string
	local ids = {}
	for itemId, found in codex do
		if found and RelicInfo.getItem(itemId) ~= nil then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

-- Lecture côté client de la liste publiée.
function CodexRules.decode(text: any): Codex
	local codex: Codex = {}
	if type(text) == "string" then
		for itemId in string.gmatch(text, "[^,]+") do
			codex[itemId] = true
		end
	end
	return codex
end

return CodexRules
