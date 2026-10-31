--!strict

-- Alarme : bouclier de 60 s pendant lequel le joueur ne peut pas être volé. Gratuite toutes les 20 minutes (le moment de la
-- prochaine activation gratuite est dans la sauvegarde : data.alarmFreeAt), sinon payée en pièces (AlarmRules.getPrice,
-- proportionnel au revenu). Le client n'envoie qu'une intention ; le serveur décide du prix et de la recharge.
-- Règle du brief : ne JAMAIS vendre d'immunité au vol. L'alarme payante s'achète en pièces de jeu ; un futur produit
-- « alarme instantanée » ne fera que remplacer l'attente de la recharge gratuite, il ne donnera aucune immunité permanente.
--
-- Le bouclier lui-même vit en mémoire (par UserId, os.time()) : un redémarrage de serveur le supprime, ce qui est sans risque.
-- Les attributs AlarmUntil / AlarmFreeAt (heure serveur) servent à l'affichage client uniquement et ne sont jamais relus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlarmRules = require(ReplicatedStorage.Shared.AlarmRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)

local AlarmService = {}

local activeUntil: { [number]: number } = {} -- par UserId : os.time()
local lastRequest: { [Player]: number } = {}
local listeners: { (Player) -> () } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

function AlarmService.isShielded(userId: number): boolean
	return os.time() < (activeUntil[userId] or 0)
end

-- Appelé quand une alarme s'active (StealService annule alors les maintiens visant ce joueur).
function AlarmService.onActivated(callback: (Player) -> ())
	table.insert(listeners, callback)
end

-- Écrit les attributs d'affichage (heure serveur, pour que le client compte à rebours sans décalage d'horloge).
local function publish(player: Player)
	local data = DataService.get(player)
	local now = os.time()
	local serverNow = workspace:GetServerTimeNow()
	local shieldedFor = (activeUntil[player.UserId] or 0) - now
	player:SetAttribute("AlarmUntil", if shieldedFor > 0 then serverNow + shieldedFor else nil)
	if data ~= nil then
		player:SetAttribute("AlarmFreeAt", serverNow + math.max(0, data.alarmFreeAt - now))
	end
end

local function handleActivate(player: Player)
	local clock = os.clock()
	if clock - (lastRequest[player] or -math.huge) < Settings.Alarm.cooldown then
		return
	end
	lastRequest[player] = clock

	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		notify(player, "err.tryAgain")
		return
	end
	if AlarmService.isShielded(player.UserId) then
		notify(player, "err.alarm.active")
		return
	end

	-- Gratuite si rechargée, sinon payée. Vérification et débit sans yield : pas de double dépense.
	local now = os.time()
	if AlarmRules.isFreeReady(data.alarmFreeAt, now) then
		data.alarmFreeAt = now + Settings.Alarm.freeRechargeSeconds
	else
		local price = AlarmRules.getPrice(MuseumService.getIncome(player))
		if not EconomyService.spend(player, price) then
			notify(player, "err.notEnoughCoins")
			return
		end
	end

	activeUntil[player.UserId] = now + Settings.Alarm.durationSeconds
	publish(player)
	for _, callback in listeners do
		local ok, err = pcall(callback, player)
		if not ok then
			warn(`[AlarmService] écouteur d'alarme échoué : {err}`)
		end
	end
	notify(player, "ok.alarmOn")
end

-- À appeler après Remotes.create().
function AlarmService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.ActivateAlarm).OnServerEvent:Connect(handleActivate)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		if (activeUntil[player.UserId] or 0) <= os.time() then
			activeUntil[player.UserId] = nil
		end
	end)
end

return AlarmService
