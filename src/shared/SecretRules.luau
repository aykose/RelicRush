--!strict

-- Règles PURES de l'Aile Secrète (Config/SecretWing) : Aile finie à 100 %, récompenses dues, tirage des variantes, nettoyage de la sauvegarde.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local SecretRules = {}

export type Set = { [string]: boolean }
export type State = {
	taken: Set, -- reliques de l'Aile Secrète déjà versées par ce service (une fois par compte, même vendues ou perdues)
}

function SecretRules.newState(): State
	return { taken = {} }
end

local function cleanSet(raw: any): Set
	local out: Set = {}
	if type(raw) == "table" then
		for id, value in raw do
			if type(id) == "string" and value == true and RelicInfo.getItem(id) ~= nil then
				out[id] = true
			end
		end
	end
	return out
end

function SecretRules.sanitize(raw: any): State
	if type(raw) ~= "table" then
		return SecretRules.newState()
	end
	return { taken = cleanSet(raw.taken) }
end

-- (découvertes, total) des reliques TIRABLES d'une Aile.
function SecretRules.progress(codex: Set, wingId: string): (number, number)
	local found, total = 0, 0
	for _, item in Relics.Items do
		if item.wing == wingId and item.obtainable ~= false then
			total += 1
			if codex[item.id] == true then
				found += 1
			end
		end
	end
	return found, total
end

-- Reliques d'Aile finie à verser maintenant.
function SecretRules.pendingRewards(codex: Set, state: State): { string }
	local due: { string } = {}
	for _, reward in SecretWing.Rewards do
		if state.taken[reward.item] ~= true then
			local found, total = SecretRules.progress(codex, reward.wing)
			if total > 0 and found == total then
				table.insert(due, reward.item)
			end
		end
	end
	return due
end

-- La relique de base `itemId` vient d'être tirée : rend sa variante secrète 1 fois sur SecretWing.variantOdds, sinon `itemId`.
-- Seulement si le joueur a DÉJÀ débloqué la base au Catalogue : la première est toujours la vraie. `random` : [0, 1).
function SecretRules.rollVariant(codex: Set, itemId: string, random: number): string
	local variant = RelicInfo.variantOf(itemId)
	if not Settings.Features.secretWing or variant == nil or codex[itemId] ~= true then
		return itemId
	end
	return if random * SecretWing.variantOdds < 1 then variant else itemId
end

-- Le même tirage pour un joueur : une relique EXIGÉE par son prochain Rebirth et qu'il n'a pas encore n'est jamais remplacée.
function SecretRules.rollFor(
	data: {
		codex: Set,
		rebirths: number,
		relics: { [string]: { item: string } },
		loot: { reserve: { { item: string } } },
	},
	itemId: string,
	random: number
): string
	local got = SecretRules.rollVariant(data.codex, itemId, random)
	if got == itemId or not RebirthRules.isRequiredItem(itemId, data.rebirths) then
		return got
	end
	for _, record in data.relics do
		if record.item == itemId then
			return got
		end
	end
	for _, entry in data.loot.reserve do
		if entry.item == itemId then
			return got
		end
	end
	return itemId
end

return SecretRules
