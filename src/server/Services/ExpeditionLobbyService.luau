--!strict

-- Salle d'attente des Fouilles : le joueur entre par la porte du Tombeau (ou, si Settings.Features.riftEntry, demande à partir SEUL ou via la FILE
-- ANONYME de la Faille : gratuite du jour ou délai écoulé) ; le serveur constitue les groupes (ExpeditionRules.pickGroups) et prévient le service
-- d'expédition (onGroupReady). Rien n'est compté au départ : l'expédition « réserve » seulement (data.digs.reserved), le délai ne repart qu'à la fin
-- VALIDÉE (finish(groupId, true)). Les tickets sont supprimés depuis le 2026-12-21 : ceux d'une ancienne sauvegarde deviennent des Fragments au chargement.
-- Une expédition annulée (serveur arrêté, tous partis) ne coûte rien et ne déclenche pas de délai. Le client n'envoie que deux intentions
-- (ExpeditionJoin avec un mode, ExpeditionLeave) ; tout le reste est décidé ici.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local Digs = require(ReplicatedStorage.Shared.Config.Digs)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)
local FragmentService = require(script.Parent.FragmentService)
local FunnelService = require(script.Parent.FunnelService)
local MuseumService = require(script.Parent.MuseumService)
local LabyrinthService = require(script.Parent.LabyrinthService)
local PitService = require(script.Parent.PitService)
local StealService = require(script.Parent.StealService)
local TutorialService = require(script.Parent.TutorialService)

type Entry = { id: number, player: Player, joinedAt: number, solo: boolean, tutorial: boolean, digId: string }
type Active = {
	digId: string, -- la Fouille de ce groupe (tous les membres la jouent)
	players: { Player },
	kinds: { [Player]: string },
	startedAt: number,
	startedClock: number,
	runId: string,
}
type FinishedListener = (
	runId: string,
	players: { Player },
	outcome: string,
	bonusFragments: number,
	paintingDigId: string?,
	gangues: { [Player]: boolean } -- qui vient de recevoir la Gangue du Tombeau (affichage de l'écran de fin)
) -> ()
type ReleasedListener = (runId: string, player: Player) -> ()
type ReadyListener = (groupId: string, players: { Player }) -> ()

local JOIN_THROTTLE = 1 -- secondes entre deux demandes d'un même joueur
local MATCH_INTERVAL = 1

local ExpeditionLobbyService = {}

local waiting: { [Player]: Entry } = {}
local active: { [string]: Active } = {}
local playerGroup: { [Player]: string } = {}
local ending: { [Player]: boolean } = {} -- Fouille finie, mais le joueur y est encore : il retourne ses cartes (ExpeditionService le ramène ensuite)
local lastJoin: { [Player]: number } = {}
local readyListeners: { ReadyListener } = {}
local finishedListeners: { FinishedListener } = {}
local releasedListeners: { ReleasedListener } = {}
local nextEntryId = 1
local nextGroupId = 1
local started = false
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string, ...: any)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key, ...)
	end
end

-- Nombre de joueurs en file d'équipe, publié à ceux qui attendent (affichage des cases d'équipe ; le serveur ne le relit jamais).
local function publishQueueCount()
	local count = 0
	for _, entry in waiting do
		if not entry.solo then
			count += 1
		end
	end
	for queued in waiting do
		queued:SetAttribute("ExpeditionQueueCount", count)
	end
end

-- Recopie l'état des expéditions en attributs du joueur (affichage seulement : le serveur ne les relit jamais).
local function publish(player: Player)
	local data = DataService.get(player)
	if data ~= nil then
		player:SetAttribute("ExpeditionFreeDay", data.digs.freeDay)
		player:SetAttribute("ExpeditionCooldownUntil", data.digs.cooldownUntil)
	end
	local state: string? = nil
	if playerGroup[player] ~= nil or ending[player] then
		state = "inExpedition"
	elseif waiting[player] ~= nil then
		state = "queued"
	end
	player:SetAttribute("ExpeditionEnding", if ending[player] then true else nil)
	player:SetAttribute("ExpeditionState", state)
	player:SetAttribute("ExpeditionQueuedAt", if waiting[player] ~= nil then workspace:GetServerTimeNow() else nil)
	if waiting[player] == nil then
		player:SetAttribute("ExpeditionQueueCount", nil)
	end
	publishQueueCount()
end

