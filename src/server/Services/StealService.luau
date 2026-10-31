--!strict

-- Vol de reliques (option A de docs/DECISIONS.md). La relique RESTE dans la sauvegarde de la victime pendant tout le vol ;
-- un verrou en mémoire (MuseumService.lockRelic) la protège. Le transfert victime vers voleur se fait en une seule
-- section sans yield, uniquement à la livraison dans le musée du voleur. Tout échec (relâché, 90 s, mort, départ, plantage)
-- ne fait que lever le verrou. Le client n'envoie que des intentions ; ici le serveur mesure lui-même la durée du maintien,
-- la distance et toutes les protections, et revalide tout au moment de valider.
--
-- Tables par joueur nettoyées au départ du joueur. Les quotas sont indexés par UserId : revenir sur le serveur ne les remet
-- pas à zéro tant que le serveur vit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local StealRules = require(script.Parent.StealRules)

type Target = {
	victim: Player,
	relicId: string,
	slot: number,
	itemId: string,
	mutationId: string?,
}

type Attempt = { victim: Player, victimUserId: number, slot: number, relicId: string, startedAt: number }

type Carry = {
	thief: Player,
	victim: Player,
	relicId: string,
	slot: number,
	expiresAt: number, -- os.clock()
	baseSpeed: number,
	lastFullNotice: number,
}

local MAX_SLOT = 1000
local FULL_NOTICE_INTERVAL = 5 -- secondes entre deux rappels « ton musée est plein » pendant le port

local StealService = {}

local attempts: { [Player]: Attempt } = {}
local carries: { [Player]: Carry } = {}
local stealTimes: { [number]: { number } } = {} -- par UserId du voleur : os.time() des vols réussis
local protectedUntil: { [number]: number } = {} -- par UserId de la victime : os.time()
local arrival: { [Player]: number } = {} -- os.clock() à l'arrivée (profil chargé)
local lastBegin: { [Player]: number } = {}
local shieldedUntil: { [number]: number } = {} -- par UserId : os.time() jusqu'auquel l'alarme est active (tranche 2b)
local started = false

local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function getHumanoid(player: Player): Humanoid?
	return if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
end

local function isAlive(player: Player): boolean
	local humanoid = getHumanoid(player)
	return humanoid ~= nil and humanoid.Health > 0 and getRoot(player) ~= nil
end

-- Alarme (la tranche 2b la branchera) : la victime ne peut pas être volée tant qu'elle est active.
function StealService.isShielded(userId: number): boolean
	return os.time() < (shieldedUntil[userId] or 0)
end

-- Évalue un vol avec les données du SERVEUR. Rend la cible, ou nil et la clé de refus (nil, nil si l'argument est mal formé :
-- on ignore sans répondre). ignoredLock : la relique que ce voleur a lui-même verrouillée pendant son maintien.
local function evaluate(thief: Player, victimUserId: any, slot: any, ignoredLock: string?): (Target?, string?)
	if type(victimUserId) ~= "number" or victimUserId ~= math.floor(victimUserId) then
		return nil, nil
	end
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > MAX_SLOT then
		return nil, nil
	end

	local victim = Players:GetPlayerByUserId(victimUserId)
	local thiefData = DataService.get(thief)
	local victimData = if victim then DataService.get(victim) else nil
	if victim == nil or thiefData == nil or victimData == nil then
		return nil, "err.tryAgain"
	end
	if not MuseumService.hasMuseum(thief) or not MuseumService.hasMuseum(victim) then
		return nil, "err.noMuseum"
	end

	-- La relique est cherchée dans la SAUVEGARDE de la victime, jamais dans l'état d'un socle.
	local relicId: string? = nil
	local record: DataService.RelicRecord? = nil
	if MuseumService.canUseSlot(victimData, slot) then
		for id, candidate in victimData.relics do
			if candidate.slot == slot then
				relicId, record = id, candidate
				break
			end
		end
	end
	if relicId == nil or record == nil then
		return nil, "err.alreadyTaken"
	end

	local pedestalPosition = MuseumService.getPedestalPosition(victim, slot)
	local root = getRoot(thief)
	local distance = if pedestalPosition ~= nil
			and root ~= nil
			and isAlive(thief)
		then (root.Position - pedestalPosition).Magnitude
		else 0 / 0

	local now = os.time()
	local log = stealTimes[thief.UserId] or {}
	local arrivedAt = arrival[victim] or os.clock()
	local sessionAge = os.clock() - arrivedAt

	local refusal = StealRules.check({
		now = now,
		thiefStealTimes = log,
		thiefIsVictim = thief == victim,
		thiefIsCarrying = carries[thief] ~= nil,
		relicLocked = MuseumService.isLocked(relicId) and relicId ~= ignoredLock,
		slotOpen = true, -- les vitrines verrouillées (coffres) arrivent avec la tranche 2c
		distance = distance,
		victimSessionAge = sessionAge,
		victimPlayTime = victimData.playTime + sessionAge,
		victimProtectedUntil = protectedUntil[victim.UserId] or 0,
		victimShielded = StealService.isShielded(victim.UserId),
	})
	if refusal ~= nil then
		return nil, refusal
	end
	return { victim = victim, relicId = relicId, slot = slot, itemId = record.item, mutationId = record.mutation }, nil
