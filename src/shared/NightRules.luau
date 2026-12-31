--!strict

-- Règles PURES de la Gangue de nuit (Config/Night). L'heure est toujours celle du serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)

export type State = {
	startedAt: number, -- os.time() de la pose, 0 = socle vide
	opened: number, -- Gangues de nuit ouvertes dans la vie du compte
}

local NightRules = {}

local DURATION = Night.hours * 3600

function NightRules.newState(): State
	return { startedAt = 0, opened = 0 }
end

function NightRules.sanitize(raw: any, now: number): State
	local clean = NightRules.newState()
	if type(raw) ~= "table" then
		return clean
	end
	local function whole(value: any, max: number): number
		if type(value) ~= "number" or value ~= value then
			return 0
		end
		return math.clamp(math.floor(value), 0, max)
	end
	clean.startedAt = whole(raw.startedAt, now) -- jamais dans le futur : le socle ne peut pas rester bloqué
	clean.opened = whole(raw.opened, 1e9)
	return clean
end

-- "empty" (à poser), "sleeping" (en cours) ou "ready" (à ouvrir).
function NightRules.phase(state: State, now: number): string
	if state.startedAt <= 0 then
		return "empty"
	end
	return if now >= state.startedAt + DURATION then "ready" else "sleeping"
end

-- Heure à laquelle elle s'ouvre, 0 si le socle est vide (envoyée au client).
function NightRules.readyAt(state: State): number
	return if state.startedAt <= 0 then 0 else state.startedAt + DURATION
end

-- Rareté de la prochaine ouverture. `roll` : un nombre dans [0, 1[.
function NightRules.rarity(state: State, roll: number): string
	if state.opened == 0 then
		return Night.firstRarity
	end
	local cumulative = 0
	for _, entry in Night.Odds do
		cumulative += entry.chance
		if roll * 100 < cumulative then
			return entry.rarity
		end
	end
	return Night.Odds[1].rarity
end

-- « 9 h 42 », « 12 min » : l'affichage choisit la clé de texte.
function NightRules.timeLeft(readyAt: number, now: number): (number, number)
	local minutes = math.max(0, math.ceil((readyAt - now) / 60))
	return minutes // 60, minutes % 60
end

return NightRules
