--!strict

-- Parrainage (refonte 2026-12-19, section 8) : un joueur invite un ami Roblox avec l'invitation officielle (InviteUI, données de lancement
-- « ref:<UserId> »). Quand l'ami, NOUVEAU, a joué 5 minutes sur le même serveur que son parrain, les deux reçoivent une relique Rare
-- (vitrine libre, sinon réserve : jamais perdue). Toutes les conditions sont dans ReferralRules (pures, testées) ; ici on ne fait que lire
-- l'état du jeu et verser. Interrupteur : Settings.Features.referral. ÉCRIT SANS STUDIO (2026-12-19).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReferralRules = require(ReplicatedStorage.Shared.ReferralRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local FriendService = require(script.Parent.FriendService)
local RelicFactory = require(script.Parent.RelicFactory)

local ReferralService = {}

local joinedAt: { [Player]: number } = {}
local playTimeBefore: { [Player]: number } = {}

local notifyRemote: RemoteEvent

local function enabled(): boolean
	return Settings.Features.referral == true
end

local function dayNumber(now: number): number
	return math.floor(now / 86400)
end

local function rewardsToday(data: DataService.PlayerData, now: number): number
	return if data.pit.referral.day == dayNumber(now) then data.pit.referral.count else 0
end

local function grant(player: Player, data: DataService.PlayerData)
	local roll = RelicFactory.rollFixedRarity("Classic", Social2.Referral.rewardRarity, { wing = "Classic" })
	if roll ~= nil then
		CrateService.grantRelic(player, data, roll.itemId, roll.mutationId)
	end
	notifyRemote:FireClient(player, "ok.referral")
end

local function tryReward(invitee: Player)
	local data = DataService.get(invitee)
	if data == nil or data.pit.referral.by == 0 or data.pit.referral.rewarded then
		return
	end
	local inviter = Players:GetPlayerByUserId(data.pit.referral.by)
	local inviterData = if inviter then DataService.get(inviter) else nil
	if inviter == nil or inviterData == nil then
		return -- le parrain doit être sur le même serveur (l'invitation y amène l'ami)
	end
	local now = os.time()
	if now - (joinedAt[invitee] or now) < Social2.Referral.minSessionSeconds then
		return -- on attend les 5 minutes AVANT de juger (la vérification d'amitié de FriendService a le temps d'arriver)
	end
	local refusal = ReferralRules.check({
		inviterId = inviter.UserId,
		inviteeId = invitee.UserId,
		areFriends = FriendService.areFriends(invitee, inviter),
		inviteePlayTimeBefore = playTimeBefore[invitee] or math.huge,
		inviteeAlreadyReferred = data.pit.referral.rewarded,
		sessionSeconds = now - (joinedAt[invitee] or now),
		inviterRewardsToday = rewardsToday(inviterData, now),
	})
	if refusal == "err.referral.wait" then
		return -- pas encore 5 minutes : on réessaiera
	end
	-- Toute autre réponse est définitive pour cet invité : on ne réessaie plus (et on ne prévient personne, pour ne pas spammer).
	data.pit.referral.rewarded = true
	if refusal ~= nil then
		return
	end
	local referral = inviterData.pit.referral
	if referral.day ~= dayNumber(now) then
		referral.day, referral.count = dayNumber(now), 0
	end
	referral.count += 1
	grant(invitee, data)
	grant(inviter, inviterData)
end

function ReferralService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	DataService.onLoaded(function(player: Player, data: DataService.PlayerData)
		joinedAt[player] = os.time()
		playTimeBefore[player] = data.playTime
		if not enabled() or data.pit.referral.by ~= 0 or data.pit.referral.rewarded then
			return
		end
		local ok, joinData = pcall(function()
			return player:GetJoinData()
		end)
		local inviterId = if ok and type(joinData) == "table" then ReferralRules.decode(joinData.LaunchData) else nil
		if inviterId ~= nil and inviterId ~= player.UserId then
			data.pit.referral.by = inviterId
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil
		playTimeBefore[player] = nil
	end)
end

function ReferralService.start()
	if not enabled() then
		return
	end
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(tryReward, player)
				if not ok then
					warn("[ReferralService] " .. tostring(err))
				end
			end
		end
	end)
end

return ReferralService
