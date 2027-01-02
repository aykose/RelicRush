--!strict

-- Déroulé d'une expédition dans un LABYRINTHE (module 7c) : quand le salon forme un groupe, ce service l'emmène dans un labyrinthe du pool (décor
-- préconstruit, voir LabyrinthService), tire un plan avec une graine serveur (LabyrinthRules), enregistre ses joueurs dans HealthService et EnemyService,
-- puis suit la progression : les portes du plan sont fermées ; la première porte (départ) s'ouvre tout de suite ; quand un joueur entre dans une salle
-- de combat, la vague de cette salle apparaît (ennemis confinés à la salle) ; salle vaincue = portes voisines ouvertes ; entrer dans la salle du boss
-- fait apparaître Anubis. Fins possibles : Anubis tué (victoire), temps écoulé, ou plus aucun joueur debout (défaite). Dans tous les cas AUCUNE relique
-- n'est perdue. L'expédition est « terminée » (délai appliqué) via ExpeditionLobbyService.finish(groupId, true) ; si elle ne peut
-- pas démarrer, finish(groupId, false) l'annule sans coût. Les récompenses ne sont versées qu'à la fin validée. Tout est décidé ici, côté serveur :
-- le client ne choisit ni la salle active, ni les portes, ni la graine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local LabyrinthRules = require(ReplicatedStorage.Shared.LabyrinthRules)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)
local EnemyService = require(script.Parent.EnemyService)
local ExpeditionLobbyService = require(script.Parent.ExpeditionLobbyService)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local LabyrinthService = require(script.Parent.LabyrinthService)
local MovementGuard = require(script.Parent.MovementGuard)
local MuseumService = require(script.Parent.MuseumService)
local Temple = require(ReplicatedStorage.Shared.Config.Temple)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Run = {
	groupId: string,
	labyrinth: Model,
	labyrinthIndex: string, -- clé de l'arène réservée (nom du modèle)
	variant: Labyrinth.Variant, -- forme de cette expédition (nombre de colonnes et de rangées pour la carte)
	bossId: string, -- ennemi qui ferme CETTE Fouille (Digs.bossId)
	layout: LabyrinthRules.Layout, -- plan tiré par la graine
	origin: Vector3, -- centre de la salle de départ (dessus du sol)
	roomState: { [string]: string }, -- "idle" | "active" | "cleared" (salles de combat et du boss)
	activeRoom: string?, -- salle de combat en cours (une seule à la fois)
	combatTotal: number,
	players: { Player }, -- joueurs encore dans l'expédition (les éliminés en sortent)
	startedAt: number, -- os.clock()
	wave: number, -- rang de la salle de combat en cours ou dernière engagée (0 = pas commencée), affiché comme « vague »
	queue: { string }, -- ennemis de la salle encore à faire apparaître
	spawnAt: number, -- os.clock() avant lequel la salle engagée ne fait rien apparaître (temps de voir la salle)
	bossSpawned: boolean, -- Anubis est apparu (un joueur est entré dans sa salle)
	discovered: { [string]: boolean }, -- cellules visitées par au moins un joueur (la carte du groupe ne montre que celles-là)
	mapDirty: boolean, -- la carte a changé : à renvoyer au groupe
	bossRevealed: boolean, -- tous les combats sont vaincus : la carte montre le boss et la flèche guide vers lui
	bossDepths: { [string]: number }?, -- profondeurs depuis le boss (pour la flèche), calculées une fois
	lastCell: { [Player]: string }, -- dernière cellule connue de chaque joueur (dans un couloir, on garde la précédente)
	props: LabyrinthService.Props?, -- coffres et dalles de cette expédition
	bonus: number, -- Fragments de coffres trouvés, versés à la fin VALIDÉE avec les autres récompenses
	piecesFound: number, -- morceaux de la relique de la Fouille trouvés ; affichage seulement, le bonus est déjà dans `bonus`
	piecesTotal: number, -- morceaux cachés dans cette expédition (3 en Classique et en Égypte, 0 en entraînement)
	pieceKey: string, -- message d'un morceau trouvé, propre à la Fouille (Digs.reward.pieceKey)
	trap: { roomId: string, active: boolean, nextAt: number, hurt: { [Player]: boolean } }?, -- salle piégée (nil s'il n'y en a pas)
	taken: { [string]: boolean }, -- salles dont le morceau est pris (Temple du Serpent : il ouvre la suite)
	gauntlet: { at: number?, hurt: { [Player]: boolean }, shots: { { at: number, center: Vector3, who: { Player } } } }?, -- couloir piégé ; `at` : départ du rocher
	puzzle: { roomId: string, solved: boolean, announced: boolean }?, -- énigme d'équipe (mode B) : elle doit être résolue pour ouvrir le boss
	rng: Random, -- tirages du serveur (dalles)
	tutorial: boolean, -- Faille d'ENTRAÎNEMENT : labyrinthe simplifié, vagues et vie réduites, messages d'aide (attribut TutorialRiftHint)
	waves: { { { type: string, count: number } } }, -- vagues de CETTE expédition (Digs.waves, ou Digs.tutorialWaves)
	bossKilled: boolean, -- un coup du joueur a VRAIMENT tué Anubis (signal d'EnemyService) : seule condition de victoire
	characters: { [Player]: Model? }, -- personnage de chaque joueur à son entrée
	ended: boolean,
	released: boolean, -- labyrinthe rendu (après la sortie du dernier joueur)
}

local TICK = 0.5
local ROOM_GRACE = 1.5 -- secondes entre l'entrée dans une salle et l'apparition de ses ennemis
local ROOM_MARGIN = 3 -- les ennemis restent à cette distance des murs de leur salle
local DOOR_CLEARANCE = 6 -- distance sous laquelle une porte ne se referme pas (un joueur y est encore)
local ROOM_HEIGHT_TOLERANCE = 30 -- écart de hauteur maximal entre un joueur et le sol du labyrinthe pour compter comme « dans la salle »
local MIN_SPAWN_DISTANCE = 12 -- un ennemi n'apparaît pas sur un joueur
local ENTRY_SPACING = 4

local ExpeditionService = {}

local runs: { [string]: Run } = {}
local notifyRemote: RemoteEvent
local mapRemote: RemoteEvent
local started = false

local function notify(player: Player, key: string, ...: any)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key, ...)
	end
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function teleport(player: Player, destination: CFrame)
	local character = player.Character
	if character ~= nil then
		character:PivotTo(destination)
		MovementGuard.noteTeleport(player, destination) -- téléportation voulue par le serveur : référence = destination SERVEUR
	end
