--!strict

-- Cadeaux de jeu côté SERVEUR (décision du propriétaire, 2026-12-21 ; données : Config/PlayGifts ; règles pures : PlayGiftRules).
-- Le serveur compte le temps joué aujourd'hui (jour UTC) avec son horloge, toutes les TICK secondes, borné par passage. Le client n'envoie que
-- PlayGiftClaim (sans paramètre) : le serveur prend le cadeau suivant s'il est prêt, le verse avec le versement atomique de la récompense de
-- connexion (DailyService.grantParts), puis le note comme pris dans la même section, sans yield. Versement refusé (stock plein) : rien n'est noté.
-- Affichage : attributs du joueur (PlayGiftClaimed, PlayGiftReadyAt = heure SERVEUR partagée où le prochain cadeau sera prêt, -1 si tout est
-- pris aujourd'hui, PlayGiftSeconds = secondes jouées aujourd'hui). Le serveur ne les relit jamais.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayGiftRules = require(ReplicatedStorage.Shared.PlayGiftRules)
local PlayGifts = require(ReplicatedStorage.Shared.Config.PlayGifts)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local DailyService = require(script.Parent.DailyService)
local DataService = require(script.Parent.DataService)

local TICK = 5 -- secondes entre deux comptes du temps joué
local CLAIM_COOLDOWN = 0.5
local DRIFT = 3 -- secondes d'écart tolérées avant de republier l'heure du prochain cadeau

local PlayGiftService = {}

local lastTick: { [Player]: number } = {}
local lastClaim: { [Player]: number } = {}
local announced: { [Player]: number } = {} -- dernier cadeau annoncé « prêt » (un message par cadeau)
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function publish(player: Player, data: DataService.PlayerData)
	local state = data.playGifts
	player:SetAttribute("PlayGiftClaimed", state.claimed)
	player:SetAttribute("PlayGiftSeconds", math.floor(state.seconds))
	local left = PlayGiftRules.secondsToNext(state)
	local readyAt = if left == nil then -1 else Workspace:GetServerTimeNow() + left
	local current = player:GetAttribute("PlayGiftReadyAt")
	-- L'heure ne bouge que si le joueur a été absent (temps non compté) ou si le cadeau change : on évite de republier toutes les 5 s.
	-- Cadeau déjà prêt et heure déjà passée : on n'y touche plus (sinon « maintenant » bougerait toutes les 5 s et l'écran se redessinerait).
	local stillReady = left == 0
		and type(current) == "number"
		and current >= 0
		and current <= Workspace:GetServerTimeNow()
	if
		not stillReady
		and (type(current) ~= "number" or readyAt < 0 or current < 0 or math.abs(current - readyAt) > DRIFT)
	then
		player:SetAttribute("PlayGiftReadyAt", readyAt)
	end
	-- Un message quand un cadeau devient prêt (une seule fois par cadeau).
	local ready = PlayGiftRules.readyIndex(state)
	if ready ~= nil and announced[player] ~= ready then
		announced[player] = ready
		notify(player, "playgift.readyToast")
	end
end

local function tick()
	local now = os.time()
	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil then
			local previous = lastTick[player] or clock
			lastTick[player] = clock
			PlayGiftRules.addTime(data.playGifts, clock - previous, now)
			publish(player, data)
		end
	end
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
	local state = data.playGifts
	PlayGiftRules.refresh(state, os.time())
	local index = PlayGiftRules.readyIndex(state)
	if index == nil then
		notify(player, "err.playgift.notReady")
		return
	end
	local step = PlayGifts.Steps[index]
	-- Versement puis note « pris » dans la même section, sans yield (jamais l'un sans l'autre, jamais deux fois).
	if not DailyService.grantParts(player, data, { parts = step.parts }) then
		notify(player, "err.playgift.full")
		return
	end
	PlayGiftRules.markClaimed(state)
	publish(player, data)
	notify(player, "ok.playgift.claimed")
	AnalyticsHub.event(player, "PlayGiftClaimed", index)
end

-- À appeler après DailyService.init(), avant DataService.start().
function PlayGiftService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.PlayGiftClaim).OnServerEvent:Connect(handleClaim)
	DataService.onLoaded(function(player, data)
		PlayGiftRules.refresh(data.playGifts, os.time())
		lastTick[player] = os.clock()
		-- Un cadeau déjà prêt à l'arrivée n'est pas réannoncé : le bouton du HUD le montre.
		announced[player] = PlayGiftRules.readyIndex(data.playGifts)
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		-- Au plus TICK secondes de jeu ne sont pas comptées à la sortie : sans gravité.
		lastTick[player] = nil
		lastClaim[player] = nil
		announced[player] = nil
	end)
end

function PlayGiftService.start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			tick()
		end
	end)
end

return PlayGiftService
