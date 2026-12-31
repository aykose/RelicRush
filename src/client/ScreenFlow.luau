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

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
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
local blocks = 0 -- écrans plein cadre ouverts (départ et fin de Fouille) : la file attend et la pile du haut est rangée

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
	if state.current ~= nil or blocks > 0 then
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

-- Un écran plein cadre s'ouvre TOUT DE SUITE (il ne passe pas par la file) : les autres moments attendent sa fin. Rend la fonction qui libère la file.
function ScreenFlow.block(): () -> ()
	blocks += 1
	layout()
	local released = false
	return function()
		if released then
			return
		end
		released = true
		blocks -= 1
		layout()
		pump()
	end
end

-- Un écran plein cadre est ouvert (départ ou fin de Fouille).
function ScreenFlow.isBlocked(): boolean
	return blocks > 0
end

-- Un moment qui prend le centre de l'écran (révélation, cadeau du jour...), pas un petit message du haut.
function ScreenFlow.isCovering(): boolean
	return busy and covering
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

-- RANGÉE DU HAUT (2026-12-27, demande du propriétaire : bulle du tutoriel alignée sur les pièces). Place libre entre les boutons Roblox et le
-- panneau des pièces. Rend (gauche, droite, haut) en pixels absolus, ou nil si le panneau des pièces n'est pas affiché (expédition).
local SIDE_GAP = 8
local watchedHud: GuiObject? = nil
local schedule: () -> ()
local function topRow(): (number?, number, number)
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hudGui = if playerGui ~= nil then playerGui:FindFirstChild("RelicRushHUD") else nil
	local hud = if hudGui ~= nil then hudGui:FindFirstChild("Hud") else nil
	if hudGui == nil or not hudGui:IsA("ScreenGui") or hud == nil or not hud:IsA("GuiObject") then
		return nil, 0, 0
	end
	if watchedHud ~= hud then
		watchedHud = hud
		hud:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)
		hud:GetPropertyChangedSignal("Visible"):Connect(schedule)
		hudGui:GetPropertyChangedSignal("Enabled"):Connect(schedule)
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(schedule)
	end
	if not hudGui.Enabled or not hud.Visible then
		return nil, 0, 0
	end
	return GuiService.TopbarInset.Min.X + SIDE_GAP, hud.AbsolutePosition.X - SIDE_GAP, hudGui.AbsolutePosition.Y
end

-- Téléphone : UNE seule ligne d'ambiance à la fois (2026-12-31, demande du propriétaire : écran trop chargé). La plus urgente gagne ; les messages,
-- l'objectif et la file du Tombeau (bouton « Partir ») ne sont pas concernés.
local AMBIENT: { [number]: number } = { [3] = 4, [4] = 3, [4.2] = 2, [2] = 1 } -- Nuit des Voleurs, Tombeau, Ferveur, événement
local function hiddenOnPhone(): { [number]: boolean }
	local hidden: { [number]: boolean } = {}
	local best: number? = nil
	for index, item in stacked do
		local rank = AMBIENT[item.order]
		if rank ~= nil and item.gui.AbsoluteSize.X < PHONE_WIDTH and onScreen(item) then
			if best == nil then
				best = index
			elseif rank > AMBIENT[stacked[best].order] then
				hidden[best] = true
				best = index
			else
				hidden[index] = true
			end
		end
	end
	return hidden
end

layout = function()
	local heights = {}
	local top = 0
	local widest = 0
	local hidden = hiddenOnPhone()
	for index, item in stacked do
		local free = item.element:GetAttribute("FlowFree") == true
		heights[index] = if not free and not hidden[index] and onScreen(item) then item.element.AbsoluteSize.Y else 0
		if heights[index] > 0 then
			widest = math.max(widest, item.element.AbsoluteSize.X)
		end
		top = math.max(top, item.gui.AbsolutePosition.Y) -- haut commun (les ScreenGui n'ont pas tous le même retrait)
	end
	-- Tout tient entre les boutons Roblox et les pièces : la pile monte sur leur rangée. Sinon (écran étroit) elle reste dessous.
	local left, right, rowTop = topRow()
	local inRow = left ~= nil and widest <= right - left
	if inRow then
		top = rowTop
	end
	local positions = PopupRules.stack(heights, top + TOP, STACK_GAP)
	for index, item in stacked do
		if item.element:GetAttribute("FlowFree") ~= true then
			local y = if covering
					or blocks > 0
					or hidden[index]
				then OFF_SCREEN
				else positions[index] - item.gui.AbsolutePosition.Y
			-- Téléphone : la pile glisse à gauche, sinon elle passe sur la ligne « Objectif » de la colonne de droite.
			local shift = if item.gui.AbsoluteSize.X < PHONE_WIDTH then PHONE_SHIFT else 0
			if inRow and left ~= nil then
				local half = item.element.AbsoluteSize.X / 2
				local middle = item.gui.AbsolutePosition.X + item.gui.AbsoluteSize.X / 2
				if half * 2 <= right - left then
					shift = math.round(math.clamp(middle, left + half, right - half) - middle) -- au centre exact de l'écran si la place le permet
				end
			end
			local target = UDim2.new(0.5, shift, 0, y)
			if item.element.Position ~= target then
				item.element.Position = target
			end
		end
	end
end

schedule = function()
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
-- Ordres : -1 objectif du début (GoalUI), 0 bravo / astuce du tutoriel, 1 bulle du tutoriel, 2 événement, 3 Nuit des Voleurs, 4 Tombeau, 5 retour d'achat, 6 messages.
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