end

local function publishRun(run: Run)
	local endsAt = workspace:GetServerTimeNow()
		+ math.max(0, Combat.Expedition.durationSeconds - (os.clock() - run.startedAt))
	for _, player in run.players do
		player:SetAttribute("ExpeditionWave", run.wave)
		player:SetAttribute("ExpeditionWaves", run.combatTotal)
		player:SetAttribute("ExpeditionEndsAt", endsAt)
	end
end

local function clearRunAttributes(player: Player)
	for _, name in
		{
			"ExpeditionWave",
			"ExpeditionWaves",
			"ExpeditionEndsAt",
			"ExpeditionBossHealth",
			"ExpeditionBossPhase",
			"ExpeditionBossId",
			"ExpeditionPiecesFound",
			"ExpeditionPiecesTotal",
			"ExpeditionDig",
			"ExpeditionHint",
			"TutorialRiftHint",
		}
	do
		player:SetAttribute(name, nil)
	end
end

-- Point d'apparition d'un ennemi dans la salle engagée (moitié « fond », au nord), loin des joueurs.
local function spawnPoint(run: Run, roomId: string): Vector3
	local bounds = LabyrinthRules.roomBounds(run.layout, roomId, run.origin, ROOM_MARGIN)
	local fallback =
		Vector3.new((bounds.minX + bounds.maxX) / 2, bounds.floorY, bounds.minZ + (bounds.maxZ - bounds.minZ) * 0.2)
	for _ = 1, 8 do
		local world = Vector3.new(
			bounds.minX + math.random() * (bounds.maxX - bounds.minX),
			bounds.floorY,
			bounds.minZ + math.random() * (bounds.maxZ - bounds.minZ) * 0.7
		)
		local far = true
		for _, player in run.players do
			local root = getRoot(player)
			if
				root ~= nil
				and Vector3.new(root.Position.X - world.X, 0, root.Position.Z - world.Z).Magnitude
					< MIN_SPAWN_DISTANCE
			then
				far = false
				break
			end
		end
		if far then
			return world
		end
	end
	return fallback
end

local function buildWaveQueue(
	waves: { { { type: string, count: number } } },
	wave: number,
	playerCount: number
): { string }
	local queue: { string } = {}
	for _, entry in waves[wave] do
		for _ = 1, CombatRules.enemyCount(entry.count, playerCount) do
			table.insert(queue, entry.type)
		end
	end
	return queue
end

-- Joueurs restés dans leur Fouille FINIE pour retourner leurs cartes : ils rentrent quand leur écran le demande (ExpeditionExit), au plus tard à `deadline`.
local exits: { [Player]: { run: Run, deadline: number } } = {}

-- Libère le labyrinthe quand la Fouille est finie ET que plus personne n'y regarde ses cartes.
local function releaseArena(run: Run)
	if not run.ended or run.released then
		return
	end
	for _, exit in exits do
		if exit.run == run then
			return
		end
	end
	run.released = true
	local ok, err = pcall(LabyrinthService.release, run.labyrinth, run.labyrinthIndex)
	if not ok then
		warn(`[ExpeditionService] libération du labyrinthe : {err}`)
	end
end

-- Est-il encore debout ou KO DANS l'arène, avec le personnage de son entrée ? (après une réapparition, il est déjà dans son musée)
local function isStillInside(run: Run, player: Player): boolean
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	return player.Parent == Players and character == run.characters[player] and humanoid ~= nil and humanoid.Health > 0
end