-- Groupes en cours dans les arènes de CETTE Fouille (chaque Fouille a son propre pool d'arènes).
local function countActive(digId: string): number
	local count = 0
	for _, group in active do
		if group.digId == digId then
			count += 1
		end
	end
	return count
end

-- Fouille de la Faille d'entraînement : décidée par le serveur (la première Fouille activée qui sert au tutoriel), jamais par le client.
local function tutorialDigId(): string?
	for _, dig in Digs.List do
		if dig.enabled and dig.tutorial then
			return dig.id
		end
	end
	return nil
end

-- Le joueur peut-il partir maintenant ? Rend (ok, kind, clé de refus).
-- `tutorial` : départ de la Faille d'ENTRAÎNEMENT (étape du tutoriel) : ni gratuite du jour, ni délai (kind "tutorial").
local function eligibility(player: Player, tutorial: boolean?, digId: string?): (boolean, string?, string?)
	if not Settings.Features.expeditions then
		return false, nil, "err.expedition.disabled"
	end
	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		return false, nil, "err.tryAgain"
	end
	if ExpeditionLobbyService.isInExpedition(player) or waiting[player] ~= nil then
		return false, nil, "err.expedition.already"
	end
	-- Un voleur qui porte une relique ne s'échappe pas en expédition.
	if StealService.isBusy(player) then
		return false, nil, "err.expedition.busy"
	end
	if tutorial == true then
		-- Seulement tant que l'étape « finis la Faille » du tutoriel est la courante : décidé ici, jamais par le client.
		if TutorialService.currentStep(player) ~= "riftRun" then
			return false, nil, "err.tryAgain"
		end
		return true, "tutorial", nil
	end
	-- Sans entrée par la Faille, le Tombeau du serveur est ouvert à TOUS ceux qui sont là (son Aile n'a pas à être débloquée : chacun gagne
	-- les reliques de sa propre Aile). Le Tombeau refermé pendant l'attente de l'équipe : départ refusé, sans rien consommer.
	if not Settings.Features.riftEntry then
		if PitService.canEnterTomb(player) then
			return true, "tomb", nil
		end
		return false, nil, "err.expedition.tombOnly"
	end
	-- La Fouille doit exister, être activée et son Aile débloquée par le niveau de Rebirth DU SERVEUR (revérifié aussi au lancement du groupe).
	if not DigRules.isUnlocked(digId, data.rebirths) then
		return false, nil, "err.expedition.locked"
	end
	-- Refonte (Tombeau) : tant que le fond du Gouffre est ouvert, on part sans rien consommer (ni gratuite du jour, ni délai).
	-- Un seul Tombeau par joueur et par ouverture : après, c'est une Fouille ordinaire (gratuite du jour ou délai).
	if PitService.canEnterTomb(player) then
		return true, "tomb", nil
	end
	local check = ExpeditionRules.check(data.digs, os.time())
	if not check.ok then
		return false, nil, "err.expedition.cooldown"
	end
	return true, check.kind, nil
end

-- Lance un groupe : revérifie chaque membre, réserve (sans rien consommer), prévient les écouteurs. Aucun yield avant la réservation.
local function startGroup(candidates: { Player }, digId: string)
	local members: { Player } = {}
	local kinds: { [Player]: string } = {}
	for _, player in candidates do
		local entry = waiting[player]
		waiting[player] = nil
		local ok, kind, refusal = eligibility(player, entry ~= nil and entry.tutorial, digId)
		if ok and kind ~= nil and player.Parent == Players then
			table.insert(members, player)
			kinds[player] = kind
		else
			publish(player)
			notify(player, refusal or "err.tryAgain")
		end
	end
	if #members == 0 then
		return
	end
	local groupId = "exp" .. nextGroupId
	nextGroupId += 1
	active[groupId] = {
		digId = digId,
		players = members,
		kinds = kinds,
		startedAt = os.time(),
		startedClock = os.clock(),
		runId = HttpService:GenerateGUID(false), -- identifiant UNIQUE de l'expédition : sert à ne jamais payer deux fois
	}
	for _, player in members do
		local data = DataService.get(player)
		if data ~= nil then
			data.digs.reserved = true
		end
		playerGroup[player] = groupId
		if kinds[player] == "tomb" then
			PitService.markTombEntry(player)
			FunnelService.tomb(player, 3)
		end
		publish(player)
	end
	for _, listener in readyListeners do
		-- Un écouteur qui plante ne doit jamais laisser une arène occupée pour toujours : l'expédition est annulée sans coût.
		task.spawn(function()
			local ok, err = pcall(listener, groupId, table.clone(members))
			if not ok then
				warn(`[ExpeditionLobbyService] écouteur d'expédition échoué : {err}`)
				ExpeditionLobbyService.finish(groupId, false)
			end
		end)
	end
end

-- Mode « solo » (départ immédiat si une arène est libre), « queue » (file anonyme) ou « tutorial » (Faille d'entraînement, étape du tutoriel).
local function handleJoin(player: Player, mode: any, requestedDig: any)
	local now = os.clock()
	if now - (lastJoin[player] or -math.huge) < JOIN_THROTTLE then
		return
	end
	lastJoin[player] = now
	if mode ~= "solo" and mode ~= "queue" and mode ~= "tutorial" then
		return
	end
	-- Entrée par la Faille coupée : seule la porte du Tombeau (enterTomb) fait partir. Un vieux client qui l'envoie quand même est prévenu.
	if not Settings.Features.riftEntry then
		notify(player, "err.expedition.tombOnly")
		return
	end
	-- Le tutoriel impose sa Fouille ; sinon l'identifiant du client doit être un texte connu (le reste est refusé par eligibility).
	local digId: string? = if mode == "tutorial"
		then tutorialDigId()
		else (if type(requestedDig) == "string" then requestedDig else nil)
	if digId == nil then
		notify(player, "err.expedition.locked")
		return
	end
	local ok, _, refusal = eligibility(player, mode == "tutorial", digId)
	if not ok then
		notify(player, refusal or "err.tryAgain")
		return
	end
	waiting[player] = {
		id = nextEntryId,
		player = player,
		joinedAt = now,
		solo = mode ~= "queue", -- la Faille d'entraînement part seul, comme « solo »
		tutorial = mode == "tutorial",
		digId = digId,
	}
	nextEntryId += 1
	publish(player)
	notify(player, "ok.expedition.queued")
end

-- Fouille du Tombeau ouvert : celle de l'Aile du Site du Gouffre (moyenne des Ailes du serveur). Repli : la Fouille du tutoriel (Classique).
local function tombDigId(): string?
	local dig = DigRules.tombDigFor(PitService.tombWing())
	return if dig ~= nil then dig.id else nil
end

-- La porte du Tombeau a été activée : le joueur rejoint l'équipe qui se forme (file anonyme de cette Fouille, départ plein ou après
-- queueWaitSeconds). Le Tombeau ne demande pas l'Aile débloquée : c'est celui du serveur ; chacun gagne les reliques de SA propre Aile.
local function enterTomb(player: Player)
	local now = os.clock()
	if now - (lastJoin[player] or -math.huge) < JOIN_THROTTLE then
		return
	end
	lastJoin[player] = now
	local digId = tombDigId()
	if digId == nil then
		notify(player, "err.expedition.locked")
		return
	end
	if not Settings.Features.expeditions or not PitService.canEnterTomb(player) then
		notify(player, "err.expedition.already")
		return
	end
	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) or StealService.isBusy(player) then
		notify(player, if data == nil then "err.tryAgain" else "err.expedition.busy")
		return
	end
	if ExpeditionLobbyService.isInExpedition(player) or waiting[player] ~= nil then
		return
	end
	waiting[player] = {
		id = nextEntryId,
		player = player,
		joinedAt = now,
		solo = false,
		tutorial = false,
		digId = digId,
	}
	nextEntryId += 1
	FunnelService.tomb(player, 2)
	publish(player)
