--!strict

-- Vitesse de marche et saut : UNE seule source de vérité. Chaque effet (port d'une relique, étourdissement du filet, pass de
-- vitesse, potion...) pose un multiplicateur nommé ; la vitesse est toujours recalculée depuis la vitesse de base du jeu.
-- On ne mémorise jamais une vitesse absolue : un effet qui se termine ne peut donc pas écraser un autre, et un personnage
-- qui réapparaît retrouve les effets encore actifs. L'étourdissement coupe aussi le saut.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local MovementService = {}

local factors: { [Player]: { [string]: number } } = {}
local stunTokens: { [Player]: number } = {}

-- Fonction pure (testable) : vitesse de base multipliée par tous les facteurs. Un facteur invalide compte pour 1.
function MovementService.computeSpeed(base: number, active: { [string]: number }): number
	local speed = base
	for _, factor in active do
		if factor == factor and factor >= 0 then
			speed *= factor
		end
	end
	return speed
end

function MovementService.isStunned(player: Player): boolean
	local active = factors[player]
	return active ~= nil and active.stun ~= nil
end

local function apply(player: Player)
	local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end
	humanoid.WalkSpeed = MovementService.computeSpeed(StarterPlayer.CharacterWalkSpeed, factors[player] or {})
	-- Étourdi : plus de saut non plus (sinon on pourrait le franchir en sautant sur place).
	local stunned = MovementService.isStunned(player)
	humanoid.JumpPower = if stunned then 0 else StarterPlayer.CharacterJumpPower
	humanoid.JumpHeight = if stunned then 0 else StarterPlayer.CharacterJumpHeight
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

-- Étourdit le joueur (immobile, sans saut) pendant `seconds`. Un nouvel étourdissement remplace le précédent.
function MovementService.stun(player: Player, seconds: number)
	local token = (stunTokens[player] or 0) + 1
	stunTokens[player] = token
	MovementService.setMultiplier(player, "stun", 0)
	task.delay(seconds, function()
		if stunTokens[player] == token and player.Parent == Players then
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
		stunTokens[player] = nil
	end)
end

return MovementService
