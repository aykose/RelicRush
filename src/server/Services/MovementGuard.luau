--!strict

-- Garde de mouvement (anti-téléport et anti-vitesse). Le personnage appartient au réseau de son client : sa position et son
-- WalkSpeed sont des DONNÉES CLIENT. Le serveur mesure donc lui-même la vitesse horizontale réellement parcourue (le
-- vertical est ignoré : chutes et sauts) et la compare à la vitesse que LE SERVEUR attend (MovementService).
--
-- Deux niveaux, pour TOUS les joueurs (échantillon toutes les 0,25 s) :
--   * saut net (téléport) : sur 1 s, distance >= severeFactor x la limite. Impossible en jeu normal, même avec un gros retard
--     réseau. Le joueur est ramené à sa dernière position VALIDE, quoi qu'il fasse. C'est ce qui rend fiables toutes les
--     vérifications de distance du serveur (achat sur le tapis, portée du vol, filet).
--   * dépassement modéré (vitesse truquée, ou simple retard réseau) : sur 1 s ou sur 5 s (tolérance plus serrée). Un premier
--     dépassement n'est qu'un avertissement ; le deuxième en moins de 10 s est une violation. Les joueurs concernés par un
--     vol (maintien, port, victime pendant un port, étourdi) sont ramenés et leur vol est annulé.
-- Vitesse de marche et saut sont réimposés par le serveur à chaque contrôle des joueurs surveillés.
--
-- Les autres services interrogent checkNow : il échantillonne la position tout de suite et rend false si le joueur vient de
-- commettre une violation, donc une action qui dépend de sa position (achat, vol, filet, livraison) n'est jamais jugée sur une
-- position non validée. Une téléportation voulue par le serveur (Maison, assignation du musée) doit appeler noteTeleport.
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
	verified: CFrame, -- dernière position jugée valide
	graceUntil: number,
	strikes: { number }, -- os.clock() des dépassements modérés
	stunAnchor: CFrame?,
}

local MovementGuard = {}

local states: { [Player]: State } = {}
local lastViolations: { [Player]: number } = {} -- survit à l'arrêt de la surveillance, pour recentViolation
local enforced: { [Player]: boolean } = {} -- joueurs surveillés de près (vol), recalculé à chaque pas
local provider: (() -> { Player })? = nil
local listeners: { (Player, boolean) -> () } = {}
local started = false

-- Limite de distance sur `seconds` pour cette vitesse attendue.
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

-- Appelé après le retour à la dernière position valide d'un joueur surveillé : (joueur, saut net ?).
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

local function resetTo(state: State, root: BasePart, now: number)
	state.lastPosition = root.Position
	state.lastClock = now
	state.samples = {}
	state.longSamples = {}
	state.verified = root.CFrame
	state.stunAnchor = nil
end

-- Téléportation voulue par le serveur : on repart de la nouvelle position, et on ignore un instant les paquets en retard.
function MovementGuard.noteTeleport(player: Player)
	local state = states[player]
	local _, root = getCharacterParts(player)
	if state ~= nil and root ~= nil then
		local now = os.clock()
		resetTo(state, root, now)
		state.graceUntil = now + Settings.Guard.teleportGrace
	end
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
local function recordStrike(state: State, now: number): boolean
	for index = #state.strikes, 1, -1 do
		if now - state.strikes[index] > Settings.Guard.strikeSeconds then
			table.remove(state.strikes, index)
		end
	end
	table.insert(state.strikes, now)
	return #state.strikes >= 2
end

local function violation(player: Player, character: Model, root: BasePart, state: State, severe: boolean, now: number)
	lastViolations[player] = now
	-- Saut net : ramené quoi qu'il arrive (anti-téléport pour tous). Dépassement modéré : seulement si joueur surveillé.
	if severe or enforced[player] then
		character:PivotTo(state.verified)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	resetTo(state, root, now)
	state.strikes = {}
	if enforced[player] then
		for _, callback in listeners do
			local ok, err = pcall(callback, player, severe)
			if not ok then
				warn(`[MovementGuard] écouteur échoué : {err}`)
			end
		end
	end
end

-- Mesure le déplacement d'un joueur depuis le dernier échantillon et juge. Appelé par le pas régulier ET par checkNow.
local function sample(player: Player)
	local character, root = getCharacterParts(player)
	local now = os.clock()
	if character == nil or root == nil then
		states[player] = nil -- mort ou absent : on repart de zéro au retour
		return
	end

	local state = states[player]
	if state == nil then
		states[player] = {
			lastPosition = root.Position,
			lastClock = now,
			samples = {},
			longSamples = {},
			verified = root.CFrame,
			graceUntil = 0,
			strikes = {},
			stunAnchor = nil,
		}
		return
	end
	if now < state.graceUntil then
		resetTo(state, root, now)
		return
	end

	if enforced[player] then
		MovementService.refresh(player) -- vitesse et saut réimposés par le serveur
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
		return
	end
	state.stunAnchor = nil

	local dt = now - state.lastClock
	if not (dt > 0) then
		return
	end
	local distance = horizontalDistance(root.Position, state.lastPosition)
	state.lastPosition = root.Position
	state.lastClock = now
	table.insert(state.samples, { t = now, d = distance, dt = dt })
	table.insert(state.longSamples, { t = now, d = distance, dt = dt })
	prune(state.samples, now, Settings.Guard.windowSeconds)
	prune(state.longSamples, now, Settings.Guard.longWindowSeconds)

	local expected = MovementService.getExpectedSpeed(player)
	local shortDistance, shortSeconds = totals(state.samples)
	local level = if shortSeconds >= 0.5 then MovementGuard.severity(shortDistance, shortSeconds, expected) else 0
	if distance ~= distance then
		level = 2 -- position non finie envoyée par le client
	end
	if level == 0 then
		local longDistance, longSeconds = totals(state.longSamples)
		if
			longSeconds >= Settings.Guard.longWindowSeconds * 0.8
			and MovementGuard.isViolation(longDistance, longSeconds, expected, Settings.Guard.longTolerance, expected)
		then
			level = 1
		end
	end

	if level == 0 then
		if shortSeconds >= Settings.Guard.windowSeconds * 0.9 then
			state.verified = root.CFrame -- une fenêtre complète sans dépassement : cette position est valide
		end
		return
	end
	if level == 2 or recordStrike(state, now) then
		violation(player, character, root, state, level == 2, now)
	end
end

-- Échantillonne le joueur TOUT DE SUITE et rend true si sa position est digne de confiance (aucune violation récente).
-- À appeler avant toute décision du serveur qui dépend de l'endroit où se trouve le joueur.
function MovementGuard.checkNow(player: Player): boolean
	local ok, err = pcall(sample, player)
	if not ok then
		warn(`[MovementGuard] échantillon immédiat échoué pour {player.Name} : {err}`)
		return false
	end
	return not MovementGuard.recentViolation(player, Settings.Guard.suspiciousSeconds)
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
	local function watchCharacters(player: Player)
		player.CharacterAdded:Connect(function()
			states[player] = nil -- nouveau personnage : on repart de sa position d'apparition
		end)
	end
	for _, player in Players:GetPlayers() do
		watchCharacters(player)
	end
	Players.PlayerAdded:Connect(watchCharacters)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		lastViolations[player] = nil
		enforced[player] = nil
	end)
end

return MovementGuard