-- À appeler AVANT de verser la récompense (elle ouvre l'écran des cartes) : le joueur reste où il est.
local function stayForCards(run: Run, player: Player)
	exits[player] = { run = run, deadline = os.clock() + Labyrinth.EndStaySeconds }
	ExpeditionLobbyService.setEnding(player, true)
end

local function sendHome(player: Player)
	local exit = exits[player]
	if exit == nil then
		return
	end
	exits[player] = nil
	pcall(MuseumService.teleportHome, player) -- d'abord le retour : l'écran noir du client se lève quand l'état change
	ExpeditionLobbyService.setEnding(player, false)
	releaseArena(exit.run)
end

-- Termine l'expédition sans aucune perte. Avec des cartes à retourner, chacun reste sur place (stayForCards) ; sinon (annulée, entraînement perdu) il rentre tout de suite.
local function endRun(run: Run, completed: boolean, messageKey: string?)
	if run.ended then
		return
	end
	run.ended = true
	runs[run.groupId] = nil
	local victory = messageKey == "ok.expedition.victory"
	local cards = completed and (victory or not run.tutorial)
	-- Chaque étape est protégée : une erreur sur un joueur ne doit JAMAIS empêcher de libérer l'arène ni de prévenir le salon.
	pcall(EnemyService.removeGroup, run.groupId)
	for _, player in run.players do
		local ok, err = pcall(function()
			HealthService.leave(player)
			clearRunAttributes(player)
			if cards and isStillInside(run, player) then
				stayForCards(run, player)
			elseif player.Parent == Players then
				-- Si le retour échoue (pas de personnage), le prochain respawn se fait de toute façon dans son musée.
				MuseumService.teleportHome(player)
				if messageKey ~= nil then
					notify(player, messageKey)
				end
			end
		end)
		if not ok then
			warn(`[ExpeditionService] fin d'expédition, joueur {player.Name} : {err}`)
		end
	end
	releaseArena(run)
	ExpeditionLobbyService.finish(
		run.groupId,
		completed,
		if victory then "victory" else "defeat",
		run.bonus,
		run.piecesTotal > 0 and run.piecesFound >= run.piecesTotal
	)
end

-- Toutes les salles de combat du plan sont-elles vaincues ?
local function allCombatCleared(run: Run): boolean
	-- Mode B : l'énigme d'équipe compte comme un « combat » à vaincre avant le boss.
	if run.puzzle ~= nil and not run.puzzle.solved then
		return false
	end
	for id, state in run.roomState do
		if run.layout.rooms[id].kind == "combat" and state ~= "cleared" then
			return false
		end
	end
	return true
end

-- Le boss est-il accessible ? Temple du Serpent : il faut aussi le morceau de chaque salle.
local function isBossReady(run: Run): boolean
	if not allCombatCleared(run) then
		return false
	end
	if run.layout.pieceGates then
		for id, room in run.layout.rooms do
			if room.pieceSpots ~= nil and not run.taken[id] then
				return false
			end
		end
	end
	return true
end

-- Une porte du plan est OUVERTE sauf : celles du boss tant que toutes les salles de combat ne sont pas vaincues (et pendant le combat contre lui), et celles de la
-- salle de combat en cours (on ne fuit pas un combat, et personne ne vient en aide de l'extérieur avant la fin).
local function shouldBeOpen(run: Run, idA: string, idB: string): boolean
	local bossId = run.layout.bossId
	-- Plan fixe (Classique) : le passage du boss est la paire désignée (le tableau) ; sinon toute porte voisine du boss.
	local bossDoor = run.layout.bossDoor
	local isBossDoor = if bossDoor ~= nil
		then ((idA == bossDoor[1] and idB == bossDoor[2]) or (idA == bossDoor[2] and idB == bossDoor[1]))
		else (idA == bossId or idB == bossId)
	if isBossDoor then
		if run.bossSpawned or not isBossReady(run) then
			return false
		end
	end
	if run.layout.pieceGates then
		local a, b = run.layout.rooms[idA], run.layout.rooms[idB]
		local first = if a.row < b.row then a else b
		if a.row ~= b.row and first.pieceSpots ~= nil and not run.taken[first.id] then
			return false
		end
	end
	-- Salles OUVERTES (Classique) : aucune salle ne se referme pendant un combat.
	local active = run.activeRoom
	if not run.layout.openRooms and active ~= nil and (idA == active or idB == active) then
		return false
	end
	return true
end

-- Applique l'état voulu à toutes les portes du plan. On ne REFERME jamais une porte sur un joueur (il reste dans l'embrasure) : la fermeture est reportée au tour suivant.
local function refreshDoors(run: Run)
	for _, door in run.layout.doors do
		if shouldBeOpen(run, door[1], door[2]) then
			LabyrinthService.setDoor(run.labyrinth, run.layout, door[1], door[2], true)
		else
			local center = LabyrinthRules.doorCenter(run.layout, door[1], door[2], run.origin)
			local own = Temple.Doors[LabyrinthRules.corridorName(run.layout, door[1], door[2])]
			if run.layout.pieceGates and own ~= nil then
				center = run.origin + own.p
			end
			local blocked = false
			for _, player in run.players do
				local root = getRoot(player)
				if
					root ~= nil
					and Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z).Magnitude
						< DOOR_CLEARANCE
				then
					blocked = true
					break
				end
			end
			if not blocked then
				LabyrinthService.setDoor(run.labyrinth, run.layout, door[1], door[2], false)
			end
		end
	end
end

-- Carte du groupe : seulement les cellules DÉCOUVERTES (avec leur type, si elles sont vaincues et leurs passages), jamais le plan entier. Le boss n'apparaît
-- qu'une fois tous les combats vaincus. Le client ne fait que dessiner ce qu'il reçoit.
local function sendMap(run: Run)
	local pitchX, pitchZ = LabyrinthRules.pitch(run.layout)
	local cells = {}
	for id in run.discovered do
		local room = run.layout.rooms[id]
		local passages = {}
		for _, other in LabyrinthRules.neighbours(run.layout, id) do
			local o = run.layout.rooms[other]
			table.insert(passages, { o.col, o.row, not shouldBeOpen(run, id, other) } :: { any }) -- 3e valeur : porte encore fermée (cadenas sur la carte)
		end
		table.insert(cells, {
			c = room.col,
			r = room.row,
			k = room.kind,
			cl = run.roomState[id] == "cleared"
				or (run.puzzle ~= nil and run.puzzle.solved and run.puzzle.roomId == id),
			ex = passages,
			-- Salle à étage : sa place exacte, pour poser le point du joueur
			at = if room.center ~= nil then run.origin + room.center else nil,
			size = room.size,
		})
	end
	local boss = run.layout.rooms[run.layout.bossId]
	local payload = {
		cols = run.variant.maze.cols,
		rows = run.variant.maze.rows,
		ox = run.origin.X,
		oz = run.origin.Z,
		pitchX = pitchX,
		pitchZ = pitchZ,
		cells = cells,
		boss = if run.bossRevealed then { boss.col, boss.row } else nil,
	}
	for _, player in run.players do
		if player.Parent == Players then
			mapRemote:FireClient(player, payload)
		end
	end
end

-- Défini plus bas (il a besoin de roomOf) : ouverture d'un coffre par un joueur.
local openChest: (Run, LabyrinthService.Chest, Player) -> ()

-- Message d'aide de la Faille d'entraînement (clé de Locale lue par TutorialUI). Sans effet dans une expédition normale. Affichage seulement.
local function setHint(run: Run, key: string?)
	if not run.tutorial then
		return
	end
	for _, player in run.players do
		player:SetAttribute("TutorialRiftHint", key)
	end
end

