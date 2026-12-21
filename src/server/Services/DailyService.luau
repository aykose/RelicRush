--!strict

-- Récompense de connexion côté SERVEUR. Le client n'envoie qu'une intention (DailyClaim, sans paramètre) ; le serveur calcule le jour UTC avec os.time(), vérifie qu'aucune réclamation
-- n'a eu lieu aujourd'hui, verse la récompense du jour du cycle puis la note comme réclamée dans la même section SANS yield (jamais l'une sans l'autre, jamais deux fois). Si la
-- récompense ne peut pas être versée (stock de caisses plein, plafond de pièces ou de Fragments), RIEN n'est noté : le joueur réessaiera. Un jour raté ne fait rien perdre (pause sans perte).
-- Les Fragments, pièces et caisses passent par leurs services propriétaires (FragmentService, EconomyService, CrateService) ; la potion de chance par BoostService. Un jour peut contenir
-- plusieurs éléments (jour 2 : caisse + Fragments ; jour 7 : caisse basique + caisse « Aile au choix ») : la réclamation reste tout ou rien (voir giveReward).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BoostService = require(script.Parent.BoostService)
local CrateService = require(script.Parent.CrateService)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)

local CLAIM_COOLDOWN = 0.5 -- secondes entre deux demandes d'un même joueur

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
	player:SetAttribute("DailyBoost", DailyRules.pendingBoost(data.daily, os.time())) -- récompenses « Bon retour » à venir (affichage seulement)
end

-- Verse une récompense (un ou plusieurs éléments) de façon ATOMIQUE : tout est vérifié AVANT de verser quoi que ce soit (caisses connues et place dans le stock, durée de la
-- potion) ; ensuite l'élément qui peut être refusé (pièces ou Fragments, au plus un par jour : Config/DailyReward) est versé EN PREMIER, puis le reste, qui ne peut plus échouer. Rend true si
-- tout a été versé ; sinon RIEN n'a changé. Aucun yield : l'appelant note « réclamé » dans la même section.
local function giveReward(player: Player, data: DataService.PlayerData, reward: DailyReward.Reward): boolean
	-- 1. Vérifications, sans rien écrire.
	local crates = 0
	for _, part in reward.parts do
		if part.kind == "crate" then
			if CrateRules.getCrate(part.crateId or "basic") == nil then
				return false -- caisse inconnue : refus plutôt que de verser à moitié
			end
			crates += part.count or 1
		elseif part.kind == "luck" then
			if (part.minutes or 0) <= 0 then
				return false
			end
		elseif part.kind ~= "coins" and part.kind ~= "fragments" then
			return false -- élément inconnu : refus plutôt que de verser à moitié
		end
	end
	if crates > 0 and not CrateService.canAddCrates(player, crates) then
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
			if not CrateService.addCrates(player, part.crateId or "basic", part.count or 1) then
				warn(`[DailyService] caisse refusée après vérification pour {player.Name}`) -- ne devrait pas arriver
			end
		elseif part.kind == "luck" then
			BoostService.activate(part.minutes or 0, part.multiplier or 1, DailyReward.maxLuckStackMinutes)
			for _, other in Players:GetPlayers() do
				notify(other, "ok.luckPotion") -- tout le serveur en profite : tout le serveur le sait
			end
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
	-- « Bon retour » : le multiplicateur est décidé ICI, par le serveur, d'après l'absence réelle (jour UTC de la dernière réclamation), jamais d'après le client.
	local multiplier = DailyRules.claimMultiplier(data.daily, now)
	local startsBoost = DailyRules.startsBoost(data.daily, now)
	local reward = DailyRules.rewardFor(data.daily.next, multiplier)
	if reward == nil then
		return
	end
	local claimedDay = data.daily.next
	-- Versement puis note « réclamé » dans la même section, sans yield.
	if not giveReward(player, data, reward) then
		notify(player, "err.daily.full") -- plafond atteint (caisses, pièces, Fragments) : le joueur réessaiera
		return
	end
	DailyRules.commitBoost(data.daily, now, startsBoost)
	DailyRules.markClaimed(data.daily, now)
	publish(player, data)
	notify(player, if multiplier > 1 then "ok.daily.claimedBoost" else "ok.daily.claimed")
	AnalyticsHub.event(player, "DailyClaimed", claimedDay)
end

-- Même versement atomique pour une autre source de récompense (cadeaux de jeu, PlayGiftService) : rend true si TOUT a été versé, sinon rien
-- n'a changé. Aucun yield : l'appelant note la réclamation dans la même section.
function DailyService.grantParts(player: Player, data: DataService.PlayerData, reward: DailyReward.Reward): boolean
	return giveReward(player, data, reward)
end

-- À appeler après Remotes.create() et CrateService.init(), avant DataService.start().
function DailyService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.DailyClaim).OnServerEvent:Connect(handleClaim)
	DataService.onLoaded(function(player, data)
		-- TEST (Studio seulement) : simule une absence pour voir le « Bon retour ».
		if RunService:IsStudio() and Settings.Dev.studioAbsentDays > 0 then
			data.daily.last = math.max(1, DailyRules.dayNumber(os.time()) - Settings.Dev.studioAbsentDays - 1)
		end
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

return DailyService
