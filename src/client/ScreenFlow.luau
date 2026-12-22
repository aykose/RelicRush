--!strict
-- Ordre d'apparition des écrans (2026-12-20, demande du propriétaire : « pendant le tuto, les pop-up ne se chevauchent pas et arrivent 1 par 1 »).
-- Les règles (file, priorité, pile) sont dans shared/PopupRules, testées par Lune.
--
-- 1. ScreenFlow.show : les « moments » passent UN PAR UN (relique révélée, caisse, bon retour, cadeau du jour, retour d'achat,
--    bravo du tutoriel, astuce). Pendant un moment, la bulle du tutoriel se cache (ScreenFlow.changed), puis revient.
--    Un moment `cover` (grande carte au centre) range aussi la pile du haut hors de l'écran le temps qu'il dure.
-- 2. ScreenFlow.stack : les bandeaux du haut (bravo / astuce du tutoriel, bulle du tutoriel, événement, Nuit des Voleurs, Tombeau,
--    retour d'achat, messages) se rangent l'un sous l'autre au lieu de se recouvrir. Un élément avec l'attribut FlowFree = true
--    sort de la pile (ex. la bulle du tutoriel posée en bas pendant la Faille d'entraînement).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PopupRules = require(ReplicatedStorage.Shared.PopupRules)

local ScreenFlow = {}

-- Priorités des moments (le plus haut passe d'abord).
ScreenFlow.Priority = {
	reveal = 4, -- relique révélée, caisse
	welcome = 3, -- bon retour, cadeau du jour
	feedback = 2, -- retour d'achat ou de vol
	tutorial = 1, -- « Bien joué ! »
	hint = 0, -- astuce
}

local GAP = 0.35 -- s entre deux moments : on voit qu'ils sont distincts
local SAFETY = 30 -- s : un moment qui n'appelle jamais `done` libère quand même la file
local TOP = 8 -- px sous le haut de la zone sûre
local STACK_GAP = 6 -- px entre deux bandeaux
local OFF_SCREEN = -2000

local state = PopupRules.new()
local changedEvent = Instance.new("BindableEvent")
-- (busy: boolean, kind: string?) : un moment commence ou la file se vide.
ScreenFlow.changed = changedEvent.Event
local busy = false
local covering = false

local layout: () -> ()

local function setBusy(value: boolean, kind: string?, cover: boolean)
	busy = value
	covering = cover
	layout()
	-- Différé : un écran qui réagit (la bulle du tutoriel) peut remettre un moment dans la file sans boucler sur lui-même.
	task.defer(function()
		changedEvent:Fire(value, kind)
	end)
end

local pump: () -> ()
pump = function()
	if state.current ~= nil then
		return
	end
	local entry = PopupRules.pick(state, os.clock())
	if entry == nil then
		if busy then
			setBusy(false, nil, false)
		end
		return
	end
	local payload = entry.payload :: { open: (done: () -> ()) -> (), cover: boolean }
	setBusy(true, entry.kind, payload.cover)
	local finished = false
	local function done()
		if finished then
			return
		end
		finished = true
		PopupRules.finish(state, entry.id)
		task.delay(GAP, pump)
	end
	task.delay(SAFETY, done)
	task.spawn(payload.open, done)
end

export type Options = {
	priority: number?,
	maxWait: number?, -- s : plus vieux, le moment est oublié
	replace: boolean?, -- un moment du même genre encore en attente est remplacé
	cover: boolean?, -- grande carte au centre : la pile du haut sort de l'écran
}

-- Met un moment dans la file. `open(done)` l'affiche ; il DOIT appeler `done()` quand il se ferme (sinon la file attend 30 s).
function ScreenFlow.show(kind: string, open: (done: () -> ()) -> (), options: Options?)
	local o: Options = options or {}
	PopupRules.push(
		state,
		kind,
		o.priority or ScreenFlow.Priority.hint,
		os.clock(),
		o.maxWait,
		{ open = open, cover = o.cover == true },
		o.replace
	)
	pump()
end

-- Appelle `done` quand `element` se cache ou disparaît (pour une fenêtre ouverte comme moment).
function ScreenFlow.untilHidden(element: GuiObject, done: () -> ())
	local connections: { RBXScriptConnection } = {}
	local function finish()
		for _, connection in connections do
			connection:Disconnect()
		end
		done()
	end
	if not element.Visible or element.Parent == nil then
		finish()
		return
	end
	table.insert(
		connections,
		element:GetPropertyChangedSignal("Visible"):Connect(function()
			if not element.Visible then
				finish()
			end
		end)
	)
	table.insert(connections, element.Destroying:Connect(finish))
end

function ScreenFlow.isBusy(): boolean
	return busy
end

-- PILE DU HAUT ------------------------------------------------------------------------------------------------------------------

type Stacked = { element: GuiObject, order: number, gui: ScreenGui }
local PHONE_WIDTH = 900 -- écran plus étroit que cela : téléphone en paysage
local PHONE_SHIFT = -36
local stacked: { Stacked } = {}
local scheduled = false

local function onScreen(item: Stacked): boolean
	return item.gui.Enabled and item.element.Visible and item.element.Parent ~= nil
end

layout = function()
	local heights = {}
	local top = 0
	for index, item in stacked do
		local free = item.element:GetAttribute("FlowFree") == true
		heights[index] = if not free and onScreen(item) then item.element.AbsoluteSize.Y else 0
		top = math.max(top, item.gui.AbsolutePosition.Y) -- haut commun (les ScreenGui n'ont pas tous le même retrait)
	end
	local positions = PopupRules.stack(heights, top + TOP, STACK_GAP)
	for index, item in stacked do
		if item.element:GetAttribute("FlowFree") ~= true then
			local y = if covering then OFF_SCREEN else positions[index] - item.gui.AbsolutePosition.Y
			-- Téléphone : la pile glisse à gauche, sinon elle passe sur la ligne « Objectif » de la colonne de droite.
			local shift = if item.gui.AbsoluteSize.X < PHONE_WIDTH then PHONE_SHIFT else 0
			local target = UDim2.new(0.5, shift, 0, y)
			if item.element.Position ~= target then
				item.element.Position = target
			end
		end
	end
end

local function schedule()
	if scheduled then
		return
	end
	scheduled = true
	task.defer(function()
		scheduled = false
		layout()
	end)
end

-- Range `element` dans la pile du haut (centré, sous les éléments d'ordre plus petit).
-- Ordres : 0 bravo / astuce du tutoriel, 1 bulle du tutoriel, 2 événement, 3 Nuit des Voleurs, 4 Tombeau, 5 retour d'achat, 6 messages.
function ScreenFlow.stack(element: GuiObject, order: number)
	local gui = element:FindFirstAncestorOfClass("ScreenGui")
	assert(gui ~= nil, "ScreenFlow.stack : l'élément doit être dans un ScreenGui")
	element.AnchorPoint = Vector2.new(0.5, 0)
	table.insert(stacked, { element = element, order = order, gui = gui })
	table.sort(stacked, function(a, b)
		return a.order < b.order
	end)
	element:GetPropertyChangedSignal("Visible"):Connect(schedule)
	element:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	element:GetAttributeChangedSignal("FlowFree"):Connect(schedule)
	gui:GetPropertyChangedSignal("Enabled"):Connect(schedule)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	element.Destroying:Once(function()
		for index, item in stacked do
			if item.element == element then
				table.remove(stacked, index)
				break
			end
		end
		schedule()
	end)
	schedule()
end

return ScreenFlow