end

local function cancelAttempt(thief: Player)
	local attempt = attempts[thief]
	if attempt ~= nil then
		attempts[thief] = nil
		MuseumService.unlockRelic(attempt.relicId)
	end
end

-- Fin d'un port : le verrou saute, la vitesse revient, le marquage « volée » disparaît. Aucune relique ne bouge ici.
local function endCarry(carry: Carry, key: string?)
	local thief = carry.thief
	if carries[thief] ~= carry then
		return
	end
	carries[thief] = nil
	MuseumService.unlockRelic(carry.relicId)
	MuseumService.setStolenMark(carry.victim, carry.slot, false)
	local humanoid = getHumanoid(thief)
	if humanoid ~= nil then
		humanoid.WalkSpeed = carry.baseSpeed
	end
	thief:SetAttribute("CarriedItemId", nil)
	thief:SetAttribute("CarriedMutationId", nil)
	thief:SetAttribute("CarryUntil", nil)
	if key ~= nil then
		notify(thief, key)
	end
end

-- Livraison dans le musée du voleur : transfert atomique (une section sans yield).
local function deliver(carry: Carry)
	local ok, errorKey = MuseumService.transferRelic(carry.victim, carry.thief, carry.relicId)
	if not ok then
		if errorKey == "err.museumFull" and os.clock() - carry.lastFullNotice >= FULL_NOTICE_INTERVAL then
			carry.lastFullNotice = os.clock()
			notify(carry.thief, "err.museumFull") -- le port continue jusqu'à l'échéance
		elseif errorKey ~= "err.museumFull" then
			endCarry(carry, "err.steal.lost")
		end
		return
	end
	protectedUntil[carry.victim.UserId] = os.time() + Settings.Steal.protectionAfterTheft
	EconomyService.refreshIncome(carry.victim)
	EconomyService.refreshIncome(carry.thief)
	local victim = carry.victim
	endCarry(carry, "ok.delivered")
	notify(victim, "err.relicStolen")
end

local function handleBegin(thief: Player, victimUserId: any, slot: any)
	local clock = os.clock()
	if clock - (lastBegin[thief] or -math.huge) < 0.5 then
		return
	end
	lastBegin[thief] = clock

	cancelAttempt(thief) -- un seul maintien à la fois par joueur
	local target, refusal = evaluate(thief, victimUserId, slot, nil)
	if target == nil then
		if refusal ~= nil then
			notify(thief, refusal)
		end
		return
	end
	-- La relique est verrouillée dès le début du maintien : la victime ne peut ni la vendre ni la retirer pendant les 3 s.
	MuseumService.lockRelic(target.relicId)
	attempts[thief] = {
		victim = target.victim,
		victimUserId = target.victim.UserId,
		slot = target.slot,
		relicId = target.relicId,
		startedAt = clock,
	}
end

