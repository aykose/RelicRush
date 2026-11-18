--!strict

-- Garde de mouvement (anti-téléport et anti-vitesse). Le personnage appartient au réseau de son client : sa position et son
-- WalkSpeed sont des DONNÉES CLIENT. Le serveur mesure donc lui-même la vitesse horizontale réellement parcourue (le
-- vertical est ignoré : chutes et sauts) et la compare à la vitesse que LE SERVEUR attend (MovementService).
--
-- Principe central : toute position de RÉFÉRENCE vient du serveur, jamais du client. La référence est la dernière position
-- jugée valide (« verified »), ou la destination d'une téléportation voulue par le serveur, ou le point d'apparition d'un
-- nouveau personnage. Aucun reset, aucune période de grâce, aucun premier échantillon n'adopte la position annoncée par le client.
--
-- Pour TOUS les joueurs (échantillon toutes les 0,25 s), sur 1 s (et 5 s pour la vitesse truquée maintenue) :
--   * saut net (distance >= severeFactor x la limite) : impossible en jeu normal. Violation immédiate.
--   * dépassement modéré (vitesse truquée, ou simple retard réseau) : un premier dépassement est un avertissement, le deuxième
--     en moins de 10 s est une violation. UN SEUL événement compte UN avertissement (la fenêtre est vidée après chaque
--     détection, sinon un même pic compterait deux fois).
--   * HORS VOL (joueur ni voleur, ni victime, ni étourdi), un dépassement modéré est ignoré (retard réseau : pas d'effet élastique).
--   * sinon le joueur est ramené à sa dernière position valide, pour que la position du serveur ne soit jamais
--     celle d'un saut non validé. Une violation (pas un simple avertissement) interdit aussi vol, filet et achat pendant
--     suspiciousSeconds et, pour un joueur concerné par un vol, annule le vol.
--
-- checkNow : avant toute décision du serveur qui dépend du lieu où se trouve le joueur (achat, vol, filet, livraison), on
-- échantillonne tout de suite ; la réponse est false au moindre dépassement, à une violation récente, ou si l'état vient
-- d'être créé (aucune référence à comparer). Une téléportation voulue par le serveur (Maison, assignation du musée) doit
-- appeler noteTeleport AVEC sa destination.
--
-- Ce que ce garde NE fait PAS : les murs et le noclip, les petits déplacements sous les seuils, la position verticale.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local MovementService = require(script.Parent.MovementService)

type Sample = { t: number, d: number, dt: number }

type State = {
	lastPosition: Vector3,
	lastClock: number,
	samples: { Sample }, -- fenêtre courte
	longSamples: { Sample }, -- fenêtre longue
	verified: CFrame, -- référence SERVEUR : dernière position jugée valide, ou destination de téléportation
	graceStart: number,
	graceUntil: number,
	stunAnchor: CFrame?,
}

local MovementGuard = {}

local states: { [Player]: State } = {}
local strikes: { [Player]: { number } } = {} -- survit à la mort et au respawn : mourir ne remet pas les avertissements à zéro
local graceRejects: { [Player]: { number } } = {} -- rejets en période de grâce (os.clock)
local lastViolations: { [Player]: number } = {}
local enforced: { [Player]: boolean } = {} -- joueurs surveillés de près (vol), recalculé à chaque pas
local provider: (() -> { Player })? = nil
local listeners: { (Player, boolean) -> () } = {}
local started = false

local function allowedDistance(expectedSpeed: number, seconds: number, tolerance: number, slack: number): number
	return expectedSpeed * seconds * tolerance + slack
end

-- Fonction pure (testable) : la distance parcourue sur la durée dépasse-t-elle la limite ? Écrit en positif : une distance NaN
-- fait échouer la comparaison, donc c'est une violation.
function MovementGuard.isViolation(
	distance: number,
	seconds: number,
	expectedSpeed: number,
	tolerance: number?,
	slack: number?
): boolean
	local allowed = allowedDistance(
		expectedSpeed,
		seconds,
		tolerance or Settings.Guard.speedTolerance,
		slack or Settings.Guard.slack
	)
	return not (distance <= allowed)
end

-- Fonction pure : 0 = permis, 1 = dépassement modéré, 2 = saut net (téléport).
function MovementGuard.severity(distance: number, seconds: number, expectedSpeed: number): number
	local allowed = allowedDistance(expectedSpeed, seconds, Settings.Guard.speedTolerance, Settings.Guard.slack)
	if distance <= allowed then
		return 0
	end
	-- NaN et distances très grandes tombent ici aussi : on ne tolère jamais une valeur non finie.
	if not (distance < allowed * Settings.Guard.severeFactor) then
		return 2
	end
	return 1
end

-- Qui surveiller de près (en plus des joueurs étourdis). Appelé à chaque pas.
function MovementGuard.setProvider(callback: () -> { Player })
	provider = callback
end

-- Appelé après le retour à la dernière position valide d'un joueur surveillé EN VIOLATION : (joueur, saut net ?).
function MovementGuard.onViolation(callback: (Player, boolean) -> ())
	table.insert(listeners, callback)
end

-- Violation il y a moins de `seconds` : on lui refuse vol, filet et achat un court instant.
function MovementGuard.recentViolation(player: Player, seconds: number): boolean
	local last = lastViolations[player]
	return last ~= nil and os.clock() - last < seconds
end

-- Dernière position jugée valide (nil si le joueur n'est pas encore mesuré). Une action qui dépend du lieu où il se trouve
-- (livraison dans son musée) doit regarder CETTE position, pas celle que son client vient d'annoncer.
function MovementGuard.getVerifiedPosition(player: Player): Vector3?
	local state = states[player]
	return if state ~= nil then state.verified.Position else nil
end

local function isFinite(position: Vector3): boolean
	return position.X == position.X
		and position.Y == position.Y
		and position.Z == position.Z
		and math.abs(position.X) < 1e7
		and math.abs(position.Y) < 1e7
		and math.abs(position.Z) < 1e7
end

local function getCharacterParts(player: Player): (Model?, BasePart?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return nil, nil
	end
	return character, root
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Nouvel état ancré sur une référence SERVEUR, avec une courte période pendant laquelle les paquets clients en retard sont
-- rejetés (le joueur est ramené à la référence) sans être jugés.
local function newState(reference: CFrame, now: number): State
	return {
		lastPosition = reference.Position,
		lastClock = now,
		samples = {},
		longSamples = {},
		verified = reference,
		graceStart = now,
		graceUntil = now + Settings.Guard.teleportGrace,
		stunAnchor = nil,
	}
end

-- Jeton opaque de la référence actuelle : il change dès que le serveur repose la référence (téléportation, réapparition, correction). Un service qui juge un
-- déplacement un peu plus tard (esquive) le compare : si le jeton a changé, un autre service a déplacé le joueur entre-temps et il ne faut rien corriger.
function MovementGuard.referenceToken(player: Player): any?
	return states[player]
end

-- Téléportation voulue par le serveur : la référence devient la destination SERVEUR (jamais la position du client).
function MovementGuard.noteTeleport(player: Player, destination: CFrame)
	if player.Parent ~= Players then
		return -- parti entre-temps : ne pas recréer d'état pour un joueur absent
	end
	local now = os.clock()
	states[player] = newState(destination, now)
end

local function prune(samples: { Sample }, now: number, window: number)
	while #samples > 0 and now - samples[1].t > window do
		table.remove(samples, 1)
	end
end

local function totals(samples: { Sample }): (number, number)
	local distance, seconds = 0, 0
	for _, sample in samples do
		distance += sample.d
		seconds += sample.dt
	end
	return distance, seconds
end

-- Un dépassement modéré : le premier est un avertissement, le deuxième en moins de strikeSeconds est une violation.
local function recordStrike(player: Player, now: number): boolean
	local list = strikes[player]
	if list == nil then
		list = {}
		strikes[player] = list
	end
	for index = #list, 1, -1 do
		if now - list[index] > Settings.Guard.strikeSeconds then
			table.remove(list, index)
		end
	end
	table.insert(list, now)
	return #list >= 2
end

-- Ramène le joueur à la référence serveur et ouvre une courte grâce : les paquets en retard qui rapportent encore l'ancienne
-- position seront rejetés sans être jugés.
local function snapBack(character: Model, root: BasePart, state: State, now: number)
	character:PivotTo(state.verified)
	root.AssemblyLinearVelocity = Vector3.zero
	state.lastPosition = state.verified.Position
	state.lastClock = now
	state.samples = {}
	state.longSamples = {}
	state.graceStart = now
	state.graceUntil = now + Settings.Guard.teleportGrace
end

-- Mesure le déplacement d'un joueur depuis le dernier échantillon et juge. Appelé par le pas régulier ET par checkNow.
-- Rend (niveau : 0 permis, 1 modéré, 2 saut net), (état créé à l'instant : aucune référence pour juger).
local function sample(player: Player): (number, boolean)
	if player.Parent ~= Players then
		return 0, false
	end
	local character, root = getCharacterParts(player)
	local now = os.clock()
	if character == nil or root == nil then
		states[player] = nil -- mort ou absent : CharacterAdded recrée l'état depuis le point d'apparition SERVEUR
		return 0, true -- aucune position à juger : checkNow répond false (pas de décision sur un personnage mort ou absent)
	end

	local state = states[player]
	if state == nil then
		-- Aucune référence serveur (cas anormal) : on repart de la position actuelle, mais rien n'est jugé fiable ce tour-ci.
		if isFinite(root.Position) then
			states[player] = newState(root.CFrame, now)
		end
		return 0, true
	end

	-- Position non finie envoyée par le client : saut net, on ne l'adopte jamais.
	if not isFinite(root.Position) then
		lastViolations[player] = now
		snapBack(character, root, state, now)
		return 2, false
	end

	MovementService.refresh(player) -- vitesse et saut réimposés par le serveur, pour TOUS les joueurs

	-- Période de grâce : la référence reste la destination serveur ; le client ne peut pas s'y éloigner plus vite qu'à pied.
	if now < state.graceUntil then
		local radius = allowedDistance(
			MovementService.getExpectedSpeed(player),
			now - state.graceStart,
			Settings.Guard.speedTolerance,
			Settings.Guard.slack
		)
		if not (horizontalDistance(root.Position, state.verified.Position) <= radius) then
			snapBack(character, root, state, now)
			-- Un rejet en période de grâce n'est pas une faute en soi (paquets en retard), mais un client qui s'obstine à repartir de
			-- la mauvaise position est un téléporteur : au-delà de 3 rejets en 10 s, c'est une violation.
			local list = graceRejects[player]
			if list == nil then
				list = {}
				graceRejects[player] = list
			end
			for index = #list, 1, -1 do
				if now - list[index] > Settings.Guard.strikeSeconds then
					table.remove(list, index)
				end
			end
			table.insert(list, now)
			if #list > 3 then
				graceRejects[player] = {}
				lastViolations[player] = now
				for _, callback in listeners do
					local ok, err = pcall(callback, player, true)
					if not ok then
						warn(`[MovementGuard] écouteur échoué : {err}`)
					end
				end
				return 2, false
			end
		else
			state.lastPosition = root.Position
			state.lastClock = now
			state.samples = {}
			state.longSamples = {}
		end
		return 0, false
	end

	-- Étourdi : on retient le point d'impact et on y ramène le joueur s'il s'en éloigne (le serveur ancre aussi sa racine).
	if MovementService.isStunned(player) then
		local anchor = state.stunAnchor
		if anchor == nil then
			anchor = root.CFrame
			state.stunAnchor = anchor
		end
		if not (horizontalDistance(root.Position, anchor.Position) <= Settings.Guard.stunDrift) then
			lastViolations[player] = now
			character:PivotTo(anchor)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		state.lastPosition = root.Position
		state.lastClock = now
		state.samples = {}
		state.longSamples = {}
		state.verified = root.CFrame
		return 0, false
	end
	state.stunAnchor = nil

	local dt = now - state.lastClock
	if not (dt > 0) then
		return 0, false
	end
	local distance = horizontalDistance(root.Position, state.lastPosition)
	state.lastPosition = root.Position
	state.lastClock = now
	table.insert(state.samples, { t = now, d = distance, dt = dt })
	table.insert(state.longSamples, { t = now, d = distance, dt = dt })
	prune(state.samples, now, Settings.Guard.windowSeconds)
	prune(state.longSamples, now, Settings.Guard.longWindowSeconds)

	-- La limite courte est calculée sur AU MOINS une fenêtre entière : un échantillon isolé et court ne peut pas échapper au
	-- jugement (pas de « porte » après un reset), et il n'est jugé que sur la limite d'une seconde entière, donc sans excès.
	local expected = MovementService.getExpectedSpeed(player)
	local shortDistance, shortSeconds = totals(state.samples)
	local level = MovementGuard.severity(shortDistance, math.max(shortSeconds, Settings.Guard.windowSeconds), expected)
	local longEvent = false
	if level == 0 then
		local longDistance, longSeconds = totals(state.longSamples)
		if
			longSeconds >= Settings.Guard.longWindowSeconds * 0.8
			and MovementGuard.isViolation(longDistance, longSeconds, expected, Settings.Guard.longTolerance, expected)
		then
			level = 1
			longEvent = true
		end
	end

	if level == 0 then
		if shortSeconds >= Settings.Guard.windowSeconds * 0.9 then
			state.verified = root.CFrame -- une fenêtre complète sans dépassement : cette position est valide
		end
		return 0, false
	end

	-- Dépassement MODÉRÉ d'un joueur hors vol (ni voleur, ni victime, ni étourdi) : c'est presque toujours un retard réseau (rafale de
	-- paquets après un à-coup). On ne le ramène PAS en arrière (effet élastique) et il ne compte ni avertissement ni violation : un
	-- vrai téléport (saut net, niveau 2) est toujours puni, et un voleur est « enforced », donc toujours jugé. Un achat est de toute
	-- façon borné par la distance mesurée par le serveur (ConveyorService).
	if level == 1 and not enforced[player] then
		state.samples = {}
		if longEvent then
			state.longSamples = {}
		end
		return 1, false
	end

	-- Dépassement. Un saut net est toujours une violation ; un modéré ne l'est qu'au deuxième avertissement en 10 s. Dans tous les
	-- cas le joueur est ramené à la référence serveur : une position obtenue par un saut non validé n'est jamais adoptée.
	local isViolationNow = level == 2 or recordStrike(player, now)
	if longEvent then
		state.longSamples = {}
	end
	snapBack(character, root, state, now)
	if isViolationNow then
		lastViolations[player] = now
		strikes[player] = {}
		-- Les écouteurs sont TOUJOURS appelés (celui du vol filtre lui-même : il n'agit que sur un voleur en maintien ou en port).
		-- Les conditionner à `enforced`, recalculé toutes les 0,25 s, ratait un voleur dont le port avait moins de 0,25 s.
		for _, callback in listeners do
			local ok, err = pcall(callback, player, level == 2)
			if not ok then
				warn(`[MovementGuard] écouteur échoué : {err}`)
			end
		end
	end
	return level, false
end

-- Échantillonne le joueur TOUT DE SUITE et rend true si sa position est digne de confiance : aucun dépassement à cet instant,
-- aucune violation récente, et une référence serveur à comparer.
-- `lenient` : tolère un simple dépassement modéré (retard réseau) ; un saut net ou une violation récente restent refusés.
function MovementGuard.checkNow(player: Player, lenient: boolean?): boolean
	local ok, level, created = pcall(sample, player)
	if not ok then
		warn(`[MovementGuard] échantillon immédiat échoué pour {player.Name} : {level}`)
		return false
	end
	local maxLevel = if lenient == true then 1 else 0
	return level <= maxLevel
		and not created
		and not MovementGuard.recentViolation(player, Settings.Guard.suspiciousSeconds)
end

local function step()
	-- Joueurs surveillés de près : ceux du vol, plus tout joueur étourdi.
	local watched: { [Player]: boolean } = {}
	if provider ~= nil then
		for _, player in provider() do
			watched[player] = true
		end
	end
	for _, player in Players:GetPlayers() do
		if MovementService.isStunned(player) then
			watched[player] = true
		end
	end
	enforced = watched
	for _, player in Players:GetPlayers() do
		local ok, err = pcall(sample, player)
		if not ok then
			warn(`[MovementGuard] contrôle échoué pour {player.Name} : {err}`)
		end
	end
end

function MovementGuard.start()
	if started then
		return
	end
	started = true
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < Settings.Guard.stepInterval then
			return
		end
		elapsed = 0
		step()
	end)

	-- Nouveau personnage : la référence est SA POSITION D'APPARITION posée par le serveur, relevée tout de suite, avant que le
	-- client ait pu bouger. On ne prend jamais le premier échantillon régulier, qui viendrait du client.
	local function watchCharacters(player: Player)
		local function onCharacter(character: Model)
			local root = character:FindFirstChild("HumanoidRootPart")
			if root ~= nil and root:IsA("BasePart") and isFinite(root.Position) then
				states[player] = newState(root.CFrame, os.clock())
			else
				states[player] = nil
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character ~= nil then
			onCharacter(player.Character)
		end
	end
	for _, player in Players:GetPlayers() do
		watchCharacters(player)
	end
	Players.PlayerAdded:Connect(watchCharacters)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		strikes[player] = nil
		graceRejects[player] = nil
		lastViolations[player] = nil
		enforced[player] = nil
	end)
end

return MovementGuard
