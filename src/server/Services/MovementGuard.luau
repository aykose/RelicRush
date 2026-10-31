--!strict

-- Garde de mouvement (anti-téléport et anti-vitesse), UNIQUEMENT pour les joueurs concernés par un vol : un fournisseur
-- (StealService) lui donne la liste des joueurs à surveiller (voleurs en maintien ou en port, victimes pendant un port) et
-- il surveille aussi tout joueur étourdi. Les autres ne sont jamais mesurés : aucun risque de faux positif en jeu normal.
--
-- Pourquoi : le personnage appartient au réseau de son client, donc sa position et son WalkSpeed sont des données client.
-- Le serveur mesure la vitesse HORIZONTALE réellement parcourue par fenêtres d'une seconde (le vertical est ignoré :
-- chutes et sauts), la compare à la vitesse que LE SERVEUR attend (MovementService), et réimpose WalkSpeed et saut à
-- chaque contrôle. Une violation ramène le joueur à sa dernière position valide et prévient les écouteurs (le vol est
-- annulé). Un joueur étourdi qui dérive est ramené à son point d'impact.
--
-- Une téléportation légitime faite par le serveur (bouton Maison, assignation du musée) doit appeler noteTeleport.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local MovementService = require(script.Parent.MovementService)

type State = {
	lastPosition: Vector3,
	windowStart: CFrame, -- dernière position jugée valide
	windowDistance: number,
	windowTime: number,
	stunAnchor: CFrame?,
	lastViolation: number, -- os.clock()
}

local MovementGuard = {}

local states: { [Player]: State } = {}
local lastViolations: { [Player]: number } = {} -- survit à l'arrêt de la surveillance, pour recentViolation
local provider: (() -> { Player })? = nil
local listeners: { (Player) -> () } = {}
local started = false

-- Fonction pure (testable) : la distance parcourue sur la durée est-elle impossible pour cette vitesse attendue ?
-- Écrit en positif : une distance NaN fait échouer la comparaison, donc c'est une violation.
function MovementGuard.isViolation(distance: number, seconds: number, expectedSpeed: number): boolean
	local allowed = expectedSpeed * seconds * Settings.Guard.speedTolerance + Settings.Guard.slack
	return not (distance <= allowed)
end

-- Qui surveiller (en plus des joueurs étourdis). Appelé à chaque contrôle.
function MovementGuard.setProvider(callback: () -> { Player })
	provider = callback
end

-- Appelé après le retour à la dernière position valide.
function MovementGuard.onViolation(callback: (Player) -> ())
	table.insert(listeners, callback)
end

-- Le joueur a eu une violation il y a moins de `seconds` : on lui refuse vol et filet un court instant.
function MovementGuard.recentViolation(player: Player, seconds: number): boolean
	local last = lastViolations[player]
	return last ~= nil and os.clock() - last < seconds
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

-- Téléportation voulue par le serveur : on repart de la nouvelle position, sans violation.
function MovementGuard.noteTeleport(player: Player)
	local state = states[player]
	local _, root = getCharacterParts(player)
	if state ~= nil and root ~= nil then
		state.lastPosition = root.Position
		state.windowStart = root.CFrame
		state.windowDistance = 0
		state.windowTime = 0
		state.stunAnchor = nil
	end
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function process(player: Player, dt: number)
	local character, root = getCharacterParts(player)
	if character == nil or root == nil then
		states[player] = nil -- mort ou absent : on repart de zéro au retour
		return
	end

	MovementService.refresh(player) -- vitesse et saut réimposés par le serveur

	local state = states[player]
	if state == nil then
		states[player] = {
			lastPosition = root.Position,
			windowStart = root.CFrame,
			windowDistance = 0,
			windowTime = 0,
			stunAnchor = nil,
			lastViolation = -math.huge,
		}
		return
	end

	-- Étourdi : on retient le point d'impact et on y ramène le joueur s'il s'en éloigne.
	if MovementService.isStunned(player) then
		local anchor = state.stunAnchor
		if anchor == nil then
			anchor = root.CFrame
			state.stunAnchor = anchor
		end
		if horizontalDistance(root.Position, anchor.Position) > Settings.Guard.stunDrift then
			character:PivotTo(anchor)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		state.lastPosition = root.Position
		state.windowStart = root.CFrame
		state.windowDistance = 0
		state.windowTime = 0
		return
	end
	state.stunAnchor = nil

	state.windowDistance += horizontalDistance(root.Position, state.lastPosition)
	state.windowTime += dt
	state.lastPosition = root.Position

	if state.windowTime < Settings.Guard.windowSeconds then
		return
	end
	local expected = MovementService.getExpectedSpeed(player)
	if MovementGuard.isViolation(state.windowDistance, state.windowTime, expected) then
		character:PivotTo(state.windowStart) -- retour à la dernière position valide
		root.AssemblyLinearVelocity = Vector3.zero
		state.lastPosition = root.Position
		state.lastViolation = os.clock()
		lastViolations[player] = os.clock()
		for _, callback in listeners do
			local ok, err = pcall(callback, player)
			if not ok then
				warn(`[MovementGuard] écouteur échoué : {err}`)
			end
		end
	else
		state.windowStart = root.CFrame
	end
	state.windowDistance = 0
	state.windowTime = 0
end

local function step(dt: number)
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
	for player in states do
		if not watched[player] then
			states[player] = nil -- plus concerné : on arrête de le mesurer
		end
	end
	for player in watched do
		local ok, err = pcall(process, player, dt)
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
		local step_dt = elapsed
		elapsed = 0
		step(step_dt)
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		lastViolations[player] = nil
	end)
end

return MovementGuard
