--!strict

-- Règles du Catalogue (Codex), PURES et partagées serveur / client : découverte d'une relique, comptage par Aile, sets complets, bonus de revenu. Le serveur est la seule autorité
-- (data.codex) ; le client reçoit la liste en attribut et ne fait que l'afficher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Codex = require(ReplicatedStorage.Shared.Config.Codex)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)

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

-- Bonus de revenu permanent (0,15 = +15 %), plafonné.
function CodexRules.bonus(codex: Codex): number
	return math.min(Codex.maxBonus, CodexRules.sets(codex) * Codex.bonusPerSet)
end

-- Multiplicateur de revenu (1 + bonus).
function CodexRules.multiplier(codex: Codex): number
	return 1 + CodexRules.bonus(codex)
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
