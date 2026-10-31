--!strict

-- Partie données du musée : quelle relique est dans quelle vitrine. Les vitrines visibles viendront plus tard.
-- Les fonctions *Data travaillent sur la table de sauvegarde (pures, testables) ; les autres prennent un Player.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local DataService = require(script.Parent.DataService)

local MuseumService = {}

-- Première vitrine libre parmi celles débloquées, nil si le musée est plein.
function MuseumService.findFreeSlot(data: DataService.PlayerData): number?
	local used: { [number]: boolean } = {}
	for _, record in data.relics do
		if record.slot ~= nil then
			used[record.slot] = true
		end
	end
	for slot = 1, data.slots do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

-- Revenu par seconde de toutes les reliques posées en vitrine débloquée. Les reliques sans vitrine ne rapportent rien.
function MuseumService.getIncomeData(data: DataService.PlayerData): number
	local total = 0
	for _, record in data.relics do
		if record.slot ~= nil and record.slot >= 1 and record.slot <= data.slots then
			total += RelicInfo.getIncome(record.item, record.mutation) or 0
		end
	end
	return total
end

-- Pose une nouvelle relique dans la première vitrine libre. Rend son identifiant, ou nil et une clé d'erreur.
function MuseumService.addRelic(player: Player, itemId: string, mutationId: string?): (string?, string?)
	local data = DataService.get(player)
	if data == nil or RelicInfo.getItem(itemId) == nil then
		return nil, "err.tryAgain"
	end
	if mutationId ~= nil and RelicInfo.getMutation(mutationId) == nil then
		return nil, "err.tryAgain"
	end
	local slot = MuseumService.findFreeSlot(data)
	if slot == nil then
		return nil, "err.museumFull"
	end
	local relicId = HttpService:GenerateGUID(false)
	data.relics[relicId] = { item = itemId, mutation = mutationId, slot = slot }
	return relicId, nil
end

-- Revenu par seconde du joueur, 0 si son profil n'est pas chargé.
function MuseumService.getIncome(player: Player): number
	local data = DataService.get(player)
	return if data then MuseumService.getIncomeData(data) else 0
end

return MuseumService