end

local function removeFromQueue(player: Player)
	if waiting[player] ~= nil then
		waiting[player] = nil
		publish(player)
	end
end

local lastLeave: { [Player]: number } = {}
local function handleLeave(player: Player)
	local now = os.clock()
	if now - (lastLeave[player] or -math.huge) < 0.5 then
		return
	end
	lastLeave[player] = now
	removeFromQueue(player) -- on ne quitte pas une expédition en cours par ce message
end

-- À appeler quand l'expédition est TERMINÉE (completed = true : victoire, défaite ou temps écoulé) ou ANNULÉE (false : aucun coût, aucun délai).
-- paintingComplete : l'équipe a trouvé TOUS les morceaux du tableau (les écouteurs reçoivent alors l'identifiant de la Fouille pour verser sa relique).
function ExpeditionLobbyService.finish(
	groupId: string,
	completed: boolean,
	outcome: string?,
	bonusFragments: number?,
	paintingComplete: boolean?
)
	local group = active[groupId]
	if group == nil then
		return
	end
	active[groupId] = nil
	local now = os.time()
	for _, player in group.players do
		playerGroup[player] = nil
		local data = DataService.get(player)
		if data ~= nil and player.Parent == Players then
			if completed then
				-- La Faille d'entraînement et le Tombeau ne consomment rien (ni gratuite du jour, ni délai).
				if group.kinds[player] ~= "tutorial" and group.kinds[player] ~= "tomb" then
					data.digs =
						ExpeditionRules.afterCompletion(data.digs, now, group.kinds[player] or "free", group.startedAt)
				else
					data.digs.reserved = false
				end
				if not ending[player] then
					notify(player, "ok.expedition.done") -- sinon l'écran des cartes le dit déjà
				end
			else
				data.digs.reserved = false
				if group.kinds[player] == "tomb" then
					PitService.unmarkTombEntry(player) -- annulée : ce n'était pas un vrai essai
				end
			end
			publish(player)
		end
	end
	-- Récompenses : UNIQUEMENT à la fin validée, pour les joueurs encore dans le groupe (les éliminés ont déjà été payés à leur sortie).
	if completed then
		local paid: { Player } = {}
		for _, player in group.players do
			if player.Parent == Players then
				table.insert(paid, player)
			end
		end
		-- Faille d'entraînement : la victoire valide l'étape du tutoriel (jugée ICI, par le serveur) ; une défaite ne rapporte rien (on peut la refaire).
		local tutorialRun = false
		for _, player in paid do
			if group.kinds[player] == "tutorial" then
				tutorialRun = true
				if outcome == "victory" then
					TutorialService.complete(player, "rift_done")
				end
			end
		end
		-- Tombeau gagné : la Gangue Légendaire ou mieux, en plus des récompenses habituelles.
		local gangues: { [Player]: boolean } = {}
		if outcome == "victory" then
			for _, player in paid do
				if group.kinds[player] == "tomb" then
					gangues[player] = PitService.grantTombGangue(player)
					FunnelService.tomb(player, 5)
				end
			end
		end
		if not (tutorialRun and outcome ~= "victory") then
			for _, listener in finishedListeners do
				task.spawn(
					listener,
					group.runId,
					table.clone(paid),
					outcome or "defeat",
					bonusFragments or 0,
					if paintingComplete == true then group.digId else nil,
					gangues
				)
			end
		end
	end
