--!strict

-- Règles PURES des objectifs (Config/Goals) : où en est un joueur, quel est son but. Rien n'est écrit ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Config.Goals)

export type State = {
	step: number, -- 0 = jamais commencé, #Goals.List + 1 = tout est fini
	order: number?, -- version de l'ordre de Goals.List, écrite par sanitize. Absente de newState : sinon Reconcile la donnerait aux vieilles sauvegardes
}

export type Facts = {
	restored: number, -- Gangues restaurées dans la vie du compte
	pickaxe: number, -- niveau de la pioche
	rebirths: number,
	crates: number, -- caisses ouvertes
	nightPlaced: boolean, -- a déjà posé une Gangue de nuit
}

local GoalRules = {}

GoalRules.finished = #Goals.List + 1

local ORDER = 2 -- 2 (2027-01-01) : la Gangue de nuit passe de la 5e à la 1re place

function GoalRules.newState(): State
	return { step = 0 }
end

function GoalRules.sanitize(raw: any): State
	local step = if type(raw) == "table" then raw.step else nil
	if type(step) ~= "number" or step ~= step then
		return { step = 0, order = ORDER }
	end
	if raw.order ~= ORDER and step >= 1 then
		step += 1 -- même objectif qu'avant, à sa nouvelle place : aucun cadeau en double
	end
	return { step = math.clamp(math.floor(step), 0, GoalRules.finished), order = ORDER }
end

-- Avancement d'un objectif, jamais plus que sa cible.
function GoalRules.progress(goal: Goals.Goal, facts: Facts): number
	local value = 0
	if goal.measure == "restored" then
		value = facts.restored
	elseif goal.measure == "pickaxe" then
		value = if facts.rebirths > 0 then goal.target else facts.pickaxe -- un Rebirth remet la pioche au niveau 1
	elseif goal.measure == "crates" then
		value = facts.crates
	elseif goal.measure == "night" then
		value = if facts.nightPlaced then 1 else 0
	end
	return math.clamp(value, 0, goal.target)
end

function GoalRules.isDone(goal: Goals.Goal, facts: Facts): boolean
	return GoalRules.progress(goal, facts) >= goal.target
end

-- Laissé de côté : le joueur a continué sans le faire (Goal.skipAt).
function GoalRules.isSkipped(goal: Goals.Goal, facts: Facts): boolean
	return goal.skipAt ~= nil and facts.restored >= goal.skipAt and not GoalRules.isDone(goal, facts)
end

-- Premier objectif au début : ceux qu'un ancien joueur a déjà faits sont passés SANS cadeau (sinon il recevrait tout d'un coup).
function GoalRules.firstOpen(facts: Facts): number
	for index, goal in Goals.List do
		if not GoalRules.isDone(goal, facts) and not GoalRules.isSkipped(goal, facts) then
			return index
		end
	end
	return GoalRules.finished
end

return GoalRules
