--!strict

-- Règles pures des Fouilles par Aile, partagées serveur (qui décide) et client (qui affiche le cadenas). Aucune lecture de sauvegarde ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Digs = require(ReplicatedStorage.Shared.Config.Digs)
local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local WingRules = require(ReplicatedStorage.Shared.WingRules)

local DigRules = {}

local byId: { [string]: Digs.Dig } = {}
for _, dig in Digs.List do
	byId[dig.id] = dig
end

function DigRules.get(digId: any): Digs.Dig?
	if type(digId) ~= "string" then
		return nil
	end
	return byId[digId]
end

-- Fouille du Tombeau d'une Aile (docs/PLAN_TOMBEAUX.md) : la Fouille activée de cette Aile ; repli : la Fouille du tutoriel (Classique).
function DigRules.tombDigFor(wing: string): Digs.Dig?
	local fallback: Digs.Dig? = nil
	for _, dig in Digs.List do
		if dig.enabled and dig.wing == wing then
			return dig
		end
		if dig.enabled and dig.tutorial and fallback == nil then
			fallback = dig
		end
	end
	return fallback
end

-- Le joueur peut partir dans cette Fouille : elle existe, elle est activée, et son Aile est débloquée par son niveau de Rebirth. Un identifiant inconnu,
-- d'un autre type que du texte, ou désactivé est refusé (le client n'est jamais cru).
function DigRules.isUnlocked(digId: any, rebirths: number): boolean
	local dig = DigRules.get(digId)
	return dig ~= nil and dig.enabled and WingRules.isUnlocked(dig.wing, rebirths)
end

-- Fouilles que ce joueur peut lancer, dans l'ordre de la config.
function DigRules.listFor(rebirths: number): { Digs.Dig }
	local out: { Digs.Dig } = {}
	for _, dig in Digs.List do
		if DigRules.isUnlocked(dig.id, rebirths) then
			table.insert(out, dig)
		end
	end
	return out
end

-- Fouille proposée par défaut : celle de l'Aile la plus avancée que le joueur a débloquée (la dernière de la liste).
function DigRules.defaultFor(rebirths: number): Digs.Dig?
	local list = DigRules.listFor(rebirths)
	return list[#list]
end

-- Une Fouille activée est-elle complète ? Rend (ok, raison). Sert aux tests et au démarrage : une Fouille cassée ne doit jamais partir.
function DigRules.validate(dig: Digs.Dig): (boolean, string?)
	if WingRules.get(dig.wing) == nil then
		return false, "wing inconnue"
	end
	if not dig.enabled then
		return true, nil
	end
	local known: { [string]: boolean } = {}
	for _, enemy in Combat.Enemies do
		known[enemy.id] = true
	end
	if not known[dig.bossId] then
		return false, "boss inconnu"
	end
	if dig.arenas < 1 or dig.arenaPrefix == "" then
		return false, "arènes manquantes"
	end
	local variant = Labyrinth.Variants[dig.variant]
	local tutorialVariant = Labyrinth.Variants[dig.tutorialVariant]
	if variant == nil or tutorialVariant == nil then
		return false, "variante de labyrinthe inconnue"
	end
	if #dig.waves < variant.maze.combatRooms then
		return false, "pas assez de vagues"
	end
	if dig.tutorial and #dig.tutorialWaves < tutorialVariant.maze.combatRooms then
		return false, "pas assez de vagues d'entraînement" -- seulement exigé d'une Fouille qui sert de Faille d'entraînement
	end
	for _, list in { dig.waves, dig.tutorialWaves } do
		for _, wave in list do
			for _, group in wave do
				if not known[group.type] or group.count < 1 then
					return false, "ennemi inconnu dans une vague"
				end
			end
		end
	end
	local reward = dig.reward
	if reward ~= nil and (RelicInfo.getItem(reward.item) == nil or reward.mutationLuck < 1) then
		return false, "relique de Fouille inconnue"
	end
	if reward ~= nil then
		for _, key in { reward.pieceKey, reward.placedKey, reward.reservedKey, reward.endKey, reward.endReserveKey } do
			if type(key) ~= "string" or key == "" then
				return false, "relique de Fouille : texte manquant"
			end
		end
	end
	return true, nil
end

return DigRules
