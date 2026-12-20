--!strict
-- Ordre d'apparition des écrans (2026-12-20, demande du propriétaire : pendant le tutoriel, les pop-up ne se chevauchent pas et arrivent une par une).
-- Logique pure, testée par Lune (tools/lune/tests/30_popups.spec.luau), utilisée par client/ScreenFlow.
--
-- 1. File des « moments » (relique révélée, retour d'achat, bravo du tutoriel...) : UN à la fois, le plus prioritaire d'abord, à priorité
--    égale le plus ancien. Un moment qui attend plus que `maxWait` secondes est oublié (un retour d'achat vieux de 10 s ne veut plus rien dire).
-- 2. Pile du haut : les bandeaux du haut de l'écran se rangent l'un sous l'autre ; un bandeau caché (hauteur 0) ne prend pas de place.

local PopupRules = {}

export type Entry = {
	id: number,
	kind: string,
	priority: number,
	queuedAt: number,
	maxWait: number?,
	payload: any,
}

export type State = {
	waiting: { Entry },
	current: Entry?,
	nextId: number,
}

function PopupRules.new(): State
	return { waiting = {}, current = nil, nextId = 0 }
end

-- Ajoute un moment à la file. `replace` : un moment du même genre encore en attente est retiré (seul le plus récent compte).
function PopupRules.push(
	state: State,
	kind: string,
	priority: number,
	now: number,
	maxWait: number?,
	payload: any,
	replace: boolean?
): number
	if replace then
		for index = #state.waiting, 1, -1 do
			if state.waiting[index].kind == kind then
				table.remove(state.waiting, index)
			end
		end
	end
	state.nextId += 1
	table.insert(state.waiting, {
		id = state.nextId,
		kind = kind,
		priority = priority,
		queuedAt = now,
		maxWait = maxWait,
		payload = payload,
	})
	return state.nextId
end

-- Le moment à montrer maintenant, ou nil (un moment déjà à l'écran, ou file vide). Oublie d'abord les moments trop vieux.
function PopupRules.pick(state: State, now: number): Entry?
	if state.current ~= nil then
		return nil
	end
	local kept: { Entry } = {}
	for _, entry in state.waiting do
		if entry.maxWait == nil or now - entry.queuedAt <= entry.maxWait then
			table.insert(kept, entry)
		end
	end
	state.waiting = kept
	local bestIndex: number? = nil
	for index, entry in kept do
		local best = if bestIndex ~= nil then kept[bestIndex] else nil
		if
			best == nil
			or entry.priority > best.priority
			or (entry.priority == best.priority and entry.id < best.id)
		then
			bestIndex = index
		end
	end
	if bestIndex == nil then
		return nil
	end
	local chosen = table.remove(kept, bestIndex)
	state.current = chosen
	return chosen
end

-- Fin d'un moment (affiché ou encore en attente). Vrai s'il existait.
function PopupRules.finish(state: State, id: number): boolean
	local current = state.current
	if current ~= nil and current.id == id then
		state.current = nil
		return true
	end
	for index, entry in state.waiting do
		if entry.id == id then
			table.remove(state.waiting, index)
			return true
		end
	end
	return false
end

-- Pile du haut : la position Y (haut de chaque bandeau) à partir de `top`, avec `gap` pixels entre deux bandeaux visibles.
-- `heights[i]` = 0 pour un bandeau caché : il reçoit la position courante mais ne décale pas les suivants.
function PopupRules.stack(heights: { number }, top: number, gap: number): { number }
	local positions = {}
	local y = top
	for index = 1, #heights do
		positions[index] = y
		if heights[index] > 0 then
			y += heights[index] + gap
		end
	end
	return positions
end

-- Secondes avant de pouvoir fermer un écran qu'il faut lire (bouton bloqué au début) ; 0 = on peut fermer.
function PopupRules.lockLeft(openedAt: number, now: number, lockSeconds: number): number
	return math.max(0, math.ceil(lockSeconds - (now - openedAt)))
end

return PopupRules
