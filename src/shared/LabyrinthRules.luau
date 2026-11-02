--!strict

-- Règles PURES du labyrinthe des Fouilles : construit le graphe de salles à partir d'une graine, le vérifie, calcule les positions.
-- Aucun accès au jeu : la graine arrive en argument (le SERVEUR la tire), donc tout est testable et reproductible. Aucune géométrie n'est
-- générée ici : seulement un plan sur une grille (colonne, rangée) que le serveur transforme en décor préconstruit.
--
-- Plan : le chemin principal monte en ligne droite (rangée 0 = départ, au sud). Chaque salle optionnelle est un cul-de-sac accroché à une salle de
-- combat, une colonne à gauche (-1) ou à droite (+1). La graine choisit les salles de combat qui reçoivent une branche, le côté et le type.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)

export type Room = {
	id: string,
	kind: string,
	col: number,
	row: number,
	main: boolean, -- sur le chemin principal
	combatIndex: number?, -- rang parmi les salles de combat (1 = première) : sert à choisir la vague
}

export type Layout = {
	seed: number,
	rooms: { [string]: Room },
	order: { string }, -- identifiants dans l'ordre de création (stable)
	doors: { { string } }, -- paires { a, b } de salles voisines
	mainPath: { string },
	startId: string,
	bossId: string,
}

export type Obstacle = { x: number, z: number, r: number } -- cercle interdit aux ennemis (pilier)
export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number, obstacles: { Obstacle } }

local LabyrinthRules = {}

local function shuffled<T>(list: { T }, rng: Random): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

