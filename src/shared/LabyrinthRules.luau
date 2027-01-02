--!strict

-- Règles PURES du labyrinthe des Fouilles : tire un vrai labyrinthe à partir d'une graine, le vérifie, calcule les positions. Aucun accès au jeu : la graine
-- arrive en argument (le SERVEUR la tire), donc tout est testable et reproductible. Aucune géométrie n'est générée ici : seulement un plan sur une grille
-- (colonne, rangée) que le serveur applique à un décor préconstruit.
--
-- Plan : une grille cols x rows ; un labyrinthe PARFAIT (parcours en profondeur aléatoire depuis la cellule de départ, sur la rangée du bas) auquel on ajoute
-- quelques passages (boucles). Le boss est la cellule la plus lointaine (un cul-de-sac) ; les salles de combat sont sur le chemin le plus court vers lui ;
-- le trésor et la salle piégée sont au fond de culs-de-sac hors de ce chemin. Si une graine donne un plan qui ne respecte pas la config (chemin trop court,
-- pas assez de culs-de-sac), on retire dans la même suite aléatoire : le résultat reste déterminé par la graine.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)

export type Room = {
	id: string,
	kind: string, -- start | hall | combat | boss | treasure | trap
	col: number,
	row: number,
	main: boolean, -- sur le chemin le plus court départ -> boss
	combatIndex: number?, -- rang parmi les salles de combat sur ce chemin (1 = la plus proche du départ) : sert à choisir la vague
	-- Salle à sa propre place (étages), voir Labyrinth.PlanRoom
	center: Vector3?,
	size: Vector3?,
	entry: Vector3?,
	pieceSpots: { Vector3 }?,
	pillars: { { number } }?,
}

export type Layout = {
	seed: number,
	rooms: { [string]: Room },
	order: { string }, -- identifiants dans l'ordre de création (rangée par rangée, stable)
	doors: { { string } }, -- passages ouverts : paires { a, b } de cellules voisines
	mainPath: { string }, -- chemin le plus court départ -> boss
	startId: string,
	bossId: string,
	roomSize: Vector3, -- géométrie de CE plan (propre à la variante : Égypte ou Classique)
	gap: number,
	pillars: { { number } },
	openRooms: boolean, -- les salles ne se referment pas pendant un combat
	pieceGates: boolean?, -- une salle ne s'ouvre qu'avec le morceau de la salle d'avant
	bossDoor: { string }?, -- plan fixe : la paire de salles que ferme le tableau (nil = toutes les portes du boss, comme en Égypte)
}

export type Obstacle = { x: number, z: number, r: number } -- cercle interdit aux ennemis (pilier)
export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number, floorY: number, obstacles: { Obstacle } }

local LabyrinthRules = {}

local function shuffled<T>(list: { T }, rng: Random): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function cellKey(col: number, row: number): string
	return col .. "," .. row
end

local function edgeKey(a: string, b: string): string
	return if a < b then a .. "|" .. b else b .. "|" .. a
end

-- Cellules voisines (haut, bas, gauche, droite) d'une cellule dans la grille.
local function gridNeighbours(col: number, row: number): { { number } }
	local list = {}
	for _, step in { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } } do
		local c, r = col + step[1], row + step[2]
		if c >= 0 and c < Labyrinth.Maze.cols and r >= 0 and r < Labyrinth.Maze.rows then
			table.insert(list, { c, r })
		end
	end
	return list
end

-- Salles reliées à `id` par une porte du plan.
function LabyrinthRules.neighbours(layout: Layout, id: string): { string }
	local list = {}
	for _, door in layout.doors do
		if door[1] == id then
			table.insert(list, door[2])
		elseif door[2] == id then
			table.insert(list, door[1])
		end
	end
	return list
end

