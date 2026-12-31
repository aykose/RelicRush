--!strict

-- Partie « Gouffre » de la sauvegarde (refonte 2026-12-19) : forme, nettoyage au chargement et transitions d'une Gangue.
-- Pur (aucun accès au jeu) : DataService appelle sanitize, PitService appelle les transitions ; tout se teste hors Studio.
--
-- Cycle de vie d'une Gangue : "bag" (dans le sac, trouvée dans le Gouffre) -> "queued" (déposée au musée, attend une table)
-- -> "restoring" (sur une table, avec heure de début et durée figée) -> "ready" (restaurée, attend une vitrine libre).
-- Une Gangue n'est JAMAIS supprimée sauf quand elle devient une relique du musée (MuseumService.addRelic a réussi).
-- Sa rareté, sa relique et sa mutation sont décidées À LA DÉCOUVERTE par le serveur : ni quitter ni recharger ne les change.
-- Ces champs ne sont JAMAIS envoyés au client avant la fin de la restauration (il ne voit que la taille).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Restore = require(ReplicatedStorage.Shared.Config.Restore)
local Tools = require(ReplicatedStorage.Shared.Config.Tools)

export type Gangue = {
	item: string,
	mutation: string?,
	rarity: string,
	size: string,
	state: string, -- "bag" | "queued" | "restoring" | "ready"
	foundAt: number,
	order: number, -- ordre d'arrivée (file de restauration stable)
	table: number?, -- table de restauration (état "restoring")
	startedAt: number?,
	duration: number?,
	opened: boolean?, -- première Gangue du compte : déjà ouverte sur place, sa relique attend seulement d'être exposée au musée
	paid: boolean?, -- sortie d'une dynamite payée : la relique sera marquée « payée » (échange bloqué si PolicyService l'interdit)
}

export type Referral = {
	by: number, -- UserId du parrain lu à la première arrivée (0 = aucun)
	rewarded: boolean, -- la récompense de parrainage a été versée (une seule fois dans la vie du compte)
	day: number, -- jour UTC du compteur de récompenses données en tant que parrain
	count: number,
}

export type PitState = {
	pickaxe: number,
	backpack: number,
	tables: number,
	speed: number,
	gangues: { [string]: Gangue },
	nextOrder: number,
	restored: number, -- Gangues restaurées dans la vie du compte (la première est rapide : tutoriel)
	blocks: number, -- blocs cassés dans la vie du compte (quêtes, Clubs)
	dynamite: number, -- dynamites achetées en Robux, pas encore utilisées
	wing: string?, -- Aile choisie pour les reliques des Gangues (WingRules.lootWing) ; nil = la meilleure débloquée
	wingChangedAt: number, -- dernier changement d'Aile (os.time), 0 = jamais : un changement par heure (Pit.WingChoice)
	referral: Referral,
}

local PitData = {}

