--!strict

-- Améliorations de sécurité (Config/Defense) : le joueur paie en PIÈCES un niveau de plus pour son filet ou son alarme. Le client n'envoie qu'une intention (UpgradeDefense avec la piste) ;
-- le serveur décide de tout : piste valide, niveau actuel (dans la sauvegarde), prix (proportionnel au revenu RÉEL, DefenseRules.upgradeCost), cadence. Le contrôle du prix, le débit et la
-- montée de niveau se font dans la même section SANS yield : pas de double dépense, pas de niveau sans paiement. Rien ne se vend en Robux. Les niveaux survivent aux Rebirths.
-- Les attributs DefenseNet / DefenseAlarm servent à l'affichage client uniquement et ne sont jamais relus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local DefenseService = {}

local COOLDOWN = 0.6 -- secondes entre deux demandes d'un même joueur

local lastRequest: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

local function publish(player: Player)
	local data = DataService.get(player)
	if data ~= nil then
		player:SetAttribute("DefenseNet", data.defense.net)
		player:SetAttribute("DefenseAlarm", data.defense.alarm)
	end
end

local function handleUpgrade(player: Player, track: any)
	local clock = os.clock()
	if clock - (lastRequest[player] or -math.huge) < COOLDOWN then
		return
	end
	lastRequest[player] = clock
	if not DefenseRules.isTrack(track) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		notify(player, "err.tryAgain")
		return
	end
	local key = if track == "net" then "net" else "alarm"
	local level = DefenseRules.clampLevel(data.defense[key])
	local price = DefenseRules.upgradeCost(level, EconomyService.getEffectiveIncome(player))
	if price == nil then
		notify(player, "err.defense.max")
		return
	end
	if not EconomyService.spend(player, price) then
		notify(player, "err.notEnoughCoins")
		return
	end
	data.defense[key] = level + 1
	publish(player)
	notify(player, "ok.defense.upgraded")
end

-- À appeler après Remotes.create() et DataService.start().
function DefenseService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.UpgradeDefense).OnServerEvent:Connect(handleUpgrade)
	DataService.onLoaded(function(player)
		publish(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return DefenseService