end

-- Un joueur sort du groupe AVANT la fin (éliminé) : l'expédition est comptée comme terminée POUR LUI (il a joué), puis il peut de nouveau naviguer. Les
-- autres membres continuent ; finish ne le comptera pas une seconde fois.
-- `abandoned` = abandon volontaire : le coût (gratuite du jour, délai) s'applique mais RIEN n'est versé (ni Fragments, ni progression de quêtes ou de saison).
function ExpeditionLobbyService.releasePlayer(groupId: string, player: Player, abandoned: boolean?)
	local group = active[groupId]
	if group == nil then
		return
	end
	local index = table.find(group.players, player)
	if index == nil then
		return
	end
	table.remove(group.players, index)
	playerGroup[player] = nil
	local data = DataService.get(player)
	if data ~= nil and player.Parent == Players then
		if group.kinds[player] ~= "tutorial" and group.kinds[player] ~= "tomb" then
			data.digs =
				ExpeditionRules.afterCompletion(data.digs, os.time(), group.kinds[player] or "free", group.startedAt)
		else
			data.digs.reserved = false
		end
		publish(player)
	end
	if abandoned == true then
		return
	end
	for _, listener in releasedListeners do
		task.spawn(listener, group.runId, player)
	end
end

-- Signaux de paiement : l'expédition vient d'être TERMINÉE (joueurs encore présents, issue "victory" ou "defeat") / un joueur est sorti du groupe avant la fin.
function ExpeditionLobbyService.onFinished(listener: FinishedListener)
	table.insert(finishedListeners, listener)
end

function ExpeditionLobbyService.onReleased(listener: ReleasedListener)
	table.insert(releasedListeners, listener)
end

function ExpeditionLobbyService.onGroupReady(listener: ReadyListener)
	table.insert(readyListeners, listener)
end

-- Branche la règle « en expédition » sur le vol : un joueur parti ne vole pas et n'est pas volé.
function ExpeditionLobbyService.registerStealRule()
	StealService.setAwayCheck(function(player)
		return ExpeditionLobbyService.isInExpedition(player)
	end)
end