function LabyrinthRules.generate(seed: number): Layout
	local rng = Random.new(seed)
	local layout: Layout = { seed = seed, rooms = {}, order = {}, doors = {}, mainPath = {}, startId = "", bossId = "" }

	local function add(kind: string, col: number, row: number, main: boolean, combatIndex: number?): Room
		local id = "R" .. (#layout.order + 1)
		local room: Room = { id = id, kind = kind, col = col, row = row, main = main, combatIndex = combatIndex }
		layout.rooms[id] = room
		table.insert(layout.order, id)
		return room
	end

	local combatCount = 0
	local combatRooms: { Room } = {}
	for i, kind in Labyrinth.MainPath do
		local combatIndex = nil
		if kind == "combat" then
			combatCount += 1
			combatIndex = combatCount
		end
		local room = add(kind, 0, i - 1, true, combatIndex)
		table.insert(layout.mainPath, room.id)
		if kind == "combat" then
			table.insert(combatRooms, room)
		elseif kind == "start" then
			layout.startId = room.id
		elseif kind == "boss" then
			layout.bossId = room.id
		end
		if i > 1 then
			table.insert(layout.doors, { layout.mainPath[i - 1], room.id })
		end
	end

	-- Branches optionnelles : on ne tire que si l'on peut les loger (la validation signale le reste).
	local anchors = shuffled(combatRooms, rng)
	local kinds = shuffled(Labyrinth.Optional, rng)
	for i, kind in kinds do
		local anchor = anchors[i]
		if anchor == nil then
			break
		end
		local side = if rng:NextInteger(0, 1) == 0 then -1 else 1
		local room = add(kind, side, anchor.row, false, nil)
		table.insert(layout.doors, { anchor.id, room.id })
	end
	return layout
end

-- Salles joignables depuis `fromId` en passant par les portes (parcours en largeur).
function LabyrinthRules.reachable(layout: Layout, fromId: string): { [string]: boolean }
	local neighbours: { [string]: { string } } = {}
	for _, door in layout.doors do
		neighbours[door[1]] = neighbours[door[1]] or {}
		neighbours[door[2]] = neighbours[door[2]] or {}
		table.insert(neighbours[door[1]], door[2])
		table.insert(neighbours[door[2]], door[1])
	end
	local seen: { [string]: boolean } = { [fromId] = true }
	local queue = { fromId }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		for _, other in neighbours[current] or {} do
			if not seen[other] then
				seen[other] = true
				table.insert(queue, other)
			end
		end
	end
	return seen
end

-- Le plan est-il jouable ? Renvoie (vrai, nil) ou (faux, raison). Garde-fou : le boss doit toujours être atteignable depuis le départ.
function LabyrinthRules.validate(layout: Layout): (boolean, string?)
	local counts: { [string]: number } = {}
	local cells: { [string]: boolean } = {}
	local degree: { [string]: number } = {}
	for _, room in layout.rooms do
		counts[room.kind] = (counts[room.kind] or 0) + 1
		local cell = room.col .. "," .. room.row
		if cells[cell] then
			return false, "deux salles sur la même case"
		end
		cells[cell] = true
	end
	if counts.start ~= 1 or counts.boss ~= 1 then
		return false, "il faut exactement un départ et un boss"
	end
	if (counts.combat or 0) < 3 then
		return false, "moins de 3 salles de combat"
	end
	for _, kind in Labyrinth.Optional do
		if (counts[kind] or 0) ~= 1 then
			return false, "salle optionnelle manquante : " .. kind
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
		if not room.main and degree[room.id] ~= 1 then
			return false, "une salle optionnelle doit être un cul-de-sac"
		end
	end
	local seen = LabyrinthRules.reachable(layout, layout.startId)
	for id in layout.rooms do
		if not seen[id] then
			return false, "salle inaccessible : " .. id
		end
	end
	if not seen[layout.bossId] then
		return false, "boss inaccessible"
	end
	return true, nil
end

-- Pas de la grille (distance entre les centres de deux salles voisines).
function LabyrinthRules.pitch(): (number, number)
	local size = Labyrinth.Layout.roomSize
	return size.X + Labyrinth.Layout.gap, size.Z + Labyrinth.Layout.gap
end

-- Centre d'une salle dans le monde, la salle de départ étant à `origin`. Les rangées montent vers le nord (-Z), les colonnes vers l'est (+X).
function LabyrinthRules.roomCenter(layout: Layout, id: string, origin: Vector3): Vector3
	local room = layout.rooms[id]
	local pitchX, pitchZ = LabyrinthRules.pitch()
	local start = layout.rooms[layout.startId]
	return origin + Vector3.new((room.col - start.col) * pitchX, 0, -(room.row - start.row) * pitchZ)
end

-- Milieu d'une porte entre deux salles voisines (là où le serveur pose le battant).
function LabyrinthRules.doorCenter(layout: Layout, a: string, b: string, origin: Vector3): Vector3
	return (LabyrinthRules.roomCenter(layout, a, origin) + LabyrinthRules.roomCenter(layout, b, origin)) / 2
end

-- Salle dont le rectangle contient la position (ignore la hauteur), ou nil dans un couloir / hors du plan. Sert à savoir quelle salle est « active ».
function LabyrinthRules.roomAt(layout: Layout, position: Vector3, origin: Vector3): string?
	local half = Labyrinth.Layout.roomSize / 2
	for id in layout.rooms do
		local center = LabyrinthRules.roomCenter(layout, id, origin)
		if math.abs(position.X - center.X) <= half.X and math.abs(position.Z - center.Z) <= half.Z then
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

-- Rectangle intérieur d'une salle (monde, plan XZ), réduit de `margin` : là où les ennemis de la salle ont le droit d'être.
function LabyrinthRules.roomBounds(layout: Layout, id: string, origin: Vector3, margin: number): Bounds
	local center = LabyrinthRules.roomCenter(layout, id, origin)
	local half = Labyrinth.Layout.roomSize / 2
	local obstacles: { Obstacle } = {}
	local kind = layout.rooms[id].kind
	if kind == "combat" or kind == "boss" then
		for _, offset in Labyrinth.Layout.pillars do
			table.insert(
				obstacles,
				{ x = center.X + offset[1], z = center.Z + offset[2], r = Labyrinth.Layout.pillarKeepOut }
			)
		end
	end
	return {
		obstacles = obstacles,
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

return LabyrinthRules