local function startRun(groupId: string, players: { Player })
	local tutorial = ExpeditionLobbyService.isTutorial(groupId)
	local dig = DigRules.get(ExpeditionLobbyService.getDigId(groupId))
	if dig == nil or not dig.enabled then
		ExpeditionLobbyService.finish(groupId, false) -- Fouille inconnue ou désactivée : annulée sans aucun coût
		return
	end
	local valid, invalidReason = DigRules.validate(dig)
	local variant = Labyrinth.Variants[if tutorial then dig.tutorialVariant else dig.variant]
	if not valid or variant == nil then
		warn(`[ExpeditionService] Fouille {dig.id} incomplète ({invalidReason}) : expédition annulée`)
		ExpeditionLobbyService.finish(groupId, false)
		return
	end
	local waves = if tutorial then dig.tutorialWaves else dig.waves
	local model, index = LabyrinthService.claim(dig)
	local origin = if model ~= nil then LabyrinthService.origin(model) else nil
	if model == nil or origin == nil then
		if model ~= nil then
			LabyrinthService.release(model, index)
		end
		ExpeditionLobbyService.finish(groupId, false) -- pas de labyrinthe libre : annulée sans aucun coût
		return
	end
	-- Plan tiré par une graine SERVEUR, puis vérifié (boss atteignable) et appliqué au décor ; tout écart annule sans coût.
	local layout = LabyrinthRules.generate(Random.new():NextInteger(1, 2147483646), variant)
	if not LabyrinthRules.validate(layout, variant) or not LabyrinthService.prepare(model, layout) then
		warn(`[ExpeditionService] plan de labyrinthe invalide ou décor incomplet (graine {layout.seed})`)
		LabyrinthService.release(model, index)
		ExpeditionLobbyService.finish(groupId, false)
		return
	end
	local present: { Player } = {}
	for _, player in players do
		if player.Parent == Players and getRoot(player) ~= nil then
			table.insert(present, player)
		end
	end
	if #present == 0 then
		LabyrinthService.release(model, index)
		ExpeditionLobbyService.finish(groupId, false)
		return
	end
	local combatTotal = 0
	local roomState: { [string]: string } = {}
	for id, room in layout.rooms do
		if room.kind == "combat" or room.kind == "boss" then
			roomState[id] = "idle"
		end
		if room.kind == "combat" then
			combatTotal += 1
		end
	end
	if #waves < combatTotal then
		warn(`[ExpeditionService] {combatTotal} salles de combat mais {#waves} vagues en config : expédition annulée`)
		LabyrinthService.release(model, index)
		ExpeditionLobbyService.finish(groupId, false)
		return
	end
	local run: Run = {
		groupId = groupId,
		labyrinth = model,
		labyrinthIndex = index,
		variant = variant,
		bossId = dig.bossId,
		layout = layout,
		origin = origin,
		roomState = roomState,
		activeRoom = nil,
		combatTotal = combatTotal,
		players = present,
		startedAt = os.clock(),
		wave = 0,
		queue = {},
		spawnAt = 0,
		bossSpawned = false,
		bossKilled = false,
		props = nil,
		bonus = 0,
		piecesFound = 0,
		piecesTotal = 0,
		pieceKey = if dig.reward ~= nil then dig.reward.pieceKey else "run.piece",
		trap = nil,
		taken = {},
		gauntlet = nil,
		rng = Random.new(),
		tutorial = tutorial,
		waves = waves,
		discovered = { [layout.startId] = true },
		mapDirty = true,
		bossRevealed = false,
		bossDepths = nil,
		lastCell = {},
		characters = {},
		ended = false,
		released = false,
	}
	-- La préparation est protégée : si elle plante, on défait tout (joueurs ramenés, labyrinthe libéré) et l'expédition est annulée sans coût.
	local ok, err = pcall(function()
		EnemyService.createGroup(groupId, present, origin.Y, if tutorial then Combat.TutorialHealthFactor else nil)
		local startCenter = LabyrinthRules.roomCenter(layout, layout.startId, origin)
		for position, player in present do
			EnemyService.resetContribution(player)
			HealthService.enter(player, groupId)
			run.characters[player] = player.Character
			local offset = (position - (#present + 1) / 2) * ENTRY_SPACING
			teleport(
				player,
				CFrame.new(startCenter + Vector3.new(offset, 3, LabyrinthRules.roomSize(layout, layout.startId).Z / 4))
			)
		end
		-- Coffres et dalles des salles cachées : posés ici, détruits avec le labyrinthe à la fin ; chaque coffre s'ouvre par une invite que le SERVEUR contrôle.
		local props = LabyrinthService.populate(model, layout, origin, run.rng, variant.pieces or 0, variant.pieceStyle)
		run.props = props
		for _, chest in props.chests do
			if chest.kind == "piece" then
				run.piecesTotal += 1
			end
		end
		for _, chest in props.chests do
			-- Le serveur mesure lui-même le maintien (début du maintien reçu, durée minimale à 80 % de la config pour la latence) et la distance : un déclenchement forcé est refusé.
			-- Roblox envoie « fin du maintien » AVANT « déclenché » quand le maintien est complet (vu en Play le 2026-12-20) : la fin est donc
			-- notée, pas effacée, sinon aucun coffre ne s'ouvrait. Le maintien compte de son début à sa fin (ou à maintenant s'il dure encore).
			local holdStart: { [Player]: number } = {}
			local holdEnd: { [Player]: number } = {}
			chest.prompt.PromptButtonHoldBegan:Connect(function(who: Player)
				holdStart[who] = os.clock()
				holdEnd[who] = nil
			end)
			chest.prompt.PromptButtonHoldEnded:Connect(function(who: Player)
				holdEnd[who] = os.clock()
			end)
			chest.prompt.Triggered:Connect(function(who: Player)
				local holdBegan = holdStart[who]
				local holdEnded = holdEnd[who] or os.clock()
				holdStart[who], holdEnd[who] = nil, nil
				local needed = chest.prompt.HoldDuration * 0.8
				if needed > 0 and (holdBegan == nil or holdEnded - holdBegan < needed) then
					return
				end
				local character = who.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				if root == nil or not root:IsA("BasePart") then
					return
				end
				if (root.Position - chest.part.Position).Magnitude > chest.prompt.MaxActivationDistance + 3 then
					return
				end
				openChest(run, chest, who)
			end)
		end
		if #props.tiles > 0 then
			run.trap = { roomId = props.tiles[1].roomId, active = false, nextAt = 0, hurt = {} }
		end
		if props.gauntlet ~= nil then
			run.gauntlet = { at = nil, hurt = {}, shots = {} }
		end
		if #props.plates > 0 then
			run.puzzle = { roomId = props.plates[1].roomId, solved = false, announced = false }
		end
		for _, member in present do
			member:SetAttribute("ExpeditionPiecesFound", 0)
			member:SetAttribute("ExpeditionPiecesTotal", run.piecesTotal)
			member:SetAttribute("ExpeditionDig", dig.id) -- pour que l'interface prenne le thème de la Fouille (Égypte ou Classique) ; affichage seulement
		end
		refreshDoors(run) -- tous les passages du plan s'ouvrent, sauf ceux du boss
		publishRun(run)
		for _, member in present do
			-- Première Fouille de cette Aile pour ce joueur : l'écran qui explique quoi faire (une seule fois par compte et par Fouille).
			local data = DataService.get(member)
			local seenKey = "digIntro_" .. dig.id
			if data ~= nil and not data.tutorial.seen[seenKey] then
				data.tutorial.seen[seenKey] = true
				Remotes.get(Remotes.Names.DigIntro):FireClient(member, dig.id)
			else
				notify(member, if tutorial then "run.start.tutorial" else "run.start") -- pas en plus de l'explication : un seul message à la fois
			end
		end
		setHint(run, "tutorial.run.explore")
	end)
	if not ok then
		warn(`[ExpeditionService] démarrage de {groupId} impossible : {err}`)
		endRun(run, false, "err.tryAgain")
		return
	end
	runs[groupId] = run -- la boucle ne suit l'expédition qu'une fois sa préparation réussie
end

-- Salle (du plan) où se trouve un joueur debout, nil s'il est dans un couloir ou hors du plan.
local function roomOf(run: Run, player: Player): string?
	local root = getRoot(player)
	if root == nil or not HealthService.isTargetable(player) then
		return nil
	end
	if not run.layout.pieceGates and math.abs(root.Position.Y - run.origin.Y) > ROOM_HEIGHT_TOLERANCE then
		return nil -- au-dessus ou sous le décor : pas dans une salle
	end
	return LabyrinthRules.roomAt(run.layout, root.Position, run.origin)
end

-- Le labyrinthe est libre à explorer : une salle de combat se déclenche quand on y entre, dans n'importe quel ordre. Le boss exige que TOUTES les salles de combat
-- soient vaincues (sa porte est fermée jusque-là) : un joueur trouvé dans sa salle avant (téléportation, mur franchi) ne déclenche rien et est ramené au départ.
local function isRoomUnlocked(run: Run, roomId: string): boolean
	if run.layout.rooms[roomId].kind == "boss" then
		return isBossReady(run)
	end
	return true
end

-- Coffre ouvert par un joueur (invite maintenue) : le serveur vérifie tout (expédition en cours, joueur du groupe et debout, présent DANS la salle du coffre,
-- coffre pas encore ouvert). Les Fragments ne sont PAS versés ici : ils s'ajoutent au bonus versé à la fin validée.
openChest = function(run: Run, chest: LabyrinthService.Chest, player: Player)
	if run.ended or chest.opened or table.find(run.players, player) == nil then
		return
	end
	if not HealthService.isTargetable(player) or roomOf(run, player) ~= chest.roomId then
		return
	end
	local config = (Labyrinth.Chests :: any)[chest.kind]
	if config == nil or run.roomState[chest.roomId] == "idle" or run.roomState[chest.roomId] == "active" then
		return -- salle encore gardée : pas de morceau
	end
	chest.opened = true -- avant tout le reste : deux joueurs qui déclenchent ensemble ne comptent qu'une fois
	chest.prompt.Enabled = false
	-- Ramassé : le morceau ou le coffre disparaît (support invisible, modèle et lueur retirés).
	chest.part.Transparency = 1
	chest.part.CanCollide = false
	for _, child in chest.part:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Light") then
			child:Destroy()
		end
	end
	run.bonus += config.fragments
	local isPiece = chest.kind == "piece"
	if isPiece then
		run.piecesFound += 1
		run.taken[chest.roomId] = true
		run.mapDirty = true
		local gauntlet, props = run.gauntlet, run.props
		if gauntlet ~= nil and props ~= nil and props.gauntlet ~= nil and props.gauntlet.roomId == chest.roomId then
			gauntlet.at = workspace:GetServerTimeNow() + Temple.Gauntlet.boulderDelay
			props.gauntlet.boulder:SetAttribute("RollAt", gauntlet.at) -- le rocher se réveille
			for _, member in run.players do
				notify(member, "run.boulder")
			end
		end
		for _, member in run.players do
			member:SetAttribute("ExpeditionPiecesFound", run.piecesFound)
		end
	else
		run.roomState[chest.roomId] = "cleared" -- la carte l'affiche en vert
		run.mapDirty = true
	end
	for _, member in run.players do
		if isPiece then
			notify(member, run.pieceKey, run.piecesFound, run.piecesTotal)
		else
			notify(member, "run.treasure", config.fragments)
		end
	end
end

-- Salle piégée : tant qu'un joueur y est, toutes les `intervalSeconds` quelques dalles clignotent (avertissement) puis frappent ; un joueur dessus perd de la vie
-- (une fois par frappe). Appelée à 10 Hz ; au repos (personne dans la salle) les dalles sont éteintes et rien n'est simulé.
-- Énigme d'équipe (mode B, Labyrinth.Puzzle) : une dalle s'allume sous un joueur et reste allumée `litSeconds` ; les 2 allumées ensemble = résolue.
-- Le serveur lit lui-même la position des joueurs (rien ne vient du client). Résolue : Fragments en bonus (fin validée), passage du boss ouvert.
local function updatePuzzle(run: Run)
	local puzzle, props = run.puzzle, run.props
	if puzzle == nil or props == nil or run.ended or puzzle.solved then
		return
	end
	local now = os.clock()
	local half = Labyrinth.Puzzle.plateSize / 2 + 0.5
	local allLit = true
	for _, plate in props.plates do
		for _, player in run.players do
			local root = getRoot(player)
			if
				root ~= nil
				and HealthService.isTargetable(player)
				and math.abs(root.Position.X - plate.center.X) <= half
				and math.abs(root.Position.Z - plate.center.Z) <= half
				and math.abs(root.Position.Y - plate.center.Y) <= 8
			then
				plate.litUntil = now + Labyrinth.Puzzle.litSeconds
			end
		end
		local lit = now < plate.litUntil
		LabyrinthService.setPlateLook(plate, if lit then "lit" else "off")
		allLit = allLit and lit
	end
	-- Premier joueur dans la salle : on explique l'énigme (une fois).
	if not puzzle.announced then
		for _, player in run.players do
			if roomOf(run, player) == puzzle.roomId then
				puzzle.announced = true
				for _, member in run.players do
					notify(member, "run.puzzle.enter")
				end
				break
			end
		end
	end
	if not allLit then
		return
	end
	puzzle.solved = true
	run.bonus += Labyrinth.Puzzle.fragments
	for _, plate in props.plates do
		LabyrinthService.setPlateLook(plate, "solved")
	end
	for _, member in run.players do
		notify(member, "run.puzzle.solved", Labyrinth.Puzzle.fragments)
	end
	run.mapDirty = true
	refreshDoors(run)
end

-- Couloir piégé (Config/Temple.Gauntlet), à 10 Hz. Le serveur lit lui-même la position des joueurs ; les clients dessinent flèches et rocher d'après les
-- attributs FireAt et RollAt (heure du serveur).
local function updateGauntlet(run: Run)
	local state, props = run.gauntlet, run.props
	if state == nil or props == nil or props.gauntlet == nil or run.ended then
		return
	end
	local g = Temple.Gauntlet
	local now = workspace:GetServerTimeNow()
	local half = g.plateSize / 2
	local present: { [Player]: Vector3 } = {}
	for _, player in run.players do
		local root = getRoot(player)
		if root ~= nil and roomOf(run, player) == props.gauntlet.roomId then
			present[player] = root.Position
		end
	end
	for _, plate in props.gauntlet.plates do
		if now >= plate.armedAt then
			local who: { Player } = {}
			for player, position in present do
				if
					math.abs(position.X - plate.center.X) <= half
					and math.abs(position.Z - plate.center.Z) <= half
					and position.Y - plate.center.Y <= 4.2 -- on peut sauter par-dessus
				then
					table.insert(who, player)
				end
			end
			if #who > 0 then
				plate.armedAt = now + g.rearm
				plate.part:SetAttribute("FireAt", now + g.arrowDelay)
				table.insert(state.shots, { at = now + g.arrowDelay, center = plate.center, who = who })
			end
		end
	end
	for index = #state.shots, 1, -1 do
		local shot = state.shots[index]
		if now >= shot.at then
			table.remove(state.shots, index)
			for player, position in present do
				-- Celui qui a marché dessus, et tout équipier resté dans la rangée.
				if table.find(shot.who, player) ~= nil or math.abs(position.Z - shot.center.Z) <= half then
					HealthService.damage(player, g.arrowDamage)
				end
			end
		end
	end
	local at = state.at
	if at ~= nil and now >= at then
		local travelled = Temple.boulderTravel(now - at)
		local z = run.origin.Z + g.boulderFrom + travelled
		for player, position in present do
			if not state.hurt[player] and math.abs(position.Z - z) <= g.boulderRadius then
				state.hurt[player] = true -- il ne passe qu'une fois sur chacun
				HealthService.damage(player, g.boulderDamage)
			end
		end
		if travelled >= g.boulderTo - g.boulderFrom then
			state.at = nil
		end
	end
end

local function updateTrap(run: Run)
	local trap, props = run.trap, run.props
	if trap == nil or props == nil or run.ended then
		return
	end
	local now = os.clock()
	local present: { Player } = {}
	for _, player in run.players do
		if roomOf(run, player) == trap.roomId then
			table.insert(present, player)
		end
	end
	if #present == 0 then
		if trap.active then
			trap.active = false
			for _, tile in props.tiles do
				tile.state = "idle"
				LabyrinthService.setTileLook(tile, "idle")
			end
		end
		return
	end
	if not trap.active then
		trap.active = true
		trap.nextAt = now + 1 -- un instant de grâce à l'entrée
	end
	if now >= trap.nextAt then
		trap.nextAt = now + Labyrinth.Trap.intervalSeconds
		trap.hurt = {} -- une nouvelle vague : un joueur ne peut être touché qu'UNE fois par vague, même s'il croise plusieurs dalles
		for _, index in LabyrinthRules.pickTiles(run.rng, Labyrinth.Trap.tilesPerWave, #props.tiles) do
			local tile = props.tiles[index]
			if tile.state == "idle" then
				tile.state = "warn"
				tile.untilAt = now + Labyrinth.Trap.warnSeconds
				LabyrinthService.setTileLook(tile, "warn")
			end
		end
	end
	for _, tile in props.tiles do
		if tile.state == "warn" and now >= tile.untilAt then
			tile.state = "hit"
			tile.untilAt = now + Labyrinth.Trap.activeSeconds
			LabyrinthService.setTileLook(tile, "hit")
		end
		if tile.state == "hit" then
			for _, player in present do
				local root = getRoot(player)
				if
					root ~= nil
					and not trap.hurt[player]
					and LabyrinthRules.isOnTile(root.Position, tile.center, 0.5)
				then
					trap.hurt[player] = true
					HealthService.damage(player, Labyrinth.Trap.damage)
				end
			end
			if now >= tile.untilAt then
				tile.state = "idle"
				LabyrinthService.setTileLook(tile, "idle")
			end
		end
	end
end

-- Un joueur entre dans une salle de combat ou du boss encore intacte : la vague (ou Anubis) se déclenche. Rend false si l'expédition doit être annulée.
local function engageRoom(run: Run, roomId: string, now: number): boolean
	local room = run.layout.rooms[roomId]
	run.roomState[roomId] = "active"
	run.mapDirty = true -- ses portes se ferment : la carte le montre
	EnemyService.setBounds(run.groupId, LabyrinthRules.roomBounds(run.layout, roomId, run.origin, ROOM_MARGIN))
	if room.kind == "combat" then
		run.activeRoom = roomId
		run.wave = room.combatIndex or run.wave
		run.queue = buildWaveQueue(run.waves, run.wave, #run.players)
		run.spawnAt = now + ROOM_GRACE
		publishRun(run)
		setHint(run, "tutorial.run.fight")
		return true
	end
	-- Salle du boss : Anubis apparaît dans sa moitié nord. S'il ne peut pas apparaître, l'expédition est annulée sans coût (jamais une fausse victoire).
	local center = LabyrinthRules.roomCenter(run.layout, roomId, run.origin)
	local point = center + Vector3.new(0, 0, -LabyrinthRules.roomSize(run.layout, roomId).Z * 0.25)
	if EnemyService.spawn(run.groupId, run.bossId, point) == nil then
		return false
	end
	run.bossSpawned = true
	ExpeditionLobbyService.bossReached(run.groupId)
	run.wave = run.combatTotal
	publishRun(run)
	setHint(run, "tutorial.run.boss")
	return true
end

-- Temple du Serpent : la flèche mène à la prochaine salle à finir (rien une fois dedans : on cherche).
local function templeWaypoint(run: Run, cell: string?): Vector3?
	for _, id in run.layout.order do
		local room = run.layout.rooms[id]
		if room.entry ~= nil and not run.taken[id] then
			return if cell == id then nil else run.origin + room.entry
		end
	end
	return nil
end

local function tickRun(run: Run)
	local now = os.clock()
	-- Tous les joueurs de la liste encore présents et en expédition ; ceux qui sont partis sortent du compte.
	for index = #run.players, 1, -1 do
		local player = run.players[index]
		if player.Parent ~= Players or not HealthService.isActive(player) then
			table.remove(run.players, index)
			EnemyService.removePlayer(run.groupId, player)
			clearRunAttributes(player)
		end
	end
	if #run.players == 0 then
		endRun(run, false, nil) -- tous partis ou éliminés avant la fin : annulée (les partants ont déjà été comptés par le salon)
		return
	end

	-- Défaite : plus personne de debout (tous KO). Une réanimation est encore possible tant qu'un coéquipier est debout.
	local standing = false
	for _, player in run.players do
		if HealthService.isTargetable(player) then
			standing = true
			break
		end
	end
	if not standing then
		endRun(run, true, "err.expedition.defeat")
		return
	end

	if now - run.startedAt >= Combat.Expedition.durationSeconds then
		endRun(run, true, "ok.expedition.timeout")
		return
	end

	-- Découverte : toute cellule où se tient un joueur debout entre dans la carte du groupe.
	for _, player in run.players do
		local roomId = roomOf(run, player)
		if roomId ~= nil then
			run.lastCell[player] = roomId
			if not run.discovered[roomId] then
				run.discovered[roomId] = true
				run.mapDirty = true
			end
		end
	end

	-- Entrée dans une salle : une seule salle de combat est active à la fois ; le boss se déclenche quand un joueur entre chez lui (sa porte n'a pu
	-- s'ouvrir qu'après la dernière salle de combat vaincue).
	if run.activeRoom == nil and not run.bossSpawned then
		for _, player in run.players do
			local roomId = roomOf(run, player)
			if roomId ~= nil and run.roomState[roomId] == "idle" then
				if isRoomUnlocked(run, roomId) then
					if not engageRoom(run, roomId, now) then
						endRun(run, false, "err.tryAgain")
						return
					end
					break
				else
					-- Boss avant la fin des combats : le joueur est ramené dans la salle de départ, rien ne se déclenche.
					teleport(
						player,
						CFrame.new(
							LabyrinthRules.roomCenter(run.layout, run.layout.startId, run.origin)
								+ Vector3.new(0, 3, LabyrinthRules.roomSize(run.layout, run.layout.startId).Z / 4)
						)
					)
				end
			end
		end
	end

	-- Salle de combat en cours : les ennemis apparaissent dans la salle sous le plafond simultané ; vaincue = portes voisines ouvertes.
	local active = run.activeRoom
	if active ~= nil and now >= run.spawnAt then
		while #run.queue > 0 and EnemyService.countEnemies(run.groupId) < Combat.Scaling.maxEnemiesPerGroup do
			local typeId = run.queue[1]
			if typeId == nil or EnemyService.spawn(run.groupId, typeId, spawnPoint(run, active)) == nil then
				break -- refusé (plafond atteint) : l'ennemi reste dans la file, on réessaie au prochain tour
			end
			table.remove(run.queue, 1)
		end
		if #run.queue == 0 and EnemyService.countEnemies(run.groupId) == 0 then
			run.roomState[active] = "cleared"
			run.mapDirty = true
			run.activeRoom = nil
			EnemyService.setBounds(run.groupId, nil)
			for _, chest in if run.props ~= nil then run.props.chests else {} do
				if chest.roomId == active and not chest.opened then
					chest.prompt.Enabled = true -- le morceau gardé peut être pris
				end
			end
			for _, player in run.players do
				notify(player, "run.roomCleared")
				-- Aucune régénération : les PV ne reviennent pas à la fin d'une salle (Combat.Player.roomClearHealFraction = 0 ; remettre une part ici pour soigner de nouveau).
				if Combat.Player.roomClearHealFraction > 0 then
					HealthService.heal(player, Combat.Player.maxHealth * Combat.Player.roomClearHealFraction)
				end
			end
		end
	end

	-- Portes : ouvertes ou refermées selon la salle en cours et l'avancement des combats.
	refreshDoors(run)

	-- Tous les combats vaincus : la carte révèle le boss et une flèche guide chaque joueur vers la prochaine cellule du chemin (calculée ici, par le serveur).
	if not run.bossRevealed and isBossReady(run) then
		run.bossRevealed = true
		for _, member in run.players do
			notify(member, "run.bossOpen")
		end
		setHint(run, "tutorial.run.bossOpen")
		run.bossDepths = LabyrinthRules.depths(run.layout, run.layout.bossId)
		run.mapDirty = true
	end
	if run.mapDirty then
		run.mapDirty = false
		sendMap(run)
	end
	local depths = run.bossDepths
	for _, player in run.players do
		local waypoint: Vector3? = nil
		local cell = run.lastCell[player]
		if depths ~= nil and not run.bossSpawned and cell ~= nil then
			local nextId = LabyrinthRules.nextStep(run.layout, depths, cell)
			if nextId ~= nil then
				waypoint = LabyrinthRules.roomCenter(run.layout, nextId, run.origin) + Vector3.new(0, 3, 0)
			end
		end
		if run.layout.pieceGates and not run.bossSpawned then
			waypoint = templeWaypoint(run, cell)
		end
		if player:GetAttribute("ExpeditionHint") ~= waypoint then
			player:SetAttribute("ExpeditionHint", waypoint)
		end
	end

	-- Combat de boss : on publie sa vie pour l'interface. La VICTOIRE vient uniquement du signal « Anubis tué » ; si le boss disparaît sans avoir été tué
	-- (erreur interne), l'expédition est annulée sans coût plutôt que déclarée gagnée. Ses invocations restantes sont effacées avec le groupe.
	if run.bossSpawned then
		if run.bossKilled then
			endRun(run, true, "ok.expedition.victory")
			return
		end
		local boss = EnemyService.getBoss(run.groupId)
		if boss == nil then
			endRun(run, false, "err.tryAgain")
			return
		end
		for _, player in run.players do
			player:SetAttribute("ExpeditionBossId", run.bossId)
			player:SetAttribute("ExpeditionBossHealth", boss.health)
			player:SetAttribute("ExpeditionBossPhase", boss.phase)
		end
	end
end

-- À appeler après Remotes.create() et HealthService / EnemyService / ExpeditionLobbyService.
function ExpeditionService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	mapRemote = Remotes.get(Remotes.Names.LabyrinthMap)
	ExpeditionLobbyService.onGroupReady(startRun)
	EnemyService.onKilled(function(groupId, enemyTypeId)
		local run = runs[groupId]
		if run ~= nil and run.bossSpawned and enemyTypeId == run.bossId then
			run.bossKilled = true
		end
	end)
	-- Un joueur éliminé (KO non relevé, personnage réinitialisé) rentre chez lui sans perte ; il reste dans le groupe jusqu'à la fin.
	local abandoning: { [Player]: boolean } = {}
	HealthService.onEliminated(function(player)
		clearRunAttributes(player)
		local abandoned = abandoning[player] == true
		abandoning[player] = nil
		local ownGroup = ExpeditionLobbyService.getGroupId(player)
		local run = if ownGroup ~= nil then runs[ownGroup] else nil
		if run ~= nil and not abandoned and not run.tutorial and isStillInside(run, player) then
			stayForCards(run, player) -- KO non relevé : ses cartes, là où il est tombé, pendant que l'équipe continue
		else
			MuseumService.teleportHome(player)
			notify(player, if abandoned then "ok.expedition.abandoned" else "err.expedition.eliminated")
		end
		-- Il a joué : l'expédition compte pour lui (gratuite du jour, délai) et il quitte le groupe, donc « Maison » et la file lui sont rendus.
		local groupId = ExpeditionLobbyService.getGroupId(player)
		if groupId ~= nil then
			ExpeditionLobbyService.releasePlayer(groupId, player, abandoned)
		end
	end)
	-- ABANDON : le joueur peut quitter une Fouille en cours (bouton du HUD de combat, avec confirmation côté client). Le serveur vérifie qu'il est vraiment en expédition ; l'abandon suit la
	-- règle d'un KO non relevé (l'expédition compte pour lui : gratuite du jour ou délai), donc on ne peut pas enchaîner les Fouilles gratuitement en abandonnant. Un message par seconde au plus.
	local lastAbandon: { [Player]: number } = {}
	Remotes.get(Remotes.Names.ExpeditionAbandon).OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastAbandon[player] or -math.huge) < 1 then
			return
		end
		lastAbandon[player] = now
		if not HealthService.isActive(player) then
			return
		end
		abandoning[player] = true
		if not HealthService.eliminate(player) then
			abandoning[player] = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAbandon[player] = nil
		abandoning[player] = nil
		local exit = exits[player]
		exits[player] = nil
		if exit ~= nil then
			releaseArena(exit.run)
		end
	end)
	-- Cartes retournées : retour au musée. Sans Fouille finie en attente, le message ne fait rien.
	Remotes.get(Remotes.Names.ExpeditionExit).OnServerEvent:Connect(sendHome)
	-- « Maison » est refusé pendant une expédition (sinon on la quitterait sans en subir la règle de départ).
	MuseumService.addHomeBlocker(function(player)
		if ExpeditionLobbyService.isInExpedition(player) then
			return "err.home.expedition"
		end
		return false
	end)
