--!strict

-- Règles PURES de l'event du Nouvel An (Config/NewYear). `now` = heure UTC en secondes (EventClock.now).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)

local NewYearRules = {}

export type State = {
	points: number,
	claimed: number, -- paliers pris, dans l'ordre
	step: number, -- mesure : dernière étape de l'entonnoir NewYear envoyée
}

function NewYearRules.newState(): State
	return { points = 0, claimed = 0, step = 0 }
end

local function whole(value: any, limit: number): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, limit)
end

function NewYearRules.maxPoints(): number
	return NewYear.Tiers[#NewYear.Tiers].points
end

function NewYearRules.sanitize(raw: any): State
	if type(raw) ~= "table" then
		return NewYearRules.newState()
	end
	return {
		points = whole(raw.points, NewYearRules.maxPoints()),
		claimed = whole(raw.claimed, #NewYear.Tiers),
		step = whole(raw.step, 100),
	}
end

-- « before » | « on » | « grace » (on prend encore ses paliers) | « over »
function NewYearRules.phase(now: number): string
	if now < NewYear.startsAt then
		return "before"
	elseif now < NewYear.endsAt then
		return "on"
	elseif now < NewYear.endsAt + NewYear.graceSeconds then
		return "grace"
	end
	return "over"
end

function NewYearRules.isOn(now: number): boolean
	return NewYearRules.phase(now) == "on"
end

-- Décor de l'event (ciel ouvert, neige, feux d'artifice) : pendant l'event, mais aussi du compte à rebours à la fin du premier film,
-- quand rien n'est encore débloqué.
function NewYearRules.skyOn(now: number): boolean
	return NewYearRules.isOn(now)
		or NewYearRules.showAt(now) ~= nil
		or NewYearRules.nextShow(now, NewYear.countdownSeconds) ~= nil
end

-- BOOSTS --------------------------------------------------------------------------------------------------------------------------
function NewYearRules.incomeMultiplier(now: number): number
	return if NewYearRules.isOn(now) then NewYear.incomeMultiplier else 1
end

function NewYearRules.luckMultiplier(now: number): number
	return if NewYearRules.isOn(now) then NewYear.luckMultiplier else 1
end

-- (par ami, plafond), nil hors de l'event : les réglages habituels s'appliquent.
function NewYearRules.friendBonus(now: number): (number?, number?)
	if NewYearRules.isOn(now) then
		return NewYear.friendBonusPerFriend, NewYear.friendBonusMax
	end
	return nil, nil
end

-- Horloge de Minuit gagnée : bonus permanent, même après l'event.
function NewYearRules.clockMultiplier(state: State): number
	return if state.claimed >= #NewYear.Tiers then 1 + NewYear.clockBonus else 1
end

-- POINTS --------------------------------------------------------------------------------------------------------------------------
-- Rend true si des points ont été ajoutés.
function NewYearRules.addPoints(state: State, source: string, now: number): boolean
	local amount = NewYear.Points[source]
	if amount == nil or not NewYearRules.isOn(now) then
		return false
	end
	local before = state.points
	state.points = math.min(before + amount, NewYearRules.maxPoints())
	return state.points > before
end

-- Paliers atteints (pris ou non).
function NewYearRules.reached(points: number): number
	local count = 0
	for index, tier in NewYear.Tiers do
		if points >= tier.points then
			count = index
		end
	end
	return count
end

-- Palier à prendre maintenant (toujours dans l'ordre), nil sinon.
function NewYearRules.claimable(state: State, now: number): number?
	local phase = NewYearRules.phase(now)
	if (phase ~= "on" and phase ~= "grace") or state.claimed >= NewYearRules.reached(state.points) then
		return nil
	end
	return state.claimed + 1
end

-- MINUIT --------------------------------------------------------------------------------------------------------------------------
-- Spectacle en cours : heure de son minuit, nil sinon.
function NewYearRules.showAt(now: number): number?
	for _, at in NewYear.Shows do
		if now >= at and now < at + NewYear.showSeconds then
			return at
		end
	end
	return nil
end

-- Prochain minuit s'il tombe dans moins de `within` secondes.
function NewYearRules.nextShow(now: number, within: number): number?
	for _, at in NewYear.Shows do
		if now < at and at - now <= within then
			return at
		end
	end
	return nil
end

-- Petit panneau du Grand Hall : secondes avant le premier minuit. nil hors des 24 h d'avant, et dès que le grand compte à rebours commence.
function NewYearRules.teaserLeft(now: number): number?
	local left = math.ceil(NewYear.Shows[1] - now)
	return if left > NewYear.countdownSeconds and left <= 86400 then left else nil
end

-- Tombeaux scellés : des 10 minutes d'avant jusqu'à la fin du film.
function NewYearRules.tombsSealed(now: number): boolean
	if NewYearRules.nextShow(now, NewYear.tombSealSeconds) ~= nil then
		return true
	end
	local show = NewYearRules.showAt(now)
	return show ~= nil and now - show < NewYear.bonusDelay
end

-- Fin du bonus de minuit, quand il doit être en cours (après le film) ; nil sinon.
function NewYearRules.bonusEndsAt(now: number): number?
	local show = NewYearRules.showAt(now)
	if show == nil or now - show < NewYear.bonusDelay then
		return nil
	end
	return show + NewYear.showSeconds
end

-- Le film peut être revu dès que le premier minuit est passé.
function NewYearRules.filmSeen(now: number): boolean
	return now >= NewYear.Shows[1] + NewYear.bonusDelay and NewYearRules.isOn(now)
end

-- Secondes entre deux événements de serveur (la grande soirée va plus vite).
function NewYearRules.eventInterval(now: number, usual: number): number
	if now >= NewYear.eveningStartsAt and now < NewYear.eveningEndsAt then
		return math.min(NewYear.eveningInterval, usual)
	end
	return usual
end

return NewYearRules