local STATES = { bag = true, queued = true, restoring = true, ready = true }
local MAX_GANGUES = 500 -- garde-fou : au-delà, la sauvegarde est suspecte (on ne supprime rien, on refuse d'en ajouter)

function PitData.newState(): PitState
	return {
		pickaxe = 1,
		backpack = 1,
		tables = Restore.Tables.startCount,
		speed = 1,
		gangues = {},
		nextOrder = 1,
		restored = 0,
		blocks = 0,
		dynamite = 0,
		wing = nil,
		wingChangedAt = 0,
		referral = { by = 0, rewarded = false, day = 0, count = 0 },
	}
end

local function wholeNumber(value: any, default: number, min: number, max: number): number
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return math.clamp(math.floor(value), min, max)
end

-- Nettoie une valeur chargée (ou absente) : rend toujours un état valide. Une Gangue mal formée n'est pas jetée si son item est lisible :
-- elle revient dans la file de restauration (sa durée sera recalculée).
function PitData.sanitize(raw: any): PitState
	local clean = PitData.newState()
	if type(raw) ~= "table" then
		return clean
	end
	clean.pickaxe = wholeNumber(raw.pickaxe, 1, 1, #Tools.Pickaxes)
	clean.backpack = wholeNumber(raw.backpack, 1, 1, #Tools.Backpacks)
	clean.tables =
		wholeNumber(raw.tables, Restore.Tables.startCount, Restore.Tables.startCount, Restore.Tables.maxCount)
	clean.speed = wholeNumber(raw.speed, 1, 1, #Restore.SpeedLevels)
	clean.restored = wholeNumber(raw.restored, 0, 0, 2 ^ 53)
	clean.blocks = wholeNumber(raw.blocks, 0, 0, 2 ^ 53)
	clean.dynamite = wholeNumber(raw.dynamite, 0, 0, 1000)
	clean.wing = if type(raw.wing) == "string" and #raw.wing <= 32 then raw.wing else nil
	clean.wingChangedAt = wholeNumber(raw.wingChangedAt, 0, 0, 2 ^ 53)
	local referral: any = if type(raw.referral) == "table" then raw.referral else {}
	clean.referral = {
		by = wholeNumber(referral.by, 0, 0, 2 ^ 53),
		rewarded = referral.rewarded == true,
		day = wholeNumber(referral.day, 0, 0, 2 ^ 31),
		count = wholeNumber(referral.count, 0, 0, 1000),
	}
	local maxOrder = 0
	if type(raw.gangues) == "table" then
		for id, g in raw.gangues do
			if
				type(id) == "string"
				and type(g) == "table"
				and type(g.item) == "string"
				and type(g.rarity) == "string"
			then
				local state = if STATES[g.state] then g.state else "queued"
				local order = wholeNumber(g.order, 0, 0, 2 ^ 53)
				maxOrder = math.max(maxOrder, order)
				local gangue: Gangue = {
					item = g.item,
					mutation = if type(g.mutation) == "string" then g.mutation else nil,
					rarity = g.rarity,
					size = if type(g.size) == "string" then g.size else "small",
					state = state,
					foundAt = wholeNumber(g.foundAt, 0, 0, 2 ^ 53),
					order = order,
					table = nil,
					startedAt = nil,
					duration = nil,
					paid = if g.paid == true then true else nil,
					opened = if g.opened == true then true else nil,
				}
				if state == "restoring" then
					local tableIndex = wholeNumber(g.table, 0, 0, 1000) -- pas de plafond silencieux : une table inexistante renvoie dans la file
					local startedAt = wholeNumber(g.startedAt, -1, -1, 2 ^ 53)
					local duration = wholeNumber(g.duration, -1, -1, 86400)
					if tableIndex >= 1 and tableIndex <= clean.tables and startedAt >= 0 and duration >= 1 then
						gangue.table, gangue.startedAt, gangue.duration = tableIndex, startedAt, duration
					else
						gangue.state = "queued"
					end
				end
				clean.gangues[id] = gangue
			end
		end
	end
	-- Deux Gangues sur la même table (sauvegarde abîmée) : la plus ancienne garde la table, l'autre retourne dans la file.
	local used: { [number]: string } = {}
	for id, g in clean.gangues do
		if g.state == "restoring" and g.table ~= nil then
			local other = used[g.table]
			if other ~= nil then
				local loser = if clean.gangues[other].order <= g.order then id else other
				local lost = clean.gangues[loser]
				lost.state, lost.table, lost.startedAt, lost.duration = "queued", nil, nil, nil
				if loser == other then
					used[g.table] = id
				end
			else
				used[g.table] = id
			end
		end
	end
	clean.nextOrder = math.max(wholeNumber(raw.nextOrder, 1, 1, 2 ^ 53), maxOrder + 1)
	return clean
end

function PitData.count(state: PitState, which: string): number
	local n = 0
	for _, g in state.gangues do
		if g.state == which then
			n += 1
		end
	end
	return n
end

function PitData.total(state: PitState): number
	local n = 0
	for _ in state.gangues do
		n += 1
	end
	return n
end

-- Place pour `count` Gangues de plus sous le garde-fou de la sauvegarde ?
function PitData.hasRoom(state: PitState, count: number): boolean
	return PitData.total(state) + count <= MAX_GANGUES
end

-- Met une Gangue trouvée dans le sac. Rend false si le sac est plein (la Gangue reste dans le bloc : le serveur ne la tire même pas)
-- ou si la sauvegarde a atteint le garde-fou.
function PitData.addToBag(state: PitState, id: string, gangue: Gangue, capacity: number): boolean
	if PitData.count(state, "bag") >= capacity or PitData.total(state) >= MAX_GANGUES or state.gangues[id] ~= nil then
		return false
	end
	gangue.state = "bag"
	gangue.order = state.nextOrder
	state.nextOrder += 1
	state.gangues[id] = gangue
	return true
end

-- Gangue OFFERTE (Rebirth, Tombeau, dynamite) : dans le sac même plein, pour que le joueur la raffine lui-même (2026-12-28 : posée dans
-- l'Atelier, elle s'ouvrait toute seule derrière l'écran de Rebirth). Jamais perdue ; creuser attend que le sac repasse sous sa capacité.
function PitData.addGift(state: PitState, id: string, gangue: Gangue): boolean
	if PitData.total(state) >= MAX_GANGUES or state.gangues[id] ~= nil then
		return false
	end
	gangue.state = "bag"
	gangue.order = state.nextOrder
	state.nextOrder += 1
	state.gangues[id] = gangue
	return true
end

-- Dépôt au musée : tout le sac passe dans la file. Rend le nombre de Gangues déposées. Une Gangue déjà ouverte n'a rien à restaurer : prête.
function PitData.deposit(state: PitState): number
	local n = 0
	for _, g in state.gangues do
		if g.state == "bag" then
			g.state = if g.opened then "ready" else "queued"
			n += 1
		end
	end
	return n
end

-- Relique déjà ouverte qui attend dans le sac (le joueur la porte jusqu'à son musée), ou nil.
function PitData.carried(state: PitState): Gangue?
	for _, g in state.gangues do
		if g.state == "bag" and g.opened then
			return g
		end
	end
	return nil
end

-- Pose les Gangues de la file (les plus anciennes d'abord) sur les tables libres. `durationOf(gangue, isFirst)` donne la durée figée.
-- Rend les identifiants mis en restauration.
function PitData.startJobs(state: PitState, now: number, durationOf: (Gangue, boolean) -> number): { string }
	local busy: { [number]: boolean } = {}
	local anyBusy = false
	local queue: { { id: string, g: Gangue } } = {}
	for id, g in state.gangues do
		if g.state == "restoring" and g.table ~= nil then
			busy[g.table] = true
			anyBusy = true
		elseif g.state == "queued" then
			table.insert(queue, { id = id, g = g })
		end
	end
	table.sort(queue, function(a: { id: string, g: Gangue }, b: { id: string, g: Gangue }): boolean
		return a.g.order < b.g.order
	end)
	local started: { string } = {}
	local cursor = 1
	for tableIndex = 1, state.tables do
		if not busy[tableIndex] and queue[cursor] ~= nil then
			local entry = queue[cursor]
			cursor += 1
			local first = state.restored == 0 and not anyBusy and #started == 0 and PitData.count(state, "ready") == 0
			entry.g.state = "restoring"
			entry.g.table = tableIndex
			entry.g.startedAt = now
			entry.g.duration = durationOf(entry.g, first)
			table.insert(started, entry.id)
		end
	end
	return started
end

-- Passe en "ready" les restaurations terminées. Rend leurs identifiants (dans l'ordre d'arrivée).
function PitData.finishJobs(state: PitState, now: number): { string }
	local done: { { id: string, order: number } } = {}
	for id, g in state.gangues do
		if g.state == "restoring" and g.startedAt ~= nil and g.duration ~= nil and now >= g.startedAt + g.duration then
			g.state = "ready"
			g.table, g.startedAt, g.duration = nil, nil, nil
			table.insert(done, { id = id, order = g.order })
		end
	end
	table.sort(done, function(a: { id: string, order: number }, b: { id: string, order: number }): boolean
		return a.order < b.order
	end)
	local ids: { string } = {}
	for _, entry in done do
		table.insert(ids, entry.id)
	end
	return ids
end

-- Termine tout de suite une restauration (produit « Restauration instantanée », versé par MonetizationService).
function PitData.finishNow(state: PitState, id: string): boolean
	local g = state.gangues[id]
	if g == nil or g.state ~= "restoring" then
		return false
	end
	g.state = "ready"
	g.table, g.startedAt, g.duration = nil, nil, nil
	return true
end

-- Une Gangue « ready » est devenue une relique du musée : on la retire (seul endroit où une Gangue disparaît).
function PitData.consume(state: PitState, id: string): Gangue?
	local g = state.gangues[id]
	if g == nil or g.state ~= "ready" then
		return nil
	end
	state.gangues[id] = nil
	state.restored += 1
	return g
end

export type PublicGangue = {
	id: string,
	size: string,
	state: string,
	table: number?,
	startedAt: number?,
	duration: number?,
}

-- Tailles de Gangue, de la plus petite à la plus grosse (Config/Pit.GangueSizeByRarity) : l'ordre d'affichage du contenu du sac.
PitData.Sizes = { "small", "medium", "large", "huge" }

-- Contenu du sac par taille (2026-12-22 : « voir ce qu'il y a dans le sac, combien de petites, moyennes... »). `list` : la vue publique
-- (seule la taille y est, la rareté reste secrète), `which` : l'état compté ("bag" pour le sac). Taille inconnue : ignorée.
function PitData.sizeCounts(list: { PublicGangue }, which: string): { [string]: number }
	local counts: { [string]: number } = {}
	for _, size in PitData.Sizes do
		counts[size] = 0
	end
	for _, g in list do
		if g.state == which and counts[g.size] ~= nil then
			counts[g.size] += 1
		end
	end
	return counts
end

-- Vue envoyée au client : AUCUNE rareté, relique ou mutation avant la fin de la restauration.
function PitData.publicView(state: PitState): { PublicGangue }
	local out: { PublicGangue } = {}
	for id, g in state.gangues do
		table.insert(out, {
			id = id,
			size = g.size,
			state = g.state,
			table = g.table,
			startedAt = g.startedAt,
			duration = g.duration,
		})
	end
	table.sort(out, function(a: PublicGangue, b: PublicGangue): boolean
		return a.id < b.id
	end)
	return out
end

return PitData
