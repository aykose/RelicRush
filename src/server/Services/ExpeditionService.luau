--!strict

-- Déroulé d'une expédition (version MINIMALE jouable) : quand le salon forme un groupe, ce service l'emmène dans une arène du pool, enregistre ses
-- joueurs dans HealthService et EnemyService, fait apparaître les vagues d'ennemis (nombre adapté au groupe, plafond simultané), puis ramène tout le
-- monde chez soi à la fin. Fins possibles : toutes les vagues vaincues (victoire), temps écoulé, ou plus aucun joueur debout (défaite). Dans tous
-- les cas AUCUNE relique n'est perdue. L'expédition est « terminée » (ticket consommé, délai appliqué) via ExpeditionLobbyService.finish(groupId, true) ;
-- si elle ne peut pas démarrer, finish(groupId, false) l'annule sans coût. Les récompenses (module suivant) ne seront versées qu'à la fin validée.
-- L'arène est un décor préconstruit (Workspace.Arenas.Arena_N, outil tools/studio/build_arenas.luau) ; le boss Anubis viendra avec son propre module.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)
local EnemyService = require(script.Parent.EnemyService)
local ExpeditionLobbyService = require(script.Parent.ExpeditionLobbyService)
local HealthService = require(script.Parent.HealthService)
local MovementGuard = require(script.Parent.MovementGuard)
local MuseumService = require(script.Parent.MuseumService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Run = {
	groupId: string,
	arena: Model,
	arenaIndex: number,
	players: { Player }, -- joueurs encore dans l'expédition (les éliminés en sortent)
	startedAt: number, -- os.clock()
	wave: number, -- vague en cours (0 = pas commencée)
	queue: { string }, -- ennemis de la vague encore à faire apparaître
	nextWaveAt: number, -- os.clock() de la prochaine vague
	bossSpawned: boolean, -- Anubis est apparu après la dernière vague
	bossKilled: boolean, -- un coup du joueur a VRAIMENT tué Anubis (signal d'EnemyService) : seule condition de victoire
	ended: boolean,
}

local TICK = 0.5
local WAVE_PAUSE = 3 -- secondes entre deux vagues
local MIN_SPAWN_DISTANCE = 12 -- un ennemi n'apparaît pas sur un joueur
local ENTRY_SPACING = 4

local ExpeditionService = {}

local runs: { [string]: Run } = {}
local arenaUsed: { [number]: boolean } = {}
local notifyRemote: RemoteEvent
local started = false

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function arenaFolder(): Instance?
	return workspace:FindFirstChild("Arenas")
end

local function claimArena(): (Model?, number)
	local folder = arenaFolder()
	if folder == nil then
		return nil, 0
	end
	for index = 1, Combat.Expedition.arenas do
		local arena = folder:FindFirstChild("Arena_" .. index)
		if arena ~= nil and arena:IsA("Model") and not arenaUsed[index] then
			arenaUsed[index] = true
			return arena, index
		end
	end
	return nil, 0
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
		player:SetAttribute("ExpeditionWaves", #Combat.Waves)
		player:SetAttribute("ExpeditionEndsAt", endsAt)
	end
end

local function clearRunAttributes(player: Player)
	for _, name in
		{ "ExpeditionWave", "ExpeditionWaves", "ExpeditionEndsAt", "ExpeditionBossHealth", "ExpeditionBossPhase" }
	do
		player:SetAttribute(name, nil)
	end
end

-- Point d'apparition d'un ennemi dans la moitié « fond » de l'arène, loin des joueurs.
local function spawnPoint(run: Run): Vector3?
	local floor = run.arena:FindFirstChild("Floor")
	if floor == nil or not floor:IsA("BasePart") then
		return nil
	end
	local half = floor.Size / 2
	for _ = 1, 8 do
		local local3 = Vector3.new((math.random() * 2 - 1) * (half.X - 6), 0, -half.Z * (0.2 + math.random() * 0.7))
		local world = floor.CFrame:PointToWorldSpace(local3)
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
	return floor.CFrame:PointToWorldSpace(Vector3.new(0, 0, -half.Z * 0.8))
end

local function buildWaveQueue(wave: number, playerCount: number): { string }
	local queue: { string } = {}
	for _, entry in Combat.Waves[wave] do
		for _ = 1, CombatRules.enemyCount(entry.count, playerCount) do
			table.insert(queue, entry.type)
		end
	end
	return queue
end

-- Termine l'expédition : tout le monde rentre chez soi sans perte, l'arène est libérée, le salon applique ticket / délai si elle est terminée.
local function endRun(run: Run, completed: boolean, messageKey: string?)
	if run.ended then
		return
	end
	run.ended = true
	runs[run.groupId] = nil
	-- Chaque étape est protégée : une erreur sur un joueur ne doit JAMAIS empêcher de libérer l'arène ni de prévenir le salon.
	pcall(EnemyService.removeGroup, run.groupId)
	for _, player in run.players do
		local ok, err = pcall(function()
			HealthService.leave(player)
			clearRunAttributes(player)
			if player.Parent == Players then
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
	arenaUsed[run.arenaIndex] = nil
	ExpeditionLobbyService.finish(
		run.groupId,
		completed,
		if messageKey == "ok.expedition.victory" then "victory" else "defeat"
	)
end

local function startRun(groupId: string, players: { Player })
	local arena, index = claimArena()
	local entry = if arena then arena:FindFirstChild("Entry") else nil
	local floor = if arena then arena:FindFirstChild("Floor") else nil
	if arena == nil or entry == nil or not entry:IsA("BasePart") or floor == nil or not floor:IsA("BasePart") then
		if arena ~= nil then
			arenaUsed[index] = nil
		end
		ExpeditionLobbyService.finish(groupId, false) -- pas d'arène : annulée sans aucun coût
		return
	end
	local present: { Player } = {}
	for _, player in players do
		if player.Parent == Players and getRoot(player) ~= nil then
			table.insert(present, player)
		end
	end
	if #present == 0 then
		arenaUsed[index] = nil
		ExpeditionLobbyService.finish(groupId, false)
		return
	end
	local run: Run = {
		groupId = groupId,
		arena = arena,
		arenaIndex = index,
		players = present,
		startedAt = os.clock(),
		wave = 0,
		queue = {},
		nextWaveAt = os.clock() + WAVE_PAUSE,
		bossSpawned = false,
		bossKilled = false,
		ended = false,
	}
	-- La préparation est protégée : si elle plante, on défait tout (joueurs ramenés, arène libérée) et l'expédition est annulée sans coût.
	local ok, err = pcall(function()
		EnemyService.createGroup(groupId, present, floor.Position.Y + floor.Size.Y / 2)
		for position, player in present do
			HealthService.enter(player, groupId)
			local offset = (position - (#present + 1) / 2) * ENTRY_SPACING
			teleport(player, entry.CFrame * CFrame.new(offset, 3, 0))
		end
		publishRun(run)
	end)
	if not ok then
		warn(`[ExpeditionService] démarrage de {groupId} impossible : {err}`)
		endRun(run, false, "err.tryAgain")
		return
	end
	runs[groupId] = run -- la boucle ne suit l'expédition qu'une fois sa préparation réussie
end

local function tickRun(run: Run)
	local now = os.clock()
	-- Tous les joueurs de la liste encore présents et en expédition ; ceux qui sont partis sortent du compte.
	for index = #run.players, 1, -1 do
		local player = run.players[index]
		if player.Parent ~= Players or not HealthService.isActive(player) then
			table.remove(run.players, index)
			EnemyService.removePlayer(run.groupId, player)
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

	-- Vagues : on fait apparaître la file de la vague en cours sous le plafond d'ennemis simultanés.
	while #run.queue > 0 and EnemyService.countEnemies(run.groupId) < Combat.Scaling.maxEnemiesPerGroup do
		local point = spawnPoint(run)
		local typeId = table.remove(run.queue, 1)
		if point ~= nil and typeId ~= nil then
			EnemyService.spawn(run.groupId, typeId, point)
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
			player:SetAttribute("ExpeditionBossHealth", boss.health)
			player:SetAttribute("ExpeditionBossPhase", boss.phase)
		end
		return
	end
	if #run.queue == 0 and EnemyService.countEnemies(run.groupId) == 0 and now >= run.nextWaveAt then
		if run.wave >= #Combat.Waves then
			-- Dernière vague vaincue : Anubis apparaît au fond de l'arène.
			local floor = run.arena:FindFirstChild("Floor")
			if floor ~= nil and floor:IsA("BasePart") then
				local point = floor.CFrame:PointToWorldSpace(Vector3.new(0, 0, -floor.Size.Z * 0.35))
				if EnemyService.spawn(run.groupId, Combat.Boss.id, point) ~= nil then
					run.bossSpawned = true
					return
				end
			end
			endRun(run, true, "ok.expedition.victory") -- arène sans sol ou boss impossible à faire apparaître : on termine plutôt que de bloquer
			return
		end
		run.wave += 1
		run.queue = buildWaveQueue(run.wave, #run.players)
		run.nextWaveAt = now + WAVE_PAUSE
		publishRun(run)
	elseif #run.queue == 0 and EnemyService.countEnemies(run.groupId) > 0 then
		run.nextWaveAt = now + WAVE_PAUSE -- la pause ne court qu'une fois la vague vaincue
	end
end

-- À appeler après Remotes.create() et HealthService / EnemyService / ExpeditionLobbyService.
function ExpeditionService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	ExpeditionLobbyService.onGroupReady(startRun)
	EnemyService.onKilled(function(groupId, enemyTypeId)
		local run = runs[groupId]
		if run ~= nil and enemyTypeId == Combat.Boss.id then
			run.bossKilled = true
		end
	end)
	-- Un joueur éliminé (KO non relevé, personnage réinitialisé) rentre chez lui sans perte ; il reste dans le groupe jusqu'à la fin.
	HealthService.onEliminated(function(player)
		clearRunAttributes(player)
		MuseumService.teleportHome(player)
		notify(player, "err.expedition.eliminated")
		-- Il a joué : l'expédition compte pour lui (gratuite du jour, délai, ticket) et il quitte le groupe, donc « Maison » et la file lui sont rendus.
		local groupId = ExpeditionLobbyService.getGroupId(player)
		if groupId ~= nil then
			ExpeditionLobbyService.releasePlayer(groupId, player)
		end
	end)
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
			for groupId, run in runs do
				local ok, err = pcall(tickRun, run)
				if not ok then
					warn(`[ExpeditionService] expédition {groupId} annulée : {err}`)
					endRun(run, false, "err.tryAgain")
				end
			end
		end
	end)
end

return ExpeditionService