function ExpeditionLobbyService.isInExpedition(player: Player): boolean
	return playerGroup[player] ~= nil or ending[player] == true
end

-- Le joueur reste dans la Fouille finie pour retourner ses cartes (true), ou il vient d'en sortir (false). Appelé par ExpeditionService seulement.
function ExpeditionLobbyService.setEnding(player: Player, value: boolean)
	ending[player] = if value then true else nil
	if player.Parent == Players then
		publish(player)
	end
end

-- La Faille d'entraînement du tutoriel ? (labyrinthe simplifié, ennemis affaiblis ; décidé ici par le serveur)
function ExpeditionLobbyService.isTutorial(groupId: string): boolean
	local group = active[groupId]
	if group == nil then
		return false
	end
	for _, player in group.players do
		if group.kinds[player] == "tutorial" then
			return true
		end
	end
	return false
end

-- La salle du boss vient de s'ouvrir : étape de l'entonnoir du Tombeau pour les membres entrés par sa porte.
function ExpeditionLobbyService.bossReached(groupId: string)
	local group = active[groupId]
	if group == nil then
		return
	end
	for _, player in group.players do
		if group.kinds[player] == "tomb" then
			FunnelService.tomb(player, 4)
		end
	end
end

function ExpeditionLobbyService.getGroupId(player: Player): string?
	return playerGroup[player]
end

-- Fouille jouée par ce groupe (décidée à la création du groupe par le serveur).
function ExpeditionLobbyService.getDigId(groupId: string): string?
	local group = active[groupId]
	return if group ~= nil then group.digId else nil
end

-- Libère les groupes fantômes : plus aucun joueur présent, ou plus vieux que la durée d'une expédition plus une marge (annulation sans coût).
local function sweepGroups()
	local now = os.clock()
	for groupId, group in active do
		local present = false
		for _, player in group.players do
			if player.Parent == Players then
				present = true
				break
			end
		end
		if
			not present
			or now - group.startedClock > Combat.Expedition.durationSeconds + Combat.Expedition.groupTimeoutMargin
		then
			ExpeditionLobbyService.finish(groupId, false)
		end
	end
end

-- Un tour de mise en relation pour UNE Fouille : ses départs en solo d'abord (une arène chacun), puis sa file anonyme. Les files des Fouilles ne se mélangent jamais.
local function matchDig(dig: Digs.Dig, solos: { Entry }, queue: { Entry })
	-- Une arène reste prise après la fin tant qu'un joueur y retourne ses cartes.
	local freeArenas = dig.arenas - math.max(countActive(dig.id), LabyrinthService.countUsed(dig))
	table.sort(solos, function(a, b)
		return a.joinedAt < b.joinedAt
	end)
	table.sort(queue, function(a, b)
		return a.joinedAt < b.joinedAt
	end)
	for _, entry in solos do
		if freeArenas <= 0 then
			return
		end
		freeArenas -= 1
		startGroup({ entry.player }, dig.id)
	end
	if freeArenas <= 0 then
		return
	end
	local byId: { [number]: Player } = {}
	local list: { ExpeditionRules.Waiting } = {}
	for _, entry in queue do
		byId[entry.id] = entry.player
		table.insert(list, { id = entry.id, joinedAt = entry.joinedAt })
	end
	for _, ids in ExpeditionRules.pickGroups(list, os.clock(), freeArenas) do
		local candidates: { Player } = {}
		for _, id in ids do
			table.insert(candidates, byId[id])
		end
		startGroup(candidates, dig.id)
	end
end

local function matchStep()
	sweepGroups()
	local solos: { [string]: { Entry } } = {}
	local queues: { [string]: { Entry } } = {}
	for player, entry in waiting do
		if player.Parent ~= Players then
			waiting[player] = nil
		elseif not DigRules.isUnlocked(entry.digId, 99) and not entry.tutorial then
			-- Fouille devenue inconnue ou désactivée pendant l'attente : l'entrée est retirée (jamais bloquée en file).
			waiting[player] = nil
			publish(player)
			notify(player, "err.expedition.locked")
		else
			local target = if entry.solo then solos else queues
			local list = target[entry.digId]
			if list == nil then
				list = {}
				target[entry.digId] = list
			end
			table.insert(list, entry)
		end
	end
	for _, dig in Digs.List do
		if dig.enabled and (solos[dig.id] ~= nil or queues[dig.id] ~= nil) then
			matchDig(dig, solos[dig.id] or {}, queues[dig.id] or {})
		end
	end
