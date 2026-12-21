--!strict

-- Règles PURES des cadeaux de jeu (Config/PlayGifts), partagées serveur / client. N'écrivent que dans la table `state` passée (data.playGifts).
-- Le serveur est la seule autorité : il ajoute le temps joué et décide des réclamations ; le client affiche. Les cadeaux se prennent DANS L'ORDRE.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local PlayGifts = require(ReplicatedStorage.Shared.Config.PlayGifts)

local PlayGiftRules = {}

export type State = {
	day: number, -- jour UTC de ce compte (DailyRules.dayNumber)
	seconds: number, -- secondes jouées ce jour-là (jamais plus que le dernier palier)
	claimed: number, -- cadeaux déjà pris ce jour-là (0 à #Steps)
}

function PlayGiftRules.newState(): State
	return { day = 0, seconds = 0, claimed = 0 }
end

-- Secondes de jeu qu'il faut pour le cadeau `index`.
function PlayGiftRules.stepSeconds(index: number): number?
	local step = PlayGifts.Steps[index]
	return if step ~= nil then step.minutes * 60 else nil
end

local function lastSeconds(): number
	return PlayGiftRules.stepSeconds(#PlayGifts.Steps) or 0
end

-- Nouveau jour UTC : l'échelle repart de zéro. Rend true si l'état a changé.
function PlayGiftRules.refresh(state: State, now: number): boolean
	local today = DailyRules.dayNumber(now)
	if state.day ~= today then
		state.day = today
		state.seconds = 0
		state.claimed = 0
		return true
	end
	return false
end

-- Ajoute du temps de jeu (borné à maxTickSeconds par appel, jamais négatif, jamais au-delà du dernier palier).
function PlayGiftRules.addTime(state: State, seconds: number, now: number)
	PlayGiftRules.refresh(state, now)
	if seconds ~= seconds then
		return -- NaN
	end
	local added = math.clamp(seconds, 0, PlayGifts.maxTickSeconds)
	state.seconds = math.min(state.seconds + added, lastSeconds())
end

-- Index du cadeau à prendre maintenant (le suivant dans l'ordre, si son temps est atteint), sinon nil.
function PlayGiftRules.readyIndex(state: State): number?
	local index = state.claimed + 1
	local needed = PlayGiftRules.stepSeconds(index)
	if needed ~= nil and state.seconds >= needed then
		return index
	end
	return nil
end

-- Secondes de jeu avant le prochain cadeau : 0 s'il est prêt, nil si tous sont pris aujourd'hui.
function PlayGiftRules.secondsToNext(state: State): number?
	local needed = PlayGiftRules.stepSeconds(state.claimed + 1)
	if needed == nil then
		return nil
	end
	return math.max(0, needed - state.seconds)
end

-- Note le cadeau suivant comme pris (le serveur l'appelle juste après l'avoir versé, sans yield entre les deux).
function PlayGiftRules.markClaimed(state: State)
	state.claimed = math.min(state.claimed + 1, #PlayGifts.Steps)
end

-- État propre à partir d'une sauvegarde quelconque (jour jamais dans le futur, nombres bornés).
function PlayGiftRules.sanitize(raw: any, now: number): State
	local state = PlayGiftRules.newState()
	if type(raw) == "table" then
		local function clean(value: any, maxValue: number): number
			if type(value) ~= "number" or value ~= value then
				return 0
			end
			return math.clamp(math.floor(value), 0, maxValue)
		end
		state.day = math.min(clean(raw.day, math.huge), DailyRules.dayNumber(now))
		state.seconds = clean(raw.seconds, lastSeconds())
		state.claimed = clean(raw.claimed, #PlayGifts.Steps)
	end
	PlayGiftRules.refresh(state, now)
	return state
end

return PlayGiftRules
