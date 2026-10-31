--!strict

-- Vitesse de marche : UNE seule source de vérité. Chaque effet (port d'une relique, étourdissement du filet, pass de
-- vitesse, potion...) pose un multiplicateur nommé ; la vitesse est toujours recalculée depuis la vitesse de base du jeu.
-- On ne mémorise jamais une vitesse absolue : un effet qui se termine ne peut donc pas écraser un autre, et un personnage
-- qui réapparaît retrouve les effets encore actifs.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local MovementService = {}

local factors: { [Player]: { [string]: number } } = {}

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

local function apply(player: Player)
	local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		humanoid.WalkSpeed = MovementService.computeSpeed(StarterPlayer.CharacterWalkSpeed, factors[player] or {})
	end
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
	end)
end

return MovementService