end

-- À appeler après Remotes.create(), MuseumService.init() et StealService.init().
function ExpeditionLobbyService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	ExpeditionLobbyService.registerStealRule()
	Remotes.get(Remotes.Names.ExpeditionJoin).OnServerEvent:Connect(handleJoin)
	Remotes.get(Remotes.Names.ExpeditionLeave).OnServerEvent:Connect(handleLeave)
	PitService.onTombDoor(enterTomb)
	DataService.onLoaded(function(player)
		-- Ménage du 2026-12-21 : les tickets d'une ancienne sauvegarde deviennent des Fragments (seul FragmentService les écrit). Si l'ajout
		-- échoue (plafond), les tickets restent et la conversion sera retentée à la prochaine connexion : rien n'est perdu.
		local saved = DataService.get(player)
		if saved ~= nil and saved.digs.tickets > 0 then
			local tickets = saved.digs.tickets
			if FragmentService.add(player, tickets * Combat.Expedition.legacyTicketFragments) then
				saved.digs.tickets = 0
				notify(player, "ok.tickets.converted", tickets, tickets * Combat.Expedition.legacyTicketFragments)
			end
		end
		-- Outils de test, JAMAIS en production : dans Studio seulement (profil "_Studio", séparé du vrai).
		if RunService:IsStudio() then
			local data = DataService.get(player)
			if data ~= nil and data.rebirths < Settings.Dev.studioRebirths then
				data.rebirths = Settings.Dev.studioRebirths -- Studio seulement : débloque les Ailes pour les voir
				player:SetAttribute("Rebirths", data.rebirths) -- l'interface lit cet attribut (RebirthService l'a déjà posé à l'ancienne valeur)
				-- Les vitrines du Rebirth viennent de data.slots (écrit seulement par un vrai Rebirth) : on les donne aussi, puis on construit les socles et les étages.
				data.slots = math.max(data.slots, RebirthRules.slotsFor(data.rebirths))
				task.defer(function()
					MuseumService.ensurePedestals(player)
					MuseumService.refreshDisplay(player)
				end)
			end
			-- Temps de jeu déjà écoulé (Échange, Marché : 30 min minimum), pour les tester sans attendre.
			if data ~= nil and data.playTime < Settings.Dev.studioPlayTime then
				data.playTime = Settings.Dev.studioPlayTime
			end
			if data ~= nil and data.loot.fragments < Settings.Dev.studioFragments then
				FragmentService.add(player, Settings.Dev.studioFragments - data.loot.fragments) -- seul FragmentService écrit les Fragments
			end
		end
		publish(player)
	end)
	-- Au départ du joueur : retiré de la file ; une expédition en cours est annulée pour lui (aucun coût).
	DataService.onRemoving(function(player, data)
		waiting[player] = nil
		publishQueueCount()
		-- Quitter en cours de route APRÈS un moment compte comme une expédition terminée pour celui qui part : sinon on enchaînerait les expéditions
		-- sans délai en se déconnectant juste avant la fin. Avant ce moment (plantage au chargement, erreur) : aucun coût.
		local groupId = playerGroup[player]
		local group = if groupId ~= nil then active[groupId] else nil
		if
			group ~= nil
			and group.kinds[player] ~= "tutorial"
			and os.clock() - group.startedClock >= Combat.Expedition.leaveCountsAfterSeconds
		then
			data.digs =
				ExpeditionRules.afterCompletion(data.digs, os.time(), group.kinds[player] or "free", group.startedAt)
		end
		data.digs.reserved = false
		playerGroup[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastJoin[player] = nil
		lastLeave[player] = nil
		ending[player] = nil
	end)
end

function ExpeditionLobbyService.start()
	if started then
		return
	end
	started = true
	-- Décision du 2026-12-20 (docs/PLAN_TOMBEAUX.md) : sans entrée par la Faille, le portail de la plaza est retiré au lancement du serveur.
	-- Il reste dans la place Studio : remettre riftEntry à true le fait revenir, sans rien reconstruire.
	if not Settings.Features.riftEntry then
		local portal = workspace:FindFirstChild("Portal")
		if portal ~= nil then
			portal:Destroy()
		end
	end
	task.spawn(function()
		while true do
			task.wait(MATCH_INTERVAL)
			local ok, err = pcall(matchStep)
			if not ok then
				warn(`[ExpeditionLobbyService] file d'attente : {err}`)
			end
		end
	end)
end

return ExpeditionLobbyService