local function handleCommit(thief: Player)
	local attempt = attempts[thief]
	if attempt == nil then
		return
	end
	local elapsed = os.clock() - attempt.startedAt
	if
		elapsed < Settings.Steal.holdSeconds - Settings.Steal.holdTolerance
		or elapsed > Settings.Steal.attemptMaxAge
	then
		cancelAttempt(thief)
		notify(thief, "err.steal.early")
		return
	end

	-- Revalidation complète avec les données d'AUJOURD'HUI : la relique doit être la même, au même endroit.
	local target, refusal = evaluate(thief, attempt.victimUserId, attempt.slot, attempt.relicId)
	if target == nil or target.relicId ~= attempt.relicId then
		cancelAttempt(thief)
		if refusal ~= nil then
			notify(thief, refusal)
		end
		return
	end
	attempts[thief] = nil -- le verrou reste posé : il devient celui du port

	local humanoid = getHumanoid(thief)
	if humanoid == nil then
		MuseumService.unlockRelic(target.relicId)
		return
	end
	local baseSpeed = humanoid.WalkSpeed
	humanoid.WalkSpeed = baseSpeed * Settings.Steal.carrySpeedFactor

	local log = stealTimes[thief.UserId]
	if log == nil then
		log = {}
		stealTimes[thief.UserId] = log
	end
	StealRules.prune(log, os.time())
	table.insert(log, os.time())

	carries[thief] = {
		thief = thief,
		victim = target.victim,
		relicId = target.relicId,
		slot = target.slot,
		expiresAt = os.clock() + Settings.Steal.carrySeconds,
		baseSpeed = baseSpeed,
		lastFullNotice = -math.huge,
	}
	MuseumService.setStolenMark(target.victim, target.slot, true)
	thief:SetAttribute("CarriedItemId", target.itemId)
	thief:SetAttribute("CarriedMutationId", target.mutationId)
	thief:SetAttribute("CarryUntil", workspace:GetServerTimeNow() + Settings.Steal.carrySeconds)
	notify(thief, "ok.stealGrabbed")
	notify(target.victim, "warn.stealStarted")
end

-- Contrôle périodique des maintiens et des ports en cours (un seul balayage pour tout le monde).
local function sweep()
	local clock = os.clock()

	for thief, attempt in attempts do
		local root = getRoot(thief)
		local pedestal = MuseumService.getPedestalPosition(attempt.victim, attempt.slot)
		local tooOld = clock - attempt.startedAt > Settings.Steal.attemptMaxAge
		-- Plus loin que la portée (+ marge) ou mort : le maintien est annulé, la relique est libérée.
		local away = pedestal == nil
			or root == nil
			or not isAlive(thief)
			or not ((root.Position - pedestal).Magnitude <= Settings.Steal.range + 2)
		if tooOld or away or attempt.victim.Parent ~= Players then
			cancelAttempt(thief)
		end
	end

	for thief, carry in carries do
		local victimData = if carry.victim.Parent == Players then DataService.get(carry.victim) else nil
		if thief.Parent ~= Players or DataService.get(thief) == nil then
			endCarry(carry, nil)
		elseif victimData == nil then
			endCarry(carry, "err.steal.victimLeft")
		elseif victimData.relics[carry.relicId] == nil or not isAlive(thief) then
			endCarry(carry, "err.steal.lost") -- relique disparue de la sauvegarde de la victime, ou voleur mort
		elseif clock >= carry.expiresAt then
			endCarry(carry, "err.steal.expired")
		elseif MuseumService.isInsideOwnMuseum(thief) then
			deliver(carry)
		end
	end
end

-- À appeler après Remotes.create().
function StealService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.StealBegin).OnServerEvent:Connect(handleBegin)
	Remotes.get(Remotes.Names.StealCommit).OnServerEvent:Connect(handleCommit)
	Remotes.get(Remotes.Names.StealCancel).OnServerEvent:Connect(cancelAttempt)

	DataService.onLoaded(function(player)
		arrival[player] = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(player)
		cancelAttempt(player)
		local carry = carries[player]
		if carry ~= nil then
			endCarry(carry, nil)
		end
		arrival[player] = nil
		lastBegin[player] = nil
	end)
end

function StealService.start()
	if started then
		return
	end
	started = true
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < Settings.Steal.sweepInterval then
			return
		end
		elapsed = 0
		local ok, err = pcall(sweep)
		if not ok then
			warn(`[StealService] contrôle des vols échoué : {err}`)
		end
	end)
end

return StealService
