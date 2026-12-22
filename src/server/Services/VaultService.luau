--!strict

-- Salle de coffres : déplacement d'une relique entre vitrine et coffre. Le client n'envoie que le socle de départ et l'item
-- qu'il croit y voir ; le serveur choisit la destination, mesure la distance et applique les refus de VaultRules (relique
-- visée ou portée, vol en cours contre le joueur, délai, place). Le déplacement est une seule écriture dans la sauvegarde :
-- une relique ne peut être ni perdue ni dupliquée. Un coffre n'est jamais volable (StealService), il rapporte une part du revenu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MovementGuard = require(script.Parent.MovementGuard)
local MuseumService = require(script.Parent.MuseumService)
local StealService = require(script.Parent.StealService)

local VaultService = {}

local ATTEMPT_INTERVAL = 0.25 -- cadence des demandes (réussies ou non) par joueur
local lastAttempt: { [Player]: number } = {}
-- Par UserId et conservé au départ du joueur : se reconnecter ne remet pas le délai à zéro (purgé une fois écoulé).
local lastMove: { [number]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

local function handleMove(player: Player, slot: any, itemId: any)
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 1000 then
		return
	end
	if type(itemId) ~= "string" or #itemId == 0 or #itemId > 64 then
		return
	end
	local clock = os.clock()
	if clock - (lastAttempt[player] or -math.huge) < ATTEMPT_INTERVAL then
		return
	end
	lastAttempt[player] = clock

	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		notify(player, "err.tryAgain")
		return
	end

	-- La relique est cherchée dans la SAUVEGARDE du joueur, jamais dans l'état d'un socle.
	local relicId: string? = nil
	local record: DataService.RelicRecord? = nil
	if MuseumService.slotInUse(data, slot) then
		for id, candidate in data.relics do
			if candidate.slot == slot then
				relicId, record = id, candidate
				break
			end
		end
	end
	if relicId == nil or record == nil or record.item ~= itemId then
		notify(player, "err.tryAgain")
		return
	end

	-- Destination choisie par le serveur : de la vitrine vers un coffre libre, du coffre vers une vitrine libre.
	local destination = if VaultRules.isVaultSlot(slot)
		then MuseumService.findFreeSlot(data)
		else MuseumService.findFreeVault(data)

	-- Position non fiable (téléportation récente) ou personnage mort : refus, comme pour le vol.
	if not MovementGuard.checkNow(player) then
		notify(player, "err.steal.suspicious")
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local pedestal = MuseumService.getPedestalPosition(player, slot)
	local distance = if root ~= nil
			and root:IsA("BasePart")
			and pedestal ~= nil
		then (root.Position - pedestal).Magnitude
		else 0 / 0

	local refusal = VaultRules.checkMove({
		now = clock,
		lastMoveAt = lastMove[player.UserId] or -math.huge,
		stealRisk = HeistRules.alarmUseful(Workspace:GetServerTimeNow(), Settings.Features.heistNight == true, false),
		relicLocked = MuseumService.isLocked(relicId),
		beingRobbed = StealService.isBeingRobbed(player),
		distance = distance,
		destinationFree = destination ~= nil,
		destinationUsable = destination ~= nil,
	})
	if refusal ~= nil or destination == nil then
		notify(player, refusal or "err.vault.full")
		return
	end

	if not MuseumService.moveRelic(player, relicId, destination) then
		notify(player, "err.tryAgain")
		return
	end
	lastMove[player.UserId] = clock
	EconomyService.refreshIncome(player)
	notify(player, "ok.vault.moved")
end

-- À appeler après Remotes.create().
function VaultService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.MoveRelic).OnServerEvent:Connect(handleMove)
	Players.PlayerRemoving:Connect(function(player)
		lastAttempt[player] = nil
		for userId, at in lastMove do
			if os.clock() - at >= Settings.Vault.moveCooldown then
				lastMove[userId] = nil
			end
		end
	end)
end

return VaultService
