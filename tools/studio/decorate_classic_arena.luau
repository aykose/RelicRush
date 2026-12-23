-- À exécuter dans Studio (mode édition, outil execute_luau ou barre de commande) : garnit les arènes de la Fouille CLASSIQUE (LabyrinthClassic_N) de leur décor 3D (Config/ClassicDecor).
-- Chaque salle reçoit un dossier « Furniture » (remplacé s'il existe) : rayonnages et pilastres contre les murs, cadres vides accrochés, caisses, statues sous bâche, chevalets, socles et tapis
-- selon le type de salle (plan fixe Labyrinth.ClassicPlan). Les murs qui ont un passage restent dégagés au centre (le passage fait 30 studs de large). Aucune pièce ne collisionne.
-- Le dossier « Furniture » n'est PAS un dossier « Decor_<type> » : le serveur (LabyrinthService.prepare) n'y touche jamais, il reste toujours visible.
-- Repère : +Z = sud, -Z = nord ; colonnes vers l'est (+X) ; une pièce a sa face avant sur -Z local, tournée vers le centre de la salle par CFrame.lookAt.

local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local Labyrinth = require(RS.Shared.Config.Labyrinth)
local ClassicDecor = require(RS.Shared.Config.ClassicDecor)
local Digs = require(RS.Shared.Config.Digs)

local plan = Labyrinth.ClassicPlan
local SIZE = Labyrinth.ClassicGeometry.roomSize
local HALF_X, HALF_Z = SIZE.X / 2, SIZE.Z / 2
local FLOOR_TOP = 1
local WALL_INNER_X, WALL_INNER_Z = HALF_X - 1.2, HALF_Z - 1.2
local DOOR_CLEAR = 20 -- demi-largeur dégagée de chaque côté du centre d'un mur qui a un passage

local prefix = nil
for _, dig in Digs.List do
	if dig.id == "Classic" then
		prefix = dig.arenaPrefix
	end
end
assert(prefix ~= nil, "Fouille Classique absente de Config/Digs")

local meshCache = {}
local function template(piece)
	local cached = meshCache[piece.mesh]
	if cached == nil then
		cached = AssetService:CreateMeshPartAsync(Content.fromUri(piece.mesh))
		meshCache[piece.mesh] = cached
	end
	return cached
end

-- Sens des passages de la salle (col, row) : côtés qui ont un passage du plan.
local function doorSides(col, row)
	local sides = { N = false, S = false, E = false, W = false }
	for _, pair in plan.doors do
		for k = 1, 2 do
			local a, b = pair[k], pair[3 - k]
			if a[1] == col and a[2] == row then
				if b[1] == col + 1 then sides.E = true end
				if b[1] == col - 1 then sides.W = true end
				if b[2] == row + 1 then sides.N = true end
				if b[2] == row - 1 then sides.S = true end
			end
		end
	end
	return sides
end

local function furnish(room, center, kind, sides)
	local folder = Instance.new("Folder")
	folder.Name = "Furniture"
	local count = 0
	-- `facing` : direction de la face avant (meubles contre un mur : droit vers l'intérieur) ; sans elle, vers le centre de la salle.
	local function place(name, dx, dz, lift, facing, scale)
		local piece = ClassicDecor.Pieces[name]
		local mesh = template(piece):Clone()
		mesh.Name = name
		mesh.Size = piece.size * (scale or Vector3.one)
		mesh.TextureID = ClassicDecor.texture
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.CastShadow = false
		local position = center + Vector3.new(dx, FLOOR_TOP + piece.size.Y / 2 + (lift or 0), dz)
		-- face avant (-Z local) tournée vers le centre de la salle
		local inward = facing or Vector3.new(-dx, 0, -dz)
		if inward.Magnitude < 0.01 then inward = -Vector3.zAxis end -- au centre exact, lookAt donnait une position invalide : le tapis disparaissait
		mesh.CFrame = CFrame.lookAt(position, position + inward)
		mesh.Parent = folder
		count += 1
	end
	local function free(side, d) -- le long d'un mur : d est la position sur l'axe du mur depuis le centre ; vrai si ce n'est pas devant un passage
		return not sides[side] or math.abs(d) >= DOOR_CLEAR
	end

	-- Murs : rayonnages tous les ~12 studs (côté long), pilastres de part et d'autre des passages, cadres vides accrochés en hauteur.
	for _, d in { -29, -9.5, 9.5, 29 } do -- entre les pilastres (19) et le cadre (0), sans les cacher
		if free("N", d) then place("shelf", d, -WALL_INNER_Z + 1.4, 0, Vector3.zAxis) end
		if free("S", d) then place("shelf", d, WALL_INNER_Z - 1.4, 0, -Vector3.zAxis) end
	end
	for _, d in { -27, -9.5, 9.5, 27 } do
		if free("W", d) then place("shelf", -WALL_INNER_X + 1.4, d, 0, Vector3.xAxis) end
		if free("E", d) then place("shelf", WALL_INNER_X - 1.4, d, 0, -Vector3.xAxis) end
	end
	for _, side in { "N", "S" } do
		local z = if side == "N" then -WALL_INNER_Z + 0.9 else WALL_INNER_Z - 0.9
		for _, d in { -DOOR_CLEAR + 1, DOOR_CLEAR - 1 } do
			place("pilaster", d, z, 0, if side == "N" then Vector3.zAxis else -Vector3.zAxis)
		end
		if not sides[side] then
			place("empty_frame", 0, z + (if side == "N" then 0.4 else -0.4), 3)
		end
	end
	for _, side in { "W", "E" } do
		local x = if side == "W" then -WALL_INNER_X + 0.9 else WALL_INNER_X - 0.9
		for _, d in { -DOOR_CLEAR + 1, DOOR_CLEAR - 1 } do
			place("pilaster", x, d, 0, if side == "W" then Vector3.xAxis else -Vector3.xAxis)
		end
		if not sides[side] then
			place("empty_frame", x + (if side == "W" then 0.4 else -0.4), 0, 3)
		end
	end

	-- Intérieur selon le type de salle (le tapis au centre, du désordre autour).
	place("rug", 0, 0, 0, nil, Vector3.new(2.2, 1, 2.2)) -- 22 x 13 studs : à la taille de la salle (80 x 70)
	if kind == "combat" then
		place("dust_sheet", -24, -16) place("dust_sheet", 24, 16)
		place("crate_stack", -28, 20) place("crate", -24.5, 20) place("crate_stack", 28, -22)
		place("pedestal", 22, -12) place("pedestal", -20, 12)
	elseif kind == "search" then
		place("easel", -26, -18) place("easel", 24, 10) place("easel", -8, 22)
		place("dust_sheet", 20, -22) place("dust_sheet", -22, 14)
		place("crate_stack", 30, -24) place("crate", 26.5, -24) place("crate_stack", -30, 24) place("crate", -26.5, 24)
		place("pedestal", 0, -24)
	elseif kind == "start" then
		place("easel", -26, 14) place("easel", 22, -18)
		place("crate_stack", 28, 22) place("crate", 24.5, 22) place("pedestal", -20, -18)
	elseif kind == "boss" then
		place("pedestal", -22, -16) place("pedestal", 22, -16) place("pedestal", -22, 16) place("pedestal", 22, 16)
		place("dust_sheet", -10, -22) place("dust_sheet", 10, -22)
	end
	folder.Parent = room
	return count
end

local root = workspace:FindFirstChild("Labyrinths")
assert(root ~= nil, "Workspace.Labyrinths absent")
local kindAt = {}
for _, entry in plan.rooms do
	kindAt[entry.col .. "," .. entry.row] = entry.kind
end

local total, rooms = 0, 0
for _, arena in root:GetChildren() do
	if string.sub(arena.Name, 1, #prefix) == prefix then
		local origin = arena:FindFirstChild("Origin")
		for _, room in arena:GetChildren() do
			if room:IsA("Model") and string.sub(room.Name, 1, 5) == "Room_" then
				local col, row = room:GetAttribute("Col"), room:GetAttribute("Row")
				local old = room:FindFirstChild("Furniture")
				if old then old:Destroy() end
				local floor = room:FindFirstChild("Floor")
				local center = Vector3.new(floor.Position.X, floor.Position.Y - 0.5, floor.Position.Z) -- sol : y de la face basse (dessus à FLOOR_TOP)
				center = Vector3.new(floor.Position.X, 0, floor.Position.Z)
				total += furnish(room, center, kindAt[col .. "," .. row], doorSides(col, row))
				rooms += 1
			end
		end
	end
end
return rooms .. " salles garnies, " .. total .. " pièces de décor"
