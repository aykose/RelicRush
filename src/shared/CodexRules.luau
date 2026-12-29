--!strict

-- Règles du Catalogue (Codex), PURES et partagées serveur / client : découverte d'une relique, comptage par Aile, sets complets, bonus de revenu. Le serveur est la seule autorité
-- (data.codex) ; le client reçoit la liste en attribut et ne fait que l'afficher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Codex = require(ReplicatedStorage.Shared.Config.Codex)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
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

-- MUTATIONS (2026-12-29) : on retient chaque COUPLE relique + mutation déjà possédé, jamais retiré. Le Catalogue s'en sert de filtre.
local mutationById: { [string]: Mutations.Mutation } = {}
for _, mutation in Mutations.List do
	mutationById[mutation.id] = mutation
end

export type MutationCodex = { [string]: Codex } -- mutation -> reliques possédées avec elle

local function note(found: MutationCodex, mutationId: any, itemId: any)
	if type(mutationId) ~= "string" or type(itemId) ~= "string" then
		return
	end
	if mutationById[mutationId] == nil or RelicInfo.getItem(itemId) == nil then
		return
	end
	local items = found[mutationId]
	if items == nil then
		items = {}
		found[mutationId] = items
	end
	items[itemId] = true
end

-- Copie propre de la sauvegarde : seulement les reliques et mutations connues de la config.
function CodexRules.cleanMutations(raw: any): MutationCodex
	local clean: MutationCodex = {}
	if type(raw) == "table" then
		for mutationId, items in raw do
			if type(items) == "table" then
				for itemId, owned in items do
					if owned == true then
						note(clean, mutationId, itemId)
					end
				end
			end
		end
	end
	return clean
end

-- Ajoute à `found` ces reliques (musée ou Réserve), pour celles qui portent une mutation.
function CodexRules.discoverMutations(found: MutationCodex, records: { [any]: any })
	for _, record in records do
		note(found, record.mutation, record.item)
	end
end

-- « Marble=a,b;Sand=c », trié : publié au client en attribut du joueur.
function CodexRules.encodeMutations(found: MutationCodex): string
	local parts = {}
	for mutationId, items in found do
		table.insert(parts, mutationId .. "=" .. CodexRules.encode(items))
	end
	table.sort(parts)
	return table.concat(parts, ";")
end

function CodexRules.decodeMutations(value: any): MutationCodex
	local found: MutationCodex = {}
	if type(value) == "string" then
		for mutationId, items in string.gmatch(value, "([^=;]+)=([^;]*)") do
			found[mutationId] = CodexRules.decode(items)
		end
	end
	return found
end

-- Choix du menu « Mutation » pour une Aile : les siennes, de la plus fréquente à la plus rare, puis celles d'événement déjà trouvées dans cette Aile.
function CodexRules.mutationChoices(wingId: string, found: MutationCodex): { Mutations.Mutation }
	local list: { Mutations.Mutation } = {}
	for _, mutation in Mutations.List do
		local listed = mutation.event == nil and (mutation.wing == nil or mutation.wing == wingId)
		if not listed then
			for itemId in found[mutation.id] or {} do
				local item = RelicInfo.getItem(itemId)
				if item ~= nil and item.wing == wingId then
					listed = true
				end
			end
		end
		if listed then
			table.insert(list, mutation)
		end
	end
	table.sort(list, function(a: Mutations.Mutation, b: Mutations.Mutation): boolean
		return a.order < b.order
	end)
	return list
end

return CodexRules
