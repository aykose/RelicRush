--!strict

-- Pass de Saison côté SERVEUR : XP de saison, réclamation des paliers, premium. Le client n'envoie qu'une intention (SeasonClaim : piste + palier) ; le serveur vérifie la phase de la saison,
-- le palier atteint, la piste premium, que le palier n'est pas déjà réclamé, puis verse la récompense et la note comme réclamée dans la même section SANS yield (jamais l'un sans l'autre,
-- jamais deux fois). Si la récompense ne peut pas être versée (stock de caisses plein, plafond de pièces), RIEN n'est noté : le joueur réessaiera. L'XP vient uniquement d'événements validés
-- par le serveur (achat de relique, fin d'expédition PAYÉE, Rebirth réussi, connexion) avec les plafonds de SeasonRules : le vol et le temps passé ne donnent jamais d'XP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local CLAIM_COOLDOWN = 0.25 -- secondes entre deux réclamations d'un même joueur
local MAX_TICKETS = 9999

local SeasonService = {}

local lastClaim: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

-- Attributs d'affichage ; le serveur ne les relit jamais.
local function publish(player: Player, data: DataService.PlayerData)
	local state = data.season
	player:SetAttribute("SeasonXP", state.xp)
	player:SetAttribute("SeasonPremium", state.premium)
	player:SetAttribute("SeasonClaimedFree", SeasonRules.encodeClaimed(state.claimedFree))
	player:SetAttribute("SeasonClaimedPremium", SeasonRules.encodeClaimed(state.claimedPremium))
end

local function addXp(player: Player, source: string, detail: string?)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	if SeasonRules.grantXp(data.season, source, detail, os.time()) > 0 then
		publish(player, data)
	end
end

-- Un achat de relique au tapis (appelé APRÈS l'achat réussi).
function SeasonService.onRelicBought(player: Player, itemId: string)
	local rarity = RelicInfo.getItemRarity(itemId)
	if rarity ~= nil then
		addXp(player, "relic", rarity.id)
	end
end

-- Une expédition PAYÉE (appelé par RewardService après l'écriture du journal : jamais deux fois pour la même expédition).
function SeasonService.onExpedition(player: Player, outcome: string)
	addXp(player, "expedition", outcome)
end

-- Un Rebirth réussi.
function SeasonService.onRebirth(player: Player)
	addXp(player, "rebirth", nil)
end

-- Débloque la piste premium (appelé par MonetizationService APRÈS confirmation de la possession auprès de Roblox).
function SeasonService.setPremium(player: Player): boolean
	local data = DataService.get(player)
	if data == nil or data.season.premium then
		return false
	end
	data.season.premium = true
	publish(player, data)
	return true
end

-- Verse une récompense. Rend true si elle a été versée en entier.
local function giveReward(player: Player, data: DataService.PlayerData, reward: Season.Reward): boolean
	if reward.kind == "coins" then
		return EconomyService.add(player, SeasonRules.coinsFor(reward, EconomyService.getEffectiveIncome(player)))
	elseif reward.kind == "tickets" then
		local count = reward.count or 0
		if count < 1 or data.digs.tickets + count > MAX_TICKETS then
			return false
		end
		data.digs.tickets += count
		player:SetAttribute("ExpeditionTickets", data.digs.tickets)
		return true
	elseif reward.kind == "crate" then
		return CrateService.addCrates(player, "basic", reward.count or 1)
	elseif reward.kind == "cosmetic" then
		if reward.id == nil then
			return false
		end
		data.cosmetics[reward.id] = true
		return true
	end
	return false
end

local function handleClaim(player: Player, track: any, tier: any)
	local clock = os.clock()
	if clock - (lastClaim[player] or -math.huge) < CLAIM_COOLDOWN then
		return
	end
	lastClaim[player] = clock
	local data = DataService.get(player)
	if data == nil or type(track) ~= "string" or type(tier) ~= "number" or tier ~= tier then
		return
	end
	local ok, refusal = SeasonRules.canClaim(data.season, track, tier, os.time())
	if not ok then
		notify(player, refusal or "err.tryAgain")
		return
	end
	local reward = SeasonRules.rewardAt(track, tier)
	if reward == nil then
		return
	end
	-- Versement puis note « réclamé » dans la même section, sans yield.
	if not giveReward(player, data, reward) then
		notify(player, "err.season.full")
		return
	end
	local claimed = if track == "premium" then data.season.claimedPremium else data.season.claimedFree
	claimed[tier] = true
	publish(player, data)
	notify(player, "ok.season.claimed")
end

-- À appeler après Remotes.create() et CrateService.init(), avant DataService.start().
function SeasonService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.SeasonClaim).OnServerEvent:Connect(handleClaim)
	DataService.onLoaded(function(player, data)
		publish(player, data)
		player:SetAttribute("SeasonEndsAt", SeasonRules.endsAt())
		player:SetAttribute("SeasonGraceEndsAt", SeasonRules.graceEndsAt())
		addXp(player, "login", nil)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

return SeasonService