end

function ExpeditionService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(TICK)
			for player, exit in table.clone(exits) do
				if os.clock() >= exit.deadline then
					sendHome(player)
				end
			end
			for groupId, run in runs do
				local ok, err = pcall(tickRun, run)
				if not ok then
					warn(`[ExpeditionService] expédition {groupId} annulée : {err}`)
					endRun(run, false, "err.tryAgain")
				end
			end
		end
	end)
	-- Salle piégée : simulée à 10 Hz (les frappes durent une demi-seconde), seulement pour les expéditions qui en ont une.
	task.spawn(function()
		while true do
			task.wait(0.1)
			for groupId, run in runs do
				if run.puzzle ~= nil and not run.puzzle.solved then
					local ok, err = pcall(updatePuzzle, run)
					if not ok then
						warn(`[ExpeditionService] énigme de {groupId} : {err}`)
					end
				end
				if run.gauntlet ~= nil then
					local ok, err = pcall(updateGauntlet, run)
					if not ok then
						warn(`[ExpeditionService] couloir piégé de {groupId} : {err}`)
					end
				end
				if run.trap ~= nil then
					local ok, err = pcall(updateTrap, run)
					if not ok then
						warn(`[ExpeditionService] salle piégée de {groupId} : {err}`)
					end
				end
			end
		end
	end)
end

return ExpeditionService
