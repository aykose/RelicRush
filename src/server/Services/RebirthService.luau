--!strict

-- Rebirth : le client envoie seulement l'intention (RequestRebirth, sans argument). Le serveur vérifie le seuil de pièces avec
-- SES données, refuse tant que le joueur est impliqué dans un vol ou qu'une relique est verrouillée, sauvegarde, revérifie, puis
-- applique le reset en une seule section SANS yield (pièces, reliques perdues, niveau, vitrines, cosmétique) : un plantage ou un
-- double clic ne peut produire ni reset à moitié fait ni double Rebirth. Les reliques gardées (Légendaire et plus) ne sont jamais
-- touchées. Une seconde sauvegarde suit immédiatement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local StealService = require(script.Parent.StealService)

local RebirthService = {}

local lastRequest: { [Player]: number } = {}
local inProgress: { [Player]: boolean } = {} -- drapeau anti double Rebirth (posé pendant les sauvegardes)
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

-- Clé de refus, ou nil si le Rebirth est permis MAINTENANT. Aucune écriture.
local function refusal(player: Player): string?
	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		return "err.tryAgain"
	end
	if data.rebirths >= Settings.Rebirth.maxLevel then
		return "err.rebirth.max"
	end
	if not RebirthRules.canRebirth(data.coins, data.rebirths) then
		return "err.rebirth.notEnough"
	end
	if StealService.isBusy(player) then
		return "err.rebirth.busy"
	end
	for relicId in data.relics do
		if MuseumService.isLocked(relicId) then
			return "err.rebirth.busy" -- une relique est visée ou portée par un voleur
		end
	end
	return nil
end

local function handleRequest(player: Player)
	local clock = os.clock()
	if inProgress[player] or clock - (lastRequest[player] or -math.huge) < Settings.Rebirth.cooldown then
		return
	end
	lastRequest[player] = clock

	local key = refusal(player)
	if key ~= nil then
		notify(player, key)
		return
	end

	inProgress[player] = true
	-- Sauvegarde AVANT : l'état d'avant le reset est sur disque quoi qu'il arrive ensuite. Cette attente laisse le monde bouger,
	-- donc tout est revérifié juste après.
	DataService.saveNow(player)
	local ok, err = pcall(function()
		local recheck = refusal(player)
		if recheck ~= nil then
			notify(player, recheck)
			return
		end
		local data = DataService.get(player)
		if data == nil then
			return
		end

		-- Section atomique : aucun yield jusqu'à la fin du reset.
		local lost = RebirthRules.plan(data.relics)
		for _, relicId in lost do
			MuseumService.removeRelic(player, relicId)
		end
		EconomyService.resetCoins(player)
		data.rebirths += 1
		data.slots = math.max(data.slots, RebirthRules.slotsFor(data.rebirths))
		local reward = RebirthRules.rewardFor(data.rebirths)
		if reward ~= nil then
			data.cosmetics[reward.id] = true
		end
		player:SetAttribute("Rebirths", data.rebirths)
		MuseumService.ensurePedestals(player)
		MuseumService.refreshDisplay(player)
		EconomyService.refreshIncome(player)
		notify(player, "ok.rebirth")
	end)
	if not ok then
		warn(`[RebirthService] Rebirth échoué pour {player.Name} : {err}`)
		notify(player, "err.tryAgain")
	end
	DataService.saveNow(player) -- sauvegarde APRÈS, puis seulement on rouvre la porte
	inProgress[player] = nil
end

-- À appeler après Remotes.create().
function RebirthService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.RequestRebirth).OnServerEvent:Connect(handleRequest)
	DataService.onLoaded(function(player, data)
		player:SetAttribute("Rebirths", data.rebirths)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		inProgress[player] = nil
	end)
end

return RebirthService
