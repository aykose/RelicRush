--!strict

-- Vol de reliques (option A de docs/DECISIONS.md). La relique RESTE dans la sauvegarde de la victime pendant tout le vol ;
-- un verrou en mémoire (MuseumService.lockRelic) la protège. Le transfert victime vers voleur se fait en une seule
-- section sans yield, uniquement à la livraison dans le musée du voleur. Tout échec (relâché, 90 s, mort, départ, plantage)
-- ne fait que lever le verrou. Le client n'envoie que des intentions ; ici le serveur mesure lui-même la durée du maintien,
-- la distance et toutes les protections, et revalide tout au moment de valider.
--
-- Tables par joueur nettoyées au départ du joueur. Les quotas et protections sont indexés par UserId : revenir sur le
-- serveur ne les remet pas à zéro tant que le serveur vit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local HeistRules = require(ReplicatedStorage.Shared.HeistRules)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local AlarmService = require(script.Parent.AlarmService)
local MovementGuard = require(script.Parent.MovementGuard)
local MovementService = require(script.Parent.MovementService)
local MuseumService = require(script.Parent.MuseumService)
local StealRules = require(script.Parent.StealRules)

type Target = {
	victim: Player,
	relicId: string,
	slot: number,
	itemId: string,
	mutationId: string?,
}

type Attempt = {
	victim: Player,
	victimUserId: number,
	slot: number,
	relicId: string,
	startedAt: number,
	character: Model?, -- le personnage du voleur au début : s'il change (mort, reset), le maintien est annulé
}

type Carry = {
	character: Model?, -- idem pour le port : un nouveau personnage ne livre jamais, quel que soit le délai de réapparition
	thief: Player,
	victim: Player,
	relicId: string,
	slot: number,
	startedAt: number, -- os.clock()
	expiresAt: number, -- os.clock()
	lastFullNotice: number,
}

local MAX_SLOT = 1000
local MAX_USER_ID = 2 ^ 53
local FULL_NOTICE_INTERVAL = 5 -- secondes entre deux rappels « ton musée est plein » pendant le port
local BEGIN_WINDOW = 60 -- fenêtre (s) de la limite de maintiens commencés

local StealService = {}

local attempts: { [Player]: Attempt } = {}
local carries: { [Player]: Carry } = {}
local stealTimes: { [number]: { number } } = {} -- par UserId du voleur : os.time() des vols réussis
local beginTimes: { [number]: { number } } = {} -- par UserId du voleur : os.clock() des maintiens commencés
local protectedUntil: { [number]: number } = {} -- par UserId de la victime : os.time()
local firstArrival: { [number]: number } = {} -- par UserId : os.clock() de la PREMIÈRE arrivée sur ce serveur
local lastBegin: { [Player]: number } = {}
local lastNet: { [Player]: number } = {}
local guardRefundAt: { [number]: number } = {} -- par UserId : dernier vol rendu après un dépassement de mouvement (os.time)
local started = false

-- Règle « joueur absent » (en expédition) : branchée par ExpeditionLobbyService. Un joueur absent ne vole pas et n'est pas volé.
local isAway: (Player) -> boolean = function(_player: Player)
	return false
end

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

-- Un port est déjà en cours contre cette victime. Un seul vol à la fois par victime : plusieurs voleurs ne peuvent pas la vider
-- en parallèle. La protection de 3 min, elle, n'est accordée qu'à une LIVRAISON : si le filet rend la relique, la victime n'a
-- rien perdu, donc aucune protection (sinon deux complices se rendraient quasi inviolables sans jamais rien perdre).
local function isBeingRobbed(victim: Player): boolean
	for _, carry in carries do
		if carry.victim == victim then
			return true
		end
	end
	return false
end

