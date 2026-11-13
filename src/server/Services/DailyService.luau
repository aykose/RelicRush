--!strict

-- Récompense de connexion côté SERVEUR. Le client n'envoie qu'une intention (DailyClaim, sans paramètre) ; le serveur calcule le jour UTC avec os.time(), vérifie qu'aucune réclamation
-- n'a eu lieu aujourd'hui, verse la récompense du jour du cycle puis la note comme réclamée dans la même section SANS yield (jamais l'une sans l'autre, jamais deux fois). Si la
-- récompense ne peut pas être versée (stock de caisses plein, plafond de tickets ou de pièces), RIEN n'est noté : le joueur réessaiera. Un jour raté ne fait rien perdre (pause sans perte).
-- Les Fragments, pièces, caisses et tickets passent par leurs services propriétaires (FragmentService, EconomyService, CrateService) ; la potion de chance par BoostService. Un jour peut contenir
-- plusieurs éléments (jour 2 : caisse + ticket ; jour 7 : caisse + relique garantie) : la réclamation reste tout ou rien (voir giveReward).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BoostService = require(script.Parent.BoostService)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)

local CLAIM_COOLDOWN = 0.5 -- secondes entre deux demandes d'un même joueur
local MAX_TICKETS = 9999

local DailyService = {}

local lastClaim: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

-- Attributs d'affichage ; le serveur ne les relit jamais.
local function publish(player: Player, data: DataService.PlayerData)
	player:SetAttribute("DailyNext", data.daily.next)
	player:SetAttribute("DailyLastDay", data.daily.last)
end

-- Verse une récompense (un ou plusieurs éléments) de façon ATOMIQUE : tout est vérifié AVANT de verser quoi que ce soit (place pour les caisses, plafond de tickets, vitrine ou réserve pour la
-- relique garantie, durée de la potion) ; ensuite l'élément qui peut être refusé (pièces ou Fragments, au plus un par jour : Config/DailyReward) est versé EN PREMIER, puis le reste, qui ne peut plus
-- échouer. Rend true si tout a été versé ; sinon RIEN n'a changé. Aucun yield : l'appelant note « réclamé » dans la même section.
local function giveReward(player: Player, data: DataService.PlayerData, reward: DailyReward.Reward): boolean
	-- 1. Vérifications, sans rien écrire.
	local crates, tickets = 0, 0
	local relicItem: string? = nil
	local relicMutation: string? = nil
	for _, part in reward.parts do
		if part.kind == "crate" then
			crates += part.count or 1
		elseif part.kind == "tickets" then
			tickets += part.count or 0
		elseif part.kind == "luck" then
			if (part.minutes or 0) <= 0 then
				return false
			end
		elseif part.kind == "guaranteedRelic" then
			if relicItem ~= nil or not CrateService.canGrantRelic(data) then
				return false
			end
			local order = DailyRules.guaranteedOrder(
				CrateService.bestRarityOrder(data),
				DailyReward.guaranteedRelicOffset,
				DailyReward.guaranteedRelicMaxOrder
			)
			relicItem, relicMutation = CrateService.rollRelicOfOrder(data, order)
			if relicItem == nil then
				return false
			end
		elseif part.kind ~= "coins" and part.kind ~= "fragments" then
			return false -- élément inconnu : refus plutôt que de verser à moitié
		end
	end
	if crates > 0 and not CrateService.canAddCrates(player, crates) then
		return false
	end
	if tickets > 0 and (tickets < 1 or data.digs.tickets + tickets > MAX_TICKETS) then
		return false
	end
	-- 2. L'élément refusable d'abord (pièces ou Fragments) : s'il est refusé, rien d'autre n'a encore été écrit.
	for _, part in reward.parts do
		if part.kind == "coins" then
			local amount = DailyRules.coinsFor(
				part,
				EconomyService.getEffectiveIncome(player),
				RebirthRules.threshold(data.rebirths)
			)
			if not EconomyService.add(player, amount) then
				return false
			end
		elseif part.kind == "fragments" then
			if not FragmentService.add(player, part.count or 0) then
				return false
			end
		end
	end
	-- 3. Le reste, déjà vérifié (aucun yield entre les vérifications et ces écritures).
	for _, part in reward.parts do
		if part.kind == "crate" then
			if not CrateService.addCrates(player, "basic", part.count or 1) then
				warn(`[DailyService] caisse refusée après vérification pour {player.Name}`) -- ne devrait pas arriver
			end
		elseif part.kind == "tickets" then
			data.digs.tickets += part.count or 0
			player:SetAttribute("ExpeditionTickets", data.digs.tickets)
		elseif part.kind == "luck" then
			BoostService.activate(part.minutes or 0, part.multiplier or 1, DailyReward.maxLuckStackMinutes)
			for _, other in Players:GetPlayers() do
				notify(other, "ok.luckPotion") -- tout le serveur en profite : tout le serveur le sait
			end
		elseif part.kind == "guaranteedRelic" and relicItem ~= nil then
			CrateService.grantRelic(player, data, relicItem, relicMutation)
			EconomyService.refreshIncome(player)
			CrateService.publish(player)
		end
	end
	return true
end

local function handleClaim(player: Player)
	local clock = os.clock()
	if clock - (lastClaim[player] or -math.huge) < CLAIM_COOLDOWN then
		return
	end
	lastClaim[player] = clock
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local now = os.time()
	if not DailyRules.canClaim(data.daily, now) then
		notify(player, "err.daily.already")
		return
	end
	local reward = DailyRules.rewardAt(data.daily.next)
	if reward == nil then
		return
	end
	-- Versement puis note « réclamé » dans la même section, sans yield.
	if not giveReward(player, data, reward) then
		notify(player, "err.daily.full") -- plafond atteint (caisses, tickets, pièces) : le joueur réessaiera
		return
	end
	DailyRules.markClaimed(data.daily, now)
	publish(player, data)
	notify(player, "ok.daily.claimed")
end

-- À appeler après Remotes.create() et CrateService.init(), avant DataService.start().
function DailyService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.DailyClaim).OnServerEvent:Connect(handleClaim)
	DataService.onLoaded(function(player, data)
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

return DailyService
