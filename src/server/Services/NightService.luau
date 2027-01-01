--!strict

-- Gangue de nuit, côté SERVEUR (Config/Night). Le client envoie une intention sans paramètre ; le serveur vérifie que le joueur est dans SON musée et,
-- avec son heure, décide : poser, ouvrir ou refuser. La relique est tirée puis donnée dans la même section sans yield (vitrine, sinon Réserve).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)
local NightRules = require(ReplicatedStorage.Shared.NightRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local NightNotifier = require(script.Parent.NightNotifier)
local PitService = require(script.Parent.PitService)
local TutorialService = require(script.Parent.TutorialService)

local COOLDOWN = 1 -- s entre deux demandes : un double appui n'ouvre pas puis ne repose pas

local NightService = {}

local rng = Random.new()
local lastAction: { [Player]: number } = {}

local function unlocked(data: DataService.PlayerData): boolean
	return Tutorial.Steps[data.tutorial.step] == nil
end

-- Affichage seulement. NightReadyAt : absent = pas encore débloqué (tutoriel), 0 = socle vide, sinon l'heure d'ouverture.
local function publish(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	player:SetAttribute("NightOpened", data.night.opened)
	player:SetAttribute("NightReadyAt", if unlocked(data) then NightRules.readyAt(data.night) else nil)
end

local function open(player: Player, data: DataService.PlayerData)
	local relic = PitService.rollRelic(player, NightRules.rarity(data.night, rng:NextNumber()))
	if relic == nil then
		return -- aucune relique possible : rien n'est consommé
	end
	local known = data.codex[relic.item] == true -- lu AVANT la pose, qui l'inscrit au Catalogue
	data.night.startedAt = 0
	data.night.opened += 1
	CrateService.grantRelic(player, data, relic.item, relic.mutation)
	EconomyService.refreshIncome(player)
	publish(player)
	Remotes.get(Remotes.Names.RestoreReveal):FireClient(player, {
		itemId = relic.item,
		mutationId = relic.mutation,
		rarityId = relic.rarity,
		known = known,
		titleKey = "night.reveal",
	})
	AnalyticsHub.event(player, "NightOpened", data.night.opened)
end

local function handleAction(player: Player, action: any)
	local clock = os.clock()
	if clock - (lastAction[player] or -math.huge) < COOLDOWN then
		return
	end
	lastAction[player] = clock
	local data = DataService.get(player)
	if data == nil or not unlocked(data) then
		return
	end
	if action == "notify" then
		NightNotifier.schedule(player, NightRules.readyAt(data.night))
		return
	end
	if not MuseumService.isInsideOwnMuseum(player) then
		return
	end
	local now = os.time()
	local phase = NightRules.phase(data.night, now)
	if phase == "empty" then
		data.night.startedAt = now
		publish(player)
		NightNotifier.schedule(player, NightRules.readyAt(data.night))
		Remotes.get(Remotes.Names.Notify)
			:FireClient(player, if data.night.opened == 0 then "night.placedFirst" else "night.empty", Night.hours)
		AnalyticsHub.event(player, "NightPlaced", data.night.opened + 1)
	elseif phase == "ready" then
		open(player, data)
	end
end

-- Test Studio (DevHooks) : la Gangue posée devient prête tout de suite.
function NightService.debugReady(player: Player): boolean
	local data = DataService.get(player)
	if data == nil or data.night.startedAt == 0 then
		return false
	end
	data.night.startedAt = 1
	publish(player)
	return true
end

function NightService.init()
	if not Settings.Features.pit then
		return
	end
	Remotes.get(Remotes.Names.NightAction).OnServerEvent:Connect(handleAction)
	DataService.onLoaded(publish)
	TutorialService.onFinished(publish) -- le socle se débloque à la fin du tutoriel
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
		NightNotifier.forget(player)
	end)
end

return NightService
