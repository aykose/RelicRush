--!strict

-- Vitesse de marche et saut : UNE seule source de vérité. Chaque effet (port d'une relique, étourdissement du filet, pass de
-- vitesse, potion...) pose un multiplicateur nommé ; la vitesse est toujours recalculée depuis la vitesse de base du jeu.
-- On ne mémorise jamais une vitesse absolue : un effet qui se termine ne peut donc pas écraser un autre, et un personnage
-- qui réapparaît retrouve les effets encore actifs. L'étourdissement coupe aussi le saut.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local MovementService = {}

local factors: { [Player]: { [string]: number } } = {}
local stunEnds: { [Player]: number } = {} -- os.clock() de fin de l'étourdissement le plus long en cours
local stunAnchoredRoot: { [Player]: BasePart } = {} -- la racine que CE service a ancrée (pour la libérer à la fin)

-- Fonction pure (testable) : vitesse de base multipliée par tous les facteurs. Un facteur invalide compte pour 1.
function MovementService.computeSpeed(base: number, active: { [string]: number }): number
	local speed = base
	-- Le bonus de vitesse payant ne sert JAMAIS à fuir avec une relique volée : il est ignoré pendant le port.
	local carrying = active.carry ~= nil or active.tutorialCarry ~= nil
	for source, factor in active do
		if source == "pass" and carrying then
			continue
		end
		if factor == factor and factor >= 0 then
			speed *= factor
		end
	end
	return speed
end

-- Vitesse de marche que le serveur ATTEND de ce joueur (base x effets actifs), quelle que soit la valeur que son client
-- a pu écrire dans WalkSpeed.
function MovementService.getExpectedSpeed(player: Player): number
	return MovementService.computeSpeed(StarterPlayer.CharacterWalkSpeed, factors[player] or {})
end

function MovementService.isStunned(player: Player): boolean
	local active = factors[player]
	-- Un joueur KO en expédition est traité comme un étourdi : immobile, sans saut, racine ancrée par le serveur.
	return active ~= nil and (active.stun ~= nil or active.downed ~= nil)
end

local function apply(player: Player)
	local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end
	-- Réécrit seulement ce qui diffère (appelé toutes les 0,25 s pour chaque joueur par le garde de mouvement).
	local speed = MovementService.computeSpeed(StarterPlayer.CharacterWalkSpeed, factors[player] or {})
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	-- Étourdi : plus de saut non plus (sinon on pourrait le franchir en sautant sur place).
	local stunned = MovementService.isStunned(player)
	local jumpPower = if stunned then 0 else StarterPlayer.CharacterJumpPower
	local jumpHeight = if stunned then 0 else StarterPlayer.CharacterJumpHeight
	if humanoid.JumpPower ~= jumpPower then
		humanoid.JumpPower = jumpPower
	end
	if humanoid.JumpHeight ~= jumpHeight then
		humanoid.JumpHeight = jumpHeight
	end
	-- Étourdi : racine ANCRÉE par le serveur. Une pièce ancrée n'a plus de propriétaire réseau : le client ne peut plus la
	-- déplacer, même s'il ignore la correction de position.
	-- On n'agit qu'aux TRANSITIONS (ancrage au début, libération à la fin, ou nouvelle racine après un respawn) : un autre
	-- système qui ancrerait un joueur ne serait pas désancré à chaque contrôle.
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	local anchoredRoot = stunAnchoredRoot[player]
	if stunned then
		if root ~= nil and root:IsA("BasePart") and anchoredRoot ~= root then
			root.Anchored = true
			stunAnchoredRoot[player] = root
		end
	elseif anchoredRoot ~= nil then
		if anchoredRoot.Parent ~= nil then
			anchoredRoot.Anchored = false
		end
		stunAnchoredRoot[player] = nil
	end
end

-- Réimpose vitesse et saut calculés par le serveur (contre un client qui réécrit son WalkSpeed ou son JumpPower).
function MovementService.refresh(player: Player)
	apply(player)
end

function MovementService.setMultiplier(player: Player, source: string, factor: number)
	local active = factors[player]
	if active == nil then
		active = {}
		factors[player] = active
	end
	active[source] = factor
	apply(player)
end

function MovementService.clearMultiplier(player: Player, source: string)
	local active = factors[player]
	if active ~= nil then
		active[source] = nil
	end
	apply(player)
end

-- Étourdit le joueur (immobile, sans saut) pendant `seconds`. Plusieurs étourdissements ne se raccourcissent jamais : la fin
-- retenue est la plus lointaine, le dernier minuteur à expirer lève l'effet.
function MovementService.stun(player: Player, seconds: number)
	local endsAt = math.max(stunEnds[player] or 0, os.clock() + seconds)
	stunEnds[player] = endsAt
	MovementService.setMultiplier(player, "stun", 0)
	task.delay(seconds, function()
		if player.Parent == Players and os.clock() >= (stunEnds[player] or 0) - 0.001 then
			stunEnds[player] = nil
			MovementService.clearMultiplier(player, "stun")
		end
	end)
end

function MovementService.init()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(apply, player) -- une fois le Humanoid en place
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		factors[player] = nil
		stunEnds[player] = nil
		stunAnchoredRoot[player] = nil
	end)
end

return MovementService
