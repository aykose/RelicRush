--!strict

-- Event du Nouvel An côté SERVEUR : paliers de la Route de Minuit, titre, bonus d'amis au début et à la fin. Le client n'envoie que
-- NewYearClaim (sans paramètre) : le serveur prend le palier suivant s'il est atteint, le verse, puis le note, sans yield.
-- Les boosts sont lus directement dans NewYearRules (EconomyService, BoostService, FriendService) ; minuit est lancé par EventService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
local DailyService = require(script.Parent.DailyService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FriendService = require(script.Parent.FriendService)
local FunnelService = require(script.Parent.FunnelService)
local NewYearPoints = require(script.Parent.NewYearPoints)
local PitService = require(script.Parent.PitService)

local CLAIM_COOLDOWN = 0.5

local NewYearService = {}

local lastClaim: { [Player]: number } = {}

local function publishTitle(player: Player, data: DataService.PlayerData)
	local title = NewYear.Tiers[#NewYear.Tiers].title
	player:SetAttribute("EventTitle", if title ~= nil and data.cosmetics[title] then title else nil)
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
	local notify = Remotes.get(Remotes.Names.Notify)
	local index = NewYearRules.claimable(data.newYear, EventClock.now())
	if index == nil then
		notify:FireClient(player, "err.newYear.notReady")
		return
	end
	local tier = NewYear.Tiers[index]
	-- Seul grantParts peut refuser (stock plein) : il passe en premier, rien n'est noté s'il refuse.
	if #tier.parts > 0 and not DailyService.grantParts(player, data, { parts = tier.parts }) then
		notify:FireClient(player, "err.playgift.full")
		return
	end
	data.newYear.claimed = index
	if tier.title ~= nil then
		data.cosmetics[tier.title] = true
	end
	if tier.dynamite ~= nil then
		PitService.addDynamite(player, tier.dynamite)
	end
	if tier.relic ~= nil then
		local item = RelicInfo.getItem(tier.relic)
		CrateService.grantRelic(player, data, tier.relic, nil) -- vitrine libre, sinon Réserve
		CrateService.publish(player)
		if item ~= nil then
			Remotes.get(Remotes.Names.RestoreReveal)
				:FireClient(player, { itemId = tier.relic, rarityId = item.rarity, titleKey = "newYear.reveal" })
		end
	end
	EconomyService.refreshIncome(player)
	publishTitle(player, data)
	NewYearPoints.publish(player, data)
	notify:FireClient(player, "ok.newYear.claimed")
	AnalyticsHub.event(player, "NewYearTier", index)
	FunnelService.newYear(player, 2 + index)
end

-- À appeler après PitService.init(), avant DataService.start().
function NewYearService.init()
	Remotes.get(Remotes.Names.NewYearClaim).OnServerEvent:Connect(handleClaim)
	DataService.onLoaded(function(player, data)
		NewYearPoints.publish(player, data)
		publishTitle(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

function NewYearService.start()
	task.spawn(function()
		local on = false
		while true do
			local isOn = NewYearRules.isOn(EventClock.now())
			if isOn ~= on then
				on = isOn
				FriendService.refreshAll() -- le bonus d'amis change au début et à la fin
			end
			if isOn then
				for _, player in Players:GetPlayers() do
					FunnelService.newYear(player, 1)
				end
			end
			task.wait(5)
		end
	end)
end

return NewYearService
