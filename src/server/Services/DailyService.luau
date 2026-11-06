--!strict

-- Récompense de connexion côté SERVEUR. Le client n'envoie qu'une intention (DailyClaim, sans paramètre) ; le serveur calcule le jour UTC avec os.time(), vérifie qu'aucune réclamation
-- n'a eu lieu aujourd'hui, verse la récompense du jour du cycle puis la note comme réclamée dans la même section SANS yield (jamais l'une sans l'autre, jamais deux fois). Si la
-- récompense ne peut pas être versée (stock de caisses plein, plafond de tickets ou de pièces), RIEN n'est noté : le joueur réessaiera. Un jour raté ne fait rien perdre (pause sans perte).
-- Les Fragments, pièces, caisses et tickets passent par leurs services propriétaires (FragmentService, EconomyService, CrateService) ; la potion de chance par BoostService.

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

-- Verse une récompense. Rend true si elle a été versée en entier (sinon rien n'a changé).
local function giveReward(player: Player, data: DataService.PlayerData, reward: DailyReward.Reward): boolean
	if reward.kind == "coins" then
		local amount = DailyRules.coinsFor(
			reward,
			EconomyService.getEffectiveIncome(player),
			RebirthRules.threshold(data.rebirths)
		)
		return EconomyService.add(player, amount)
	elseif reward.kind == "tickets" then
		local count = reward.count or 0
		if count < 1 or data.digs.tickets + count > MAX_TICKETS then
			return false
		end
		data.digs.tickets += count
		player:SetAttribute("ExpeditionTickets", data.digs.tickets)
		return true
	elseif reward.kind == "fragments" then
		return FragmentService.add(player, reward.count or 0)
	elseif reward.kind == "crate" then
		return CrateService.addCrates(player, "basic", reward.count or 1)
	elseif reward.kind == "luck" then
		if (reward.minutes or 0) <= 0 then
			return false
		end
		BoostService.activate(reward.minutes or 0, reward.multiplier or 1, DailyReward.maxLuckStackMinutes)
		for _, other in Players:GetPlayers() do
			notify(other, "ok.luckPotion") -- tout le serveur en profite : tout le serveur le sait
		end
		return true
	end
	return false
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