-- Évalue un vol avec les données du SERVEUR. Rend la cible, ou nil et la clé de refus (nil, nil si l'argument est mal formé :
-- on ignore sans répondre). ignoredLock : la relique que ce voleur a lui-même verrouillée pendant son maintien.
local function evaluate(thief: Player, victimUserId: any, slot: any, ignoredLock: string?): (Target?, string?)
	if type(victimUserId) ~= "number" or victimUserId ~= math.floor(victimUserId) then
		return nil, nil
	end
	-- Les clients de test de Studio ont des identifiants négatifs : seul le seuil haut est un garde-fou, GetPlayerByUserId tranche.
	if victimUserId == 0 or math.abs(victimUserId) > MAX_USER_ID then
		return nil, nil
	end
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > MAX_SLOT then
		return nil, nil
	end

	if VaultRules.isVaultSlot(slot) then
		return nil, "err.steal.vault" -- un coffre n'est jamais volable, quoi que dise le client
	end

	-- Refonte 2026-12-19 (section 7) : le vol n'est permis que pendant la Nuit des Voleurs (horaire UTC commun à tous les serveurs).
	if Settings.Features.heistNight and not HeistRules.isActive(os.time()) then
		return nil, "err.steal.notNight"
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

	if RelicInfo.isUnique(record.item) then
		return nil, "err.steal.unique" -- Aile Secrète : une relique unique ne se regagne pas
	end
	if isAway(thief) then
		return nil, "err.steal.busy"
	end
	if isAway(victim) then
		return nil, "err.steal.protected" -- la victime est en expédition : elle ne peut pas se défendre
	end

	local pedestalPosition = MuseumService.getPedestalPosition(victim, slot)
	local root = getRoot(thief)
	local distance = if pedestalPosition ~= nil
			and root ~= nil
			and isAlive(thief)
		then (root.Position - pedestalPosition).Magnitude
		else 0 / 0

	local sessionAge = os.clock() - (firstArrival[victim.UserId] or os.clock())
	local refusal = StealRules.check({
		now = os.time(),
		thiefStealTimes = stealTimes[thief.UserId] or {},
		thiefIsVictim = thief == victim,
		thiefIsCarrying = carries[thief] ~= nil,
		thiefStunned = MovementService.isStunned(thief),
		thiefShielded = AlarmService.isShielded(thief.UserId),
		-- checkNow échantillonne la position tout de suite : jamais jugée sur une position non validée.
		thiefSuspicious = not MovementGuard.checkNow(thief),
		victimBeingRobbed = isBeingRobbed(victim),
		relicLocked = MuseumService.isLocked(relicId) and relicId ~= ignoredLock,
		slotOpen = true, -- les coffres sont refusés plus haut ; ici seules les vitrines ouvertes arrivent
		distance = distance,
		victimSessionAge = sessionAge,
		victimPlayTime = DataService.getPlayTime(victim) or 0,
		victimProtectedUntil = protectedUntil[victim.UserId] or 0,
		victimShielded = AlarmService.isShielded(victim.UserId),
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

-- Rend au voleur le vol qui vient d'être compté (le propriétaire est parti : ce n'est pas la faute du voleur).
local function refundQuota(thief: Player)
	local log = stealTimes[thief.UserId]
	if log ~= nil and #log > 0 then
		table.remove(log)
		local profile = DataService.get(thief)
		if profile ~= nil then
			profile.antiGrief.stealTimes = table.clone(log)
		end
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
	MovementService.clearMultiplier(thief, "carry")
	thief:SetAttribute("CarriedItemId", nil)
	thief:SetAttribute("CarriedMutationId", nil)
	thief:SetAttribute("CarryUntil", nil)
	-- Fin de l'alerte côté victime (un seul port actif par victime : voir isBeingRobbed).
	carry.victim:SetAttribute("StealerUserId", nil)
	carry.victim:SetAttribute("StealerName", nil)
	carry.victim:SetAttribute("StealUntil", nil)
	if key ~= nil then
		notify(thief, key)
	end
end

-- Livraison dans le musée du voleur : transfert atomique (une section sans yield), puis sauvegarde forcée des deux
-- profils dans cet ordre : voleur d'abord. Un plantage entre les deux écritures donne au pire un doublon rare, jamais
-- une relique perdue.
local function deliver(carry: Carry)
	local ok, errorKey = MuseumService.transferRelic(carry.victim, carry.thief, carry.relicId)
	if not ok then
		if errorKey == "err.museumFull" then
			if os.clock() - carry.lastFullNotice >= FULL_NOTICE_INTERVAL then
				carry.lastFullNotice = os.clock()
				notify(carry.thief, "err.museumFull") -- le port continue jusqu'à l'échéance
			end
		else
			endCarry(carry, "err.steal.lost")
		end
		return
	end
	local thief, victim = carry.thief, carry.victim
	protectedUntil[victim.UserId] = os.time() + Settings.Steal.protectionAfterTheft
	local victimProfile = DataService.get(victim)
	if victimProfile ~= nil then
		victimProfile.antiGrief.protectedUntil = protectedUntil[victim.UserId] -- survit à un changement de serveur
	end
	EconomyService.refreshIncome(victim)
	EconomyService.refreshIncome(thief)
	endCarry(carry, "ok.delivered")
	notify(victim, "err.relicStolen")
	task.spawn(function()
		DataService.saveNow(thief)
		DataService.saveNow(victim)
	end)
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

	-- Limite des maintiens commencés : un verrou maintenu sans jamais aboutir bloquerait la vente de la victime.
	local log = beginTimes[thief.UserId]
	if log == nil then
		log = {}
		beginTimes[thief.UserId] = log
	end
	for index = #log, 1, -1 do
		if clock - log[index] >= BEGIN_WINDOW then
			table.remove(log, index)
		end
	end
	if #log >= Settings.Steal.maxBeginsPerMinute then
		notify(thief, "err.steal.limit")
		return
	end
	table.insert(log, clock)

	-- La relique est verrouillée dès le début du maintien : la victime ne peut ni la vendre ni la retirer pendant les 3 s.
	MuseumService.lockRelic(target.relicId)
	attempts[thief] = {
		victim = target.victim,
		victimUserId = target.victim.UserId,
		slot = target.slot,
		relicId = target.relicId,
		startedAt = clock,
		character = thief.Character,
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

	local log = stealTimes[thief.UserId]
	if log == nil then
		log = {}
		stealTimes[thief.UserId] = log
	end
	StealRules.prune(log, os.time())
	table.insert(log, os.time())
	local thiefProfile = DataService.get(thief)
	if thiefProfile ~= nil then
		thiefProfile.antiGrief.stealTimes = table.clone(log) -- le quota survit à un changement de serveur
	end

	local now = os.clock()
	carries[thief] = {
		character = thief.Character,
		thief = thief,
		victim = target.victim,
		relicId = target.relicId,
		slot = target.slot,
		startedAt = now,
		expiresAt = now + Settings.Steal.carrySeconds,
		lastFullNotice = -math.huge,
	}
	MovementService.setMultiplier(thief, "carry", Settings.Steal.carrySpeedFactor)
	MuseumService.setStolenMark(target.victim, target.slot, true)
	thief:SetAttribute("CarriedItemId", target.itemId)
	thief:SetAttribute("CarriedMutationId", target.mutationId)
	thief:SetAttribute("CarryUntil", workspace:GetServerTimeNow() + Settings.Steal.carrySeconds)
	-- Alerte continue de la victime pendant tout le port : qui la vole, et jusqu'à quand (heure serveur). Affichage seul.
	target.victim:SetAttribute("StealerUserId", thief.UserId)
	target.victim:SetAttribute("StealerName", thief.DisplayName)
	target.victim:SetAttribute("StealUntil", workspace:GetServerTimeNow() + Settings.Steal.carrySeconds)
	notify(thief, "ok.stealGrabbed")
	notify(target.victim, "warn.stealStarted")
end

-- Contrôle d'un maintien en cours : annulé s'il est trop vieux, si le voleur s'éloigne ou meurt, ou si la victime part.
local function sweepAttempt(thief: Player, attempt: Attempt, clock: number)
	local root = getRoot(thief)
	local pedestal = MuseumService.getPedestalPosition(attempt.victim, attempt.slot)
	local tooOld = clock - attempt.startedAt > Settings.Steal.attemptMaxAge
	local away = pedestal == nil
		or root == nil
		or not isAlive(thief)
		or not ((root.Position - pedestal).Magnitude <= Settings.Steal.range + 2)
	if tooOld or away or attempt.victim.Parent ~= Players or thief.Character ~= attempt.character then
		cancelAttempt(thief)
	end
end

-- Le voleur peut livrer : sa position annoncée est plausible, ET la dernière position VALIDÉE par le garde de mouvement est
-- elle aussi dans son musée. Sans cette seconde condition, un téléport juste avant la livraison passerait.
local function canDeliver(thief: Player): boolean
	if not MovementGuard.checkNow(thief) then
		return false
	end
	local verified = MovementGuard.getVerifiedPosition(thief)
	return verified ~= nil
		and MuseumService.isPointInsideOwnMuseum(thief, verified)
		and MuseumService.isInsideOwnMuseum(thief)
end

-- Contrôle d'un port en cours : échec, expiration, ou livraison dans le musée du voleur.
local function sweepCarry(thief: Player, carry: Carry, clock: number)
	local victimData = if carry.victim.Parent == Players then DataService.get(carry.victim) else nil
	if thief.Parent ~= Players or DataService.get(thief) == nil then
		endCarry(carry, nil)
	elseif victimData == nil then
		refundQuota(thief)
		endCarry(carry, "err.steal.victimLeft")
	elseif victimData.relics[carry.relicId] == nil or not isAlive(thief) or thief.Character ~= carry.character then
		endCarry(carry, "err.steal.lost") -- relique disparue, voleur mort, ou nouveau personnage
	elseif clock >= carry.expiresAt then
		endCarry(carry, "err.steal.expired")
	elseif clock - carry.startedAt >= Settings.Steal.minCarrySeconds and canDeliver(thief) then
		deliver(carry)
	end
end

-- Contrôle périodique de tous les maintiens et ports. Chaque entrée est isolée : une erreur sur l'une ne bloque pas les
-- autres, et un port en erreur est terminé (le verrou saute) plutôt que laissé verrouillé.
local function sweep()
	local clock = os.clock()
	for thief, attempt in attempts do
		local ok, err = pcall(sweepAttempt, thief, attempt, clock)
		if not ok then
			warn(`[StealService] contrôle d'un maintien échoué : {err}`)
			cancelAttempt(thief)
		end
	end
	for thief, carry in carries do
		local ok, err = pcall(sweepCarry, thief, carry, clock)
		if not ok then
			warn(`[StealService] contrôle d'un port échoué : {err}`)
			endCarry(carry, nil)
		end
	end
end

-- Au départ d'un joueur : on garde seulement ce qui doit survivre (quota et protection encore actifs).
local function purge(userId: number)
	local now = os.time()
	local log = stealTimes[userId]
	if log ~= nil then
		StealRules.prune(log, now)
		if #log == 0 then
			stealTimes[userId] = nil
		end
	end
	beginTimes[userId] = nil
	if guardRefundAt[userId] ~= nil and now - guardRefundAt[userId] >= Settings.Steal.windowSeconds then
		guardRefundAt[userId] = nil
	end
	-- Protections expirées de tout le monde (les tables ne grossissent pas avec les joueurs de passage). firstArrival reste :
	-- la protection d'arrivée n'est accordée qu'une fois par joueur et par serveur.
	for id, untilTime in protectedUntil do
		if untilTime <= now then
			protectedUntil[id] = nil
		end
	end
end

-- Filet : la victime touche le voleur qui porte SA relique. Le serveur contrôle tout : un port actif contre cette victime,
-- les deux personnages vivants, la distance réelle entre eux et la cadence. Succès : la relique est rendue (le verrou saute),
-- le voleur est étourdi. Un client ne peut ni choisir sa cible ni forcer un succès.
local function handleNet(victim: Player)
	local clock = os.clock()
	if clock - (lastNet[victim] or -math.huge) < Settings.Net.cooldown then
		return
	end
	lastNet[victim] = clock

	local carry: Carry? = nil
	for _, candidate in carries do
		if candidate.victim == victim then
			carry = candidate
			break
		end
	end
	if carry == nil then
		return -- pas de vol en cours contre ce joueur : rien à faire, pas de réponse
	end
	-- Un joueur qui vient d'être ramené par le garde de mouvement (téléport, vitesse) ne peut pas utiliser le filet : sa
	-- position n'est pas fiable. Un voleur fautif a déjà vu son port annulé.
	if not MovementGuard.checkNow(victim) or not MovementGuard.checkNow(carry.thief) then
		notify(victim, "err.steal.suspicious")
		return
	end

	local thiefRoot, victimRoot = getRoot(carry.thief), getRoot(victim)
	if thiefRoot == nil or victimRoot == nil or not isAlive(victim) then
		return
	end
	-- Écrit en positif : une distance NaN fait échouer la comparaison, donc le refus est le comportement par défaut.
	local victimData = DataService.get(victim)
	local netLevel = if victimData ~= nil then victimData.defense.net else 0
	if not ((thiefRoot.Position - victimRoot.Position).Magnitude <= DefenseRules.netRange(netLevel)) then
		notify(victim, "err.net.tooFar")
		return
	end

	local thief = carry.thief
	endCarry(carry, "err.steal.netted")
	MovementService.stun(thief, DefenseRules.netStun(netLevel))
	notify(victim, "ok.netted")
	-- Prime de la Nuit des Voleurs : défendre rapporte (30 s du revenu du défenseur). Seul EconomyService écrit les pièces.
	if Settings.Features.heistNight and HeistRules.isActive(os.time()) then
		EconomyService.add(victim, HeistRules.bounty(EconomyService.getEffectiveIncome(victim)))
		notify(victim, "ok.heistBounty")
	end
end

function StealService.setAwayCheck(check: (Player) -> boolean)
	isAway = check
end

-- Le joueur est impliqué dans un vol (maintien ou port en cours, ou victime d'un port) : consulté par le Rebirth.
function StealService.isBusy(player: Player): boolean
	return attempts[player] ~= nil or carries[player] ~= nil or isBeingRobbed(player)
end

-- Un port est en cours contre ce joueur (consulté par la salle de coffres : pas de déplacement pendant un vol).
function StealService.isBeingRobbed(victim: Player): boolean
	return isBeingRobbed(victim)
end

-- À appeler après Remotes.create().
function StealService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.StealBegin).OnServerEvent:Connect(handleBegin)
	Remotes.get(Remotes.Names.StealCommit).OnServerEvent:Connect(handleCommit)
	Remotes.get(Remotes.Names.StealCancel).OnServerEvent:Connect(cancelAttempt)
	Remotes.get(Remotes.Names.UseNet).OnServerEvent:Connect(handleNet)

	-- Garde de mouvement : on lui indique qui surveiller, et on annule le vol de quiconque est pris en faute.
	MovementGuard.setProvider(function()
		local watched: { Player } = {}
		for thief in attempts do
			table.insert(watched, thief)
		end
		for thief, carry in carries do
			table.insert(watched, thief)
			table.insert(watched, carry.victim)
		end
		return watched
	end)
	MovementGuard.onViolation(function(player, severe)
		local carry = carries[player]
		if carry ~= nil then
			-- Un simple dépassement modéré peut être un retard réseau honnête : le vol compté est rendu. Un saut net (téléport)
			-- ne rend rien. Dans les deux cas la relique n'avait jamais quitté la victime : elle reste chez elle.
			-- Un seul remboursement par fenêtre de quota et par joueur : sinon un voleur provoquerait volontairement un
			-- dépassement modéré pour contourner la limite de 3 vols par 10 minutes.
			local lastRefund = guardRefundAt[player.UserId]
			if not severe and (lastRefund == nil or os.time() - lastRefund >= Settings.Steal.windowSeconds) then
				guardRefundAt[player.UserId] = os.time()
				refundQuota(player)
			end
			endCarry(carry, "err.steal.suspicious")
		end
		if attempts[player] ~= nil then
			cancelAttempt(player)
			notify(player, "err.steal.suspicious")
		end
	end)
	-- Un voleur ne peut pas se téléporter dans son musée avec « Maison » pour livrer instantanément.
	-- Même chose pour un voleur étourdi par un filet : « Maison » ne doit pas être une échappatoire.
	MuseumService.addHomeBlocker(function(player)
		return attempts[player] ~= nil or carries[player] ~= nil or MovementService.isStunned(player)
	end)

	-- Quand une alarme s'active, les maintiens en cours contre ce joueur sont annulés. Un port déjà commencé continue :
	-- l'alarme ne doit pas devenir un moyen de reprendre la relique (c'est le rôle du filet).
	AlarmService.onActivated(function(victim)
		for thief, attempt in attempts do
			if attempt.victim == victim then
				cancelAttempt(thief)
				notify(thief, "err.steal.alarm")
			end
		end
	end)

	DataService.onLoaded(function(player, data)
		-- Quota de vols et protection restaurés depuis la sauvegarde (on garde le plus contraignant des deux : mémoire du serveur ou profil).
		local saved = data.antiGrief
		if #saved.stealTimes > #(stealTimes[player.UserId] or {}) then
			stealTimes[player.UserId] = table.clone(saved.stealTimes)
		end
		if saved.protectedUntil > (protectedUntil[player.UserId] or 0) then
			protectedUntil[player.UserId] = saved.protectedUntil
		end
		-- Protection d'arrivée : accordée une seule fois par serveur et par joueur (quitter et revenir ne la renouvelle pas).
		if firstArrival[player.UserId] == nil then
			firstArrival[player.UserId] = os.clock()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		cancelAttempt(player)
		local carry = carries[player]
		if carry ~= nil then
			endCarry(carry, nil)
		end
		lastBegin[player] = nil
		lastNet[player] = nil
		purge(player.UserId)
	end)
end

function StealService.start()
	if started then
		return
	end
	started = true
	MovementGuard.start()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < Settings.Steal.sweepInterval then
			return
		end
		elapsed = 0
		sweep()
	end)
end

return StealService