-- Profondeur (nombre de passages) de chaque cellule joignable depuis `fromId`.
function LabyrinthRules.depths(layout: Layout, fromId: string): { [string]: number }
	local neighbours: { [string]: { string } } = {}
	for _, door in layout.doors do
		neighbours[door[1]] = neighbours[door[1]] or {}
		neighbours[door[2]] = neighbours[door[2]] or {}
		table.insert(neighbours[door[1]], door[2])
		table.insert(neighbours[door[2]], door[1])
	end
	local depth: { [string]: number } = { [fromId] = 0 }
	local queue = { fromId }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, other in neighbours[current] or {} do
			if depth[other] == nil then
				depth[other] = depth[current] + 1
				table.insert(queue, other)
			end
		end
	end
	return depth
end

-- Salles joignables depuis `fromId` en passant par les portes.
function LabyrinthRules.reachable(layout: Layout, fromId: string): { [string]: boolean }
	local seen: { [string]: boolean } = {}
	for id in LabyrinthRules.depths(layout, fromId) do
		seen[id] = true
	end
	return seen
end

-- Un essai : rend le plan et vrai s'il respecte la config (chemin assez long, assez de culs-de-sac), faux sinon.
local function build(rng: Random, seed: number, variant: Labyrinth.Variant): (Layout, boolean)
	local maze = variant.maze
	local open: { [string]: boolean } = {} -- passages ouverts : clé d'arête
	local visited: { [string]: boolean } = {}
	local startCol = rng:NextInteger(0, maze.cols - 1)

	-- Labyrinthe parfait : parcours en profondeur aléatoire (aucune boucle, toutes les cellules reliées).
	local stack = { { startCol, 0 } }
	visited[cellKey(startCol, 0)] = true
	while #stack > 0 do
		local top = stack[#stack]
		local fresh = {}
		for _, n in gridNeighbours(top[1], top[2]) do
			if not visited[cellKey(n[1], n[2])] then
				table.insert(fresh, n)
			end
		end
		if #fresh == 0 then
			table.remove(stack)
		else
			local pick = fresh[rng:NextInteger(1, #fresh)]
			open[edgeKey(cellKey(top[1], top[2]), cellKey(pick[1], pick[2]))] = true
			visited[cellKey(pick[1], pick[2])] = true
			table.insert(stack, pick)
		end
	end

	-- Quelques passages en plus : des boucles et des raccourcis.
	local closed: { { string } } = {}
	for row = 0, maze.rows - 1 do
		for col = 0, maze.cols - 1 do
			for _, n in gridNeighbours(col, row) do
				if n[1] > col or n[2] > row then
					local a, b = cellKey(col, row), cellKey(n[1], n[2])
					if not open[edgeKey(a, b)] then
						table.insert(closed, { a, b })
					end
				end
			end
		end
	end
	for index, edge in shuffled(closed, rng) do
		if index > maze.extraLoops then
			break
		end
		open[edgeKey(edge[1], edge[2])] = true
	end

	-- Cellules (rangée par rangée), identifiants stables.
	local layout: Layout = {
		seed = seed,
		rooms = {},
		order = {},
		doors = {},
		mainPath = {},
		startId = "",
		bossId = "",
		roomSize = Labyrinth.Layout.roomSize,
		gap = Labyrinth.Layout.gap,
		pillars = Labyrinth.Layout.pillars,
		openRooms = false,
		bossDoor = nil,
	}
	local idAt: { [string]: string } = {}
	for row = 0, maze.rows - 1 do
		for col = 0, maze.cols - 1 do
			local id = "R" .. (#layout.order + 1)
			idAt[cellKey(col, row)] = id
			layout.rooms[id] = { id = id, kind = "hall", col = col, row = row, main = false, combatIndex = nil }
			table.insert(layout.order, id)
		end
	end
	for _, id in layout.order do
		local room = layout.rooms[id]
		for _, n in gridNeighbours(room.col, room.row) do
			if
				(n[1] > room.col or n[2] > room.row)
				and open[edgeKey(cellKey(room.col, room.row), cellKey(n[1], n[2]))]
			then
				table.insert(layout.doors, { id, idAt[cellKey(n[1], n[2])] })
			end
		end
	end
	layout.startId = idAt[cellKey(startCol, 0)]
	layout.rooms[layout.startId].kind = "start"

	-- Boss : la cellule la plus lointaine du départ (au hasard parmi les ex æquo), qui doit être un cul-de-sac.
	local depth = LabyrinthRules.depths(layout, layout.startId)
	local deepest = -1
	local candidates: { string } = {}
	for _, id in layout.order do
		local d = depth[id] or -1
		if d > deepest then
			deepest, candidates = d, { id }
		elseif d == deepest then
			table.insert(candidates, id)
		end
	end
	layout.bossId = candidates[rng:NextInteger(1, #candidates)]
	layout.rooms[layout.bossId].kind = "boss"
	local meets = deepest + 1 >= maze.minSolutionLength and #LabyrinthRules.neighbours(layout, layout.bossId) == 1

	-- Chemin le plus court départ -> boss (en remontant les profondeurs décroissantes).
	local path = { layout.bossId }
	local current = layout.bossId
	while current ~= layout.startId do
		local previous: string? = nil
		for _, other in LabyrinthRules.neighbours(layout, current) do
			if depth[other] == depth[current] - 1 then
				previous = other
				break
			end
		end
		if previous == nil then
			meets = false
			break
		end
		table.insert(path, 1, previous)
		current = previous
	end
	layout.mainPath = path
	for _, id in path do
		layout.rooms[id].main = true
	end

	-- Salles de combat sur le chemin, aux fractions de la config (jamais sur le départ ni le boss, jamais deux sur la même cellule).
	local taken: { [number]: boolean } = {}
	for number, fraction in maze.combatPositions do
		if number > maze.combatRooms then
			break
		end
		local index = math.clamp(math.floor(fraction * (#path - 1)) + 1, 2, math.max(2, #path - 1))
		while taken[index] and index < #path - 1 do
			index += 1
		end
		if taken[index] or index >= #path then
			meets = false
		else
			taken[index] = true
			layout.rooms[path[index]].kind = "combat"
		end
	end
	local combatCount = 0
	for _, id in path do
		local room = layout.rooms[id]
		if room.kind == "combat" then
			combatCount += 1
			room.combatIndex = combatCount
		end
	end
	if combatCount ~= maze.combatRooms then
		meets = false
	end

	-- Salles cachées : au fond de culs-de-sac hors du chemin.
	local deadEnds: { string } = {}
	for _, id in layout.order do
		local room = layout.rooms[id]
		if not room.main and #LabyrinthRules.neighbours(layout, id) == 1 then
			table.insert(deadEnds, id)
		end
	end
	deadEnds = shuffled(deadEnds, rng)
	for index, kind in shuffled(variant.optional, rng) do
		if deadEnds[index] == nil then
			meets = false
			break
		end
		layout.rooms[deadEnds[index]].kind = kind
	end
	return layout, meets
end

-- Plan FIXE d'une variante (Fouille Classique) : mêmes structures que le plan tiré d'une graine, mais écrit à la main dans la config. La graine ne change rien.
local function fixedLayout(seed: number, variant: Labyrinth.Variant): Layout
	local plan = variant.plan :: Labyrinth.Plan
	local geometry = variant.geometry
	local layout: Layout = {
		seed = seed,
		rooms = {},
		order = {},
		doors = {},
		mainPath = {},
		startId = "",
		bossId = "",
		roomSize = if geometry ~= nil then geometry.roomSize else Labyrinth.Layout.roomSize,
		gap = if geometry ~= nil then geometry.gap else Labyrinth.Layout.gap,
		pillars = if geometry ~= nil then geometry.pillars else Labyrinth.Layout.pillars,
		openRooms = variant.openRooms == true,
		pieceGates = plan.pieceGates,
		bossDoor = nil,
	}
	local idAt: { [string]: string } = {}
	local sorted = table.clone(plan.rooms)
	table.sort(sorted, function(a, b)
		if a.row ~= b.row then
			return a.row < b.row
		end
		return a.col < b.col
	end)
	for _, entry in sorted do
		local id = "R" .. (#layout.order + 1)
		idAt[cellKey(entry.col, entry.row)] = id
		layout.rooms[id] = {
			id = id,
			kind = entry.kind,
			col = entry.col,
			row = entry.row,
			main = false,
			combatIndex = entry.combatIndex,
			center = entry.center,
			size = entry.size,
			entry = entry.entry,
			pieceSpots = entry.pieceSpots,
			pillars = entry.pillars,
		}
		table.insert(layout.order, id)
	end
	for _, pair in plan.doors do
		local a, b = idAt[cellKey(pair[1][1], pair[1][2])], idAt[cellKey(pair[2][1], pair[2][2])]
		if a ~= nil and b ~= nil then
			table.insert(layout.doors, { a, b })
		end
	end
	layout.startId = idAt[cellKey(plan.start[1], plan.start[2])] or ""
	layout.bossId = idAt[cellKey(plan.boss[1], plan.boss[2])] or ""
	local doorA = idAt[cellKey(plan.bossDoor[1][1], plan.bossDoor[1][2])]
	local doorB = idAt[cellKey(plan.bossDoor[2][1], plan.bossDoor[2][2])]
	if doorA ~= nil and doorB ~= nil then
		layout.bossDoor = { doorA, doorB }
	end
	-- Chemin principal : le plus court départ -> boss (flèche et carte) ; les salles qui y sont sont marquées « main ».
	local depth = LabyrinthRules.depths(layout, layout.startId)
	local bossDepth = depth[layout.bossId]
	if bossDepth ~= nil then
		local path = { layout.bossId }
		local here = layout.bossId
		for step = bossDepth - 1, 0, -1 do
			for _, other in LabyrinthRules.neighbours(layout, here) do
				if depth[other] == step then
					table.insert(path, 1, other)
					here = other
					break
				end
			end
		end
		layout.mainPath = path
		for _, id in path do
			layout.rooms[id].main = true
		end
	end
	return layout
end

function LabyrinthRules.generate(seed: number, variant: Labyrinth.Variant?): Layout
	local chosen = variant or Labyrinth.Variants.normal
	if chosen.plan ~= nil then
		return fixedLayout(seed, chosen)
	end
	local rng = Random.new(seed)
	local layout, meets = build(rng, seed, chosen)
	local attempts = 1
	while not meets and attempts < chosen.maze.maxAttempts do
		layout, meets = build(rng, seed, chosen)
		attempts += 1
	end
	return layout -- si aucun essai ne convient, validate() le refusera et l'expédition sera annulée sans coût
end

-- Le plan est-il jouable ? Renvoie (vrai, nil) ou (faux, raison). Garde-fou : le boss doit toujours être atteignable depuis le départ.
-- Validation d'un plan FIXE : mêmes garde-fous de base (cellules, portes entre voisines, tout accessible, boss atteignable), sans les règles du labyrinthe tiré d'une graine
-- (culs-de-sac, combats sur le chemin le plus court).
local function validateFixed(layout: Layout, variant: Labyrinth.Variant): (boolean, string?)
	local maze = variant.maze
	local counts: { [string]: number } = {}
	local cells: { [string]: boolean } = {}
	local total = 0
	for _, room in layout.rooms do
		total += 1
		counts[room.kind] = (counts[room.kind] or 0) + 1
		if room.col < 0 or room.col >= maze.cols or room.row < 0 or room.row >= maze.rows then
			return false, "cellule hors de la grille"
		end
		local cell = cellKey(room.col, room.row)
		if cells[cell] then
			return false, "deux salles sur la même case"
		end
		cells[cell] = true
	end
	-- Une pyramide n'a pas de salle à chaque case
	if not layout.pieceGates and total ~= maze.cols * maze.rows then
		return false, "toutes les cellules de la grille doivent exister"
	end
	if counts.start ~= 1 or counts.boss ~= 1 then
		return false, "il faut exactement un départ et un boss"
	end
	if (counts.combat or 0) ~= maze.combatRooms then
		return false, "nombre de salles de combat incorrect"
	end
	local seen: { [number]: boolean } = {}
	for _, room in layout.rooms do
		if room.kind == "combat" then
			local index = room.combatIndex
			if index == nil or seen[index] or index < 1 or index > maze.combatRooms then
				return false, "rang de combat incorrect"
			end
			seen[index] = true
		end
	end
	for _, door in layout.doors do
		local a, b = layout.rooms[door[1]], layout.rooms[door[2]]
		if a == nil or b == nil then
			return false, "porte vers une salle inconnue"
		end
		if math.abs(a.col - b.col) + math.abs(a.row - b.row) ~= 1 then
			return false, "porte entre deux salles non voisines"
		end
	end
	local depth = LabyrinthRules.depths(layout, layout.startId)
	for id in layout.rooms do
		if depth[id] == nil then
			return false, "salle inaccessible : " .. id
		end
	end
	if depth[layout.bossId] == nil or depth[layout.bossId] + 1 < maze.minSolutionLength then
		return false, "chemin vers le boss incorrect"
	end
	local bossDoor = layout.bossDoor
	if bossDoor == nil then
		return false, "passage du tableau manquant"
	end
	local isDoor = false
	for _, door in layout.doors do
		if
			(door[1] == bossDoor[1] and door[2] == bossDoor[2]) or (door[1] == bossDoor[2] and door[2] == bossDoor[1])
		then
			isDoor = true
		end
	end
	if not isDoor or (bossDoor[1] ~= layout.bossId and bossDoor[2] ~= layout.bossId) then
		return false, "le tableau doit fermer un passage du boss"
	end
	-- Le boss n'a QU'UNE entrée (le tableau) : sinon il serait atteignable sans l'ouvrir.
	if #LabyrinthRules.neighbours(layout, layout.bossId) ~= 1 then
		return false, "le boss doit avoir une seule entrée"
	end
	return true, nil
end

function LabyrinthRules.validate(layout: Layout, variant: Labyrinth.Variant?): (boolean, string?)
	local chosen = variant or Labyrinth.Variants.normal
	if chosen.plan ~= nil then
		return validateFixed(layout, chosen)
	end
	local maze = chosen.maze
	local counts: { [string]: number } = {}
	local cells: { [string]: boolean } = {}
	local degree: { [string]: number } = {}
	local total = 0
	for _, room in layout.rooms do
		total += 1
		counts[room.kind] = (counts[room.kind] or 0) + 1
		if room.col < 0 or room.col >= maze.cols or room.row < 0 or room.row >= maze.rows then
			return false, "cellule hors de la grille"
		end
		local cell = cellKey(room.col, room.row)
		if cells[cell] then
			return false, "deux salles sur la même case"
		end
		cells[cell] = true
	end
	if total ~= maze.cols * maze.rows then
		return false, "toutes les cellules de la grille doivent exister"
	end
	if counts.start ~= 1 or counts.boss ~= 1 then
		return false, "il faut exactement un départ et un boss"
	end
	if (counts.combat or 0) ~= maze.combatRooms then
		return false, "nombre de salles de combat incorrect"
	end
	for _, kind in chosen.optional do
		if (counts[kind] or 0) ~= 1 then
			return false, "salle cachée manquante : " .. kind
		end
	end
	for _, door in layout.doors do
		local a, b = layout.rooms[door[1]], layout.rooms[door[2]]
		if a == nil or b == nil then
			return false, "porte vers une salle inconnue"
		end
		if math.abs(a.col - b.col) + math.abs(a.row - b.row) ~= 1 then
			return false, "porte entre deux salles non voisines"
		end
		degree[a.id] = (degree[a.id] or 0) + 1
		degree[b.id] = (degree[b.id] or 0) + 1
	end
	for _, room in layout.rooms do
		if
			(room.kind == "treasure" or room.kind == "trap" or room.kind == "puzzle")
			and (degree[room.id] ~= 1 or room.main)
		then
			return false, "une salle cachée doit être un cul-de-sac hors du chemin"
		end
	end
	local depth = LabyrinthRules.depths(layout, layout.startId)
	for id in layout.rooms do
		if depth[id] == nil then
			return false, "salle inaccessible : " .. id
		end
	end
	local bossDepth = depth[layout.bossId]
	if bossDepth == nil then
		return false, "boss inaccessible"
	end
	if bossDepth + 1 < maze.minSolutionLength then
		return false, "chemin vers le boss trop court"
	end
	-- Le chemin annoncé est bien un chemin le plus court, et chaque salle de combat est dessus dans l'ordre.
	local path = layout.mainPath
	if #path ~= bossDepth + 1 or path[1] ~= layout.startId or path[#path] ~= layout.bossId then
		return false, "chemin principal incohérent"
	end
	for index = 2, #path do
		if depth[path[index]] ~= index - 1 then
			return false, "chemin principal incohérent"
		end
	end
	local expectedCombat = 0
	for _, id in path do
		local room = layout.rooms[id]
		if room.kind == "combat" then
			expectedCombat += 1
			if room.combatIndex ~= expectedCombat then
				return false, "salles de combat dans le désordre"
			end
		end
	end
	for _, room in layout.rooms do
		if room.kind == "combat" and not room.main then
			return false, "salle de combat hors du chemin"
		end
	end
	return true, nil
end

-- Prochaine cellule à emprunter depuis `fromId` pour se rapprocher de la cible dont `depthsFromTarget` (LabyrinthRules.depths depuis la cible) donne les profondeurs.
-- nil si on y est déjà ou si la cellule est hors du plan. Sert à la flèche vers le boss.
function LabyrinthRules.nextStep(layout: Layout, depthsFromTarget: { [string]: number }, fromId: string): string?
	local here = depthsFromTarget[fromId]
	if here == nil or here == 0 then
		return nil
	end
	for _, other in LabyrinthRules.neighbours(layout, fromId) do
		if depthsFromTarget[other] == here - 1 then
			return other
		end
	end
	return nil
end

-- Centres (plan XZ, Vector3 à la hauteur du centre de la salle) des dalles de la salle piégée : grille grid x grid autour du centre, sans la case centrale (le coffre).
function LabyrinthRules.trapTileCenters(roomCenter: Vector3): { Vector3 }
	local trap = Labyrinth.Trap
	local list: { Vector3 } = {}
	local middle = (trap.grid + 1) / 2
	for column = 1, trap.grid do
		for row = 1, trap.grid do
			if not (column == middle and row == middle) then
				table.insert(
					list,
					roomCenter + Vector3.new((column - middle) * trap.tileSpacing, 0, (row - middle) * trap.tileSpacing)
				)
			end
		end
	end
	return list
end

-- Indices distincts de `count` dalles parmi `total`, tirés avec le générateur donné (le serveur le fournit : aucune triche côté client).
function LabyrinthRules.pickTiles(rng: Random, count: number, total: number): { number }
	local indices: { number } = {}
	for index = 1, total do
		table.insert(indices, index)
	end
	local picked: { number } = {}
	for _ = 1, math.min(count, total) do
		local at = rng:NextInteger(1, #indices)
		table.insert(picked, indices[at])
		table.remove(indices, at)
	end
	return picked
end

-- Une position est-elle sur la dalle (carré de côté Labyrinth.Trap.tileSize centré sur tileCenter, plus `margin`) ? La hauteur est ignorée.
function LabyrinthRules.isOnTile(position: Vector3, tileCenter: Vector3, margin: number): boolean
	local half = Labyrinth.Trap.tileSize / 2 + margin
	return math.abs(position.X - tileCenter.X) <= half and math.abs(position.Z - tileCenter.Z) <= half
end

-- Pas de la grille (distance entre les centres de deux cellules voisines).
function LabyrinthRules.pitch(layout: Layout?): (number, number)
	local size = if layout ~= nil then layout.roomSize else Labyrinth.Layout.roomSize
	local gap = if layout ~= nil then layout.gap else Labyrinth.Layout.gap
	return size.X + gap, size.Z + gap
end

-- Centre d'une cellule dans le monde ; `origin` est le centre de la cellule (colonne 0, rangée 0), au sud-ouest. Les rangées montent vers le nord (-Z), les
-- colonnes vers l'est (+X).
function LabyrinthRules.roomCenter(layout: Layout, id: string, origin: Vector3): Vector3
	local room = layout.rooms[id]
	if room.center ~= nil then
		return origin + room.center
	end
	local pitchX, pitchZ = LabyrinthRules.pitch(layout)
	return origin + Vector3.new(room.col * pitchX, 0, -room.row * pitchZ)
end

-- Milieu d'une porte entre deux salles voisines (là où le serveur pose le battant).
function LabyrinthRules.doorCenter(layout: Layout, a: string, b: string, origin: Vector3): Vector3
	return (LabyrinthRules.roomCenter(layout, a, origin) + LabyrinthRules.roomCenter(layout, b, origin)) / 2
end

-- Taille d'une salle : la sienne, sinon celle de la grille.
function LabyrinthRules.roomSize(layout: Layout, id: string): Vector3
	return layout.rooms[id].size or layout.roomSize
end

local FLOOR_MARGIN = 3 -- studs : tolérance sous le sol d'une salle à étage

-- Salle dont le rectangle contient la position (la hauteur ne compte que pour une salle à étage), ou nil dans un couloir / hors du plan. Sert à savoir quelle salle est « active ».
function LabyrinthRules.roomAt(layout: Layout, position: Vector3, origin: Vector3): string?
	for id, room in layout.rooms do
		local half = LabyrinthRules.roomSize(layout, id) / 2
		local center = LabyrinthRules.roomCenter(layout, id, origin)
		local up = position.Y - center.Y
		if
			math.abs(position.X - center.X) <= half.X
			and math.abs(position.Z - center.Z) <= half.Z
			and (room.size == nil or (up >= -FLOOR_MARGIN and up <= room.size.Y))
		then
			return id
		end
	end
	return nil
end

-- Nom d'une case dans le décor préconstruit (Room_<id>) : « c{colonne}r{rangée} ».
function LabyrinthRules.cellId(room: Room): string
	return "c" .. room.col .. "r" .. room.row
end

-- Nom du couloir (Corridor_<a>_<b>) entre deux salles voisines : a est la case la plus au sud (rangée la plus basse), ou la plus à l'ouest à rangée égale.
function LabyrinthRules.corridorName(layout: Layout, idA: string, idB: string): string
	local a, b = layout.rooms[idA], layout.rooms[idB]
	if b.row < a.row or (b.row == a.row and b.col < a.col) then
		a, b = b, a
	end
	return "Corridor_" .. LabyrinthRules.cellId(a) .. "_" .. LabyrinthRules.cellId(b)
end

-- Rectangle intérieur d'une salle (monde, plan XZ), réduit de `margin` : là où les ennemis de la salle ont le droit d'être, avec ses piliers comme obstacles.
function LabyrinthRules.roomBounds(layout: Layout, id: string, origin: Vector3, margin: number): Bounds
	local center = LabyrinthRules.roomCenter(layout, id, origin)
	local half = LabyrinthRules.roomSize(layout, id) / 2
	local obstacles: { Obstacle } = {}
	local kind = layout.rooms[id].kind
	if kind == "combat" or kind == "boss" then
		for _, offset in layout.rooms[id].pillars or layout.pillars do
			table.insert(
				obstacles,
				{ x = center.X + offset[1], z = center.Z + offset[2], r = Labyrinth.Layout.pillarKeepOut }
			)
		end
	end
	return {
		obstacles = obstacles,
		floorY = center.Y,
		minX = center.X - half.X + margin,
		maxX = center.X + half.X - margin,
		minZ = center.Z - half.Z + margin,
		maxZ = center.Z + half.Z - margin,
	}
end

-- Écarte un point (plan XZ) des obstacles circulaires : s'il est dedans, il est repoussé sur le bord du cercle, avec un léger décalage de côté pour qu'un ennemi
-- arrivant pile en face d'un pilier le contourne au lieu de rester collé. Rend le nouveau (x, z).
function LabyrinthRules.pushOut(x: number, z: number, obstacles: { Obstacle }): (number, number)
	for _, o in obstacles do
		local dx, dz = x - o.x, z - o.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < o.r then
			if distance < 1e-4 then
				dx, dz, distance = 1, 0, 1
			end
			local nx, nz = dx / distance, dz / distance
			x = o.x + nx * o.r - nz * 0.5
			z = o.z + nz * o.r + nx * 0.5
		end
	end
	return x, z
end

-- Salles où cacher les morceaux de la relique quand le décor n'a pas de « PieceSpot » (Égypte, labyrinthe tiré d'une graine) : une par salle de
-- passage (« hall »), d'abord celles HORS du chemin du boss (il faut explorer), puis celles du chemin s'il en manque. `random(n)` rend un entier
-- de 1 à n (la graine du serveur). Rend au plus `count` identifiants, tous différents.
function LabyrinthRules.pieceRoomIds(layout: Layout, count: number, random: (number) -> number): { string }
	local off: { string } = {}
	local onPath: { string } = {}
	for _, id in layout.order do
		local room = layout.rooms[id]
		if room.kind == "hall" then
			table.insert(if room.main then onPath else off, id)
		end
	end
	local function shuffle(list: { string })
		for index = #list, 2, -1 do
			local other = random(index)
			list[index], list[other] = list[other], list[index]
		end
	end
	shuffle(off)
	shuffle(onPath)
	local chosen: { string } = {}
	for _, list in { off, onPath } do
		for _, id in list do
			if #chosen >= count then
				return chosen
			end
			table.insert(chosen, id)
		end
	end
	return chosen
end

-- Cachette derrière un meuble : contre lui, du côté opposé au centre de la salle. nil si elle tombe dans un mur, ou si le meuble est trop au centre pour cacher.
function LabyrinthRules.hideSpot(center: Vector3, prop: Vector3, size: Vector3, roomSize: Vector3): Vector3?
	local out = Vector3.new(prop.X - center.X, 0, prop.Z - center.Z)
	if out.Magnitude < Labyrinth.HideMinDistance then
		return nil
	end
	local spot = Vector3.new(prop.X, center.Y, prop.Z) + out.Unit * ((size.X + size.Z) / 4 + Labyrinth.HideGap)
	if
		math.abs(spot.X - center.X) > roomSize.X / 2 - Labyrinth.HideWallMargin
		or math.abs(spot.Z - center.Z) > roomSize.Z / 2 - Labyrinth.HideWallMargin
	then
		return nil
	end
	return spot
end

-- Plafond des Fragments bonus d'UNE expédition (RewardService) : un coffre de chaque salle cachée, l'énigme, et TOUS les morceaux de la variante
-- qui en cache le plus. Avant le 2026-12-21, un seul morceau et pas l'énigme : en Égypte, coffre + piège + énigme (25) étaient plafonnés à 20.
function LabyrinthRules.maxBonusFragments(): number
	local maxPieces = 0
	for _, variant in Labyrinth.Variants do
		maxPieces = math.max(maxPieces, variant.pieces or 0)
	end
	local total = Labyrinth.Puzzle.fragments
	for kind, chest in Labyrinth.Chests do
		total += if kind == "piece" then chest.fragments * maxPieces else chest.fragments
	end
	return total
end

return LabyrinthRules
