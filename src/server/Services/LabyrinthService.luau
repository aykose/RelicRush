--!strict

-- Gère le DÉCOR préconstruit des labyrinthes (Workspace.Labyrinths.Labyrinth_N, outil tools/studio/build_labyrinth.luau) : réserve un labyrinthe pour une
-- expédition, applique le plan tiré par la graine (portes du plan fermées, toutes les autres SCELLÉES, type de chaque salle utilisée), ouvre les portes
-- quand une salle est vaincue et remet tout à zéro à la libération. Rien n'est créé ni détruit pendant une expédition. Aucune règle de jeu ici :
-- ExpeditionService décide quand ouvrir quoi. Seul le serveur touche aux portes (le client voit les changements de collision et d'attributs).

local AssetService = game:GetService("AssetService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassicDecor = require(ReplicatedStorage.Shared.Config.ClassicDecor)
local Digs = require(ReplicatedStorage.Shared.Config.Digs)
local ExpeditionDecor = require(ReplicatedStorage.Shared.Config.ExpeditionDecor)
local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local LabyrinthRules = require(ReplicatedStorage.Shared.LabyrinthRules)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local Temple = require(ReplicatedStorage.Shared.Config.Temple)
local TempleBuilder = require(script.Parent.TempleBuilder)

local OPEN_TRANSPARENCY = 0.85
local PAINTING_SECONDS = 1.6 -- le grand tableau de la Fouille Classique coulisse dans le sol en ce temps

export type Chest = { roomId: string, kind: string, part: BasePart, prompt: ProximityPrompt, opened: boolean }
export type Tile = {
	roomId: string,
	part: BasePart,
	center: Vector3,
	state: string,
	untilAt: number,
}
-- Dalle de l'énigme d'équipe (mode B) : allumée jusqu'à `litUntil` (os.clock) après le passage d'un joueur.
export type Plate = { roomId: string, part: BasePart, center: Vector3, litUntil: number }
-- Dalle rouge du couloir piégé : `armedAt` (os.clock) = quand elle peut resservir. Le client lit l'attribut FireAt de la pièce.
export type ArrowPlate = { part: BasePart, center: Vector3, armedAt: number }
export type Gauntlet = { roomId: string, plates: { ArrowPlate }, boulder: BasePart }
export type Props = { chests: { Chest }, tiles: { Tile }, plates: { Plate }, gauntlet: Gauntlet? }

local TILE_COLORS = {
	idle = { Color3.fromRGB(95, 78, 55), 0.55 },
	warn = { Color3.fromRGB(255, 170, 40), 0.15 },
	hit = { Color3.fromRGB(255, 50, 40), 0 },
}

local LabyrinthService = {}

local used: { [string]: boolean } = {} -- clé = nom du modèle d'arène (« Labyrinth_1 », « LabyrinthClassic_2 »...)

local function folder(): Instance?
	return workspace:FindFirstChild("Labyrinths")
end

-- Habillage visuel (décor 3D de tools/studio/decorate_labyrinth.luau) : les pièces posées DANS une porte ou un pilier, et les dossiers « Decor_<type> » d'une salle, suivent la
-- transparence de leur support. Purement visuel : ni collision ni règle de jeu.
local function setSkin(root: Instance, transparency: number)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = transparency
		end
	end
end

local function hideKindDecor(room: Instance)
	for _, child in room:GetChildren() do
		if child:IsA("Folder") and string.sub(child.Name, 1, 6) == "Decor_" then
			setSkin(child, 1)
		end
	end
end

-- Une « porte » est de trois sortes, selon ses attributs posés par l'outil de construction :
--   Painting : le GRAND TABLEAU (Fouille Classique) : il coulisse vers le bas dans le sol (`SlideDown` studs depuis `ClosedCFrame`) ; les pièces de son cadre lui sont soudées.
--   Archway  : une arche OUVERTE (Fouille Classique) : invisible ; elle ne sert qu'à garder la même structure que les portes d'Égypte.
--   (rien)   : la porte d'Égypte, solide et opaque fermée, fantôme ouverte.
-- `instant` : remise à l'état de repos sans animation (préparation et libération de l'arène).
local function setDoorState(door: BasePart, open: boolean, instant: boolean?)
	if door:GetAttribute("Painting") == true then
		local closedCFrame = door:GetAttribute("ClosedCFrame")
		if typeof(closedCFrame) ~= "CFrame" then
			return
		end
		local slide = door:GetAttribute("SlideDown")
		local target = if open and type(slide) == "number"
			then closedCFrame - Vector3.new(0, slide, 0)
			else closedCFrame
		if instant ~= true and door:GetAttribute("Closed") == not open then
			return -- déjà dans cet état : on ne relance pas l'animation à chaque tour
		end
		door:SetAttribute("Closed", not open)
		if instant == true then
			door.CFrame = target
			door.CanCollide = not open
			return
		end
		door.CanCollide = true -- reste solide pendant la montée du tableau ; libre dès qu'il bouge vers le bas
		local tween = TweenService:Create(
			door,
			TweenInfo.new(PAINTING_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = target }
		)
		if open then
			door.CanCollide = false
		else
			tween.Completed:Once(function()
				if door:GetAttribute("Closed") == true then
					door.CanCollide = true
				end
			end)
		end
		tween:Play()
		return
	end
	if door:GetAttribute("Archway") == true then
		door.CanCollide = not open
		door.Transparency = 1
		door:SetAttribute("Closed", not open)
		return
	end
	door.CanCollide = not open
	door.Transparency = if open then OPEN_TRANSPARENCY else 0
	door:SetAttribute("Closed", not open)
	setSkin(door, door.Transparency) -- la plaque décorée de la porte s'estompe avec elle
end

-- Réserve une arène libre du pool de cette Fouille (modèles « <arenaPrefix><n> »). Rend (modèle, clé), ou (nil, "") s'il n'y en a plus ou si le décor est absent.
function LabyrinthService.claim(dig: Digs.Dig): (Model?, string)
	local root = folder()
	if root == nil then
		return nil, ""
	end
	for index = 1, dig.arenas do
		local key = dig.arenaPrefix .. index
		local model = root:FindFirstChild(key)
		if model == nil and dig.arenaPrefix == "Temple_" then
			model = TempleBuilder.build(index)
		end
		if model ~= nil and model:IsA("Model") and not used[key] then
			used[key] = true
			model:SetAttribute("Look", dig.id) -- l'habillage posé par les clients (StyleCView)
			return model, key
		end
	end
	return nil, ""
end

-- Arènes de cette Fouille encore réservées (partie en cours, ou joueurs qui retournent leurs cartes).
function LabyrinthService.countUsed(dig: Digs.Dig): number
	local count = 0
	for index = 1, dig.arenas do
		if used[dig.arenaPrefix .. index] then
			count += 1
		end
	end
	return count
end

-- Remet le labyrinthe dans son état de repos (toutes les portes fermées, plus de sceau, plus de type de salle, plus de coffres ni de dalles) et le libère.
function LabyrinthService.release(model: Model, key: string)
	local props = model:FindFirstChild("Props")
	if props ~= nil then
		props:Destroy() -- coffres et dalles de l'expédition
	end
	used[key] = nil -- libéré d'abord : prepare() remet de toute façon toutes les portes à zéro, une erreur ci-dessous ne bloque donc jamais le pool
	for _, descendant in model:GetDescendants() do
		if descendant.Name == "Door" and descendant:IsA("BasePart") then
			setDoorState(descendant, false, true)
			descendant:SetAttribute("Sealed", nil)
		elseif descendant:IsA("Model") and string.sub(descendant.Name, 1, 5) == "Room_" then
			descendant:SetAttribute("Kind", nil)
			hideKindDecor(descendant)
		elseif descendant.Name == "Pillar" and descendant:IsA("BasePart") then
			descendant.CanCollide = true
			descendant.Transparency = 0
			setSkin(descendant, 0)
		end
	end
end

-- Centre de la cellule (colonne 0, rangée 0) (argument `origin` de LabyrinthRules) : sa hauteur est celle du dessus du sol.
function LabyrinthService.origin(model: Model): Vector3?
	local part = model:FindFirstChild("Origin")
	return if part ~= nil and part:IsA("BasePart") then part.Position else nil
end

-- Applique le plan : les portes du plan restent fermées (ExpeditionService les ouvre selon la progression), toutes les autres sont scellées (jamais ouvertes), chaque
-- cellule reçoit son type, et les piliers ne restent visibles et solides que dans les salles de combat et du boss.
-- Rend false si le décor ne correspond pas au plan (porte ou salle introuvable) : l'appelant annule l'expédition sans coût.
function LabyrinthService.prepare(model: Model, layout: LabyrinthRules.Layout): boolean
	local planned: { [string]: boolean } = {}
	for _, door in layout.doors do
		planned[LabyrinthRules.corridorName(layout, door[1], door[2])] = true
	end
	for name in planned do
		local corridor = model:FindFirstChild(name)
		if corridor == nil or corridor:FindFirstChild("Door") == nil then
			return false
		end
	end
	for _, child in model:GetChildren() do
		if string.sub(child.Name, 1, 9) == "Corridor_" then
			local door = child:FindFirstChild("Door")
			if door ~= nil and door:IsA("BasePart") then
				setDoorState(door, false, true)
				door:SetAttribute("Sealed", if planned[child.Name] then nil else true)
			end
		end
	end
	for _, room in layout.rooms do
		local roomModel = model:FindFirstChild("Room_" .. LabyrinthRules.cellId(room))
		if roomModel == nil then
			return false
		end
		roomModel:SetAttribute("Kind", room.kind)
		local pillars = room.kind == "combat" or room.kind == "boss"
		for _, child in roomModel:GetChildren() do
			if child.Name == "Pillar" and child:IsA("BasePart") then
				child.CanCollide = pillars
				child.Transparency = if pillars then 0 else 1
				setSkin(child, child.Transparency) -- chapiteau et base suivent le pilier
			elseif child:IsA("Folder") and string.sub(child.Name, 1, 6) == "Decor_" then
				setSkin(child, if child.Name == "Decor_" .. room.kind then 0 else 1) -- décor propre à ce type de salle
			end
		end
	end
	return true
end

-- Apparence d'une dalle selon son état : repos, avertissement (orange) ou frappe (rouge vif).
-- Aspect d'une dalle d'énigme : éteinte (dorée, comme le dit la consigne), allumée (néon or), résolue (néon vert).
function LabyrinthService.setPlateLook(plate: Plate, state: string)
	plate.part.Material = if state == "off" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	plate.part.Color = if state == "solved"
		then Color3.fromRGB(80, 220, 120)
		elseif state == "lit" then Color3.fromRGB(255, 205, 60)
		else Color3.fromRGB(214, 158, 46)
end

function LabyrinthService.setTileLook(tile: Tile, state: string)
	local look = TILE_COLORS[state] or TILE_COLORS.idle
	tile.part.Color = look[1]
	tile.part.Transparency = look[2]
	tile.part.Material = if state == "idle" then Enum.Material.Slate else Enum.Material.Neon
end

-- Habille un coffre d'expédition de son modèle 3D (le Part reste le support : position, invite à maintenir) ; en cas d'échec de chargement, le Part simple reste visible.
local function dressChest(part: BasePart)
	local piece = ExpeditionDecor.Pieces.chest
	local ok, mesh = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(piece.mesh))
	end)
	if not ok or mesh == nil then
		return
	end
	local skin = mesh :: MeshPart
	skin.Name = "ChestSkin"
	skin.Anchored = true
	skin.CanCollide = false
	skin.CanQuery = false
	skin.CanTouch = false
	skin.TextureID = ExpeditionDecor.texture
	skin.Size = piece.size
	skin.CFrame = CFrame.new(part.Position - Vector3.new(0, part.Size.Y / 2, 0) + Vector3.new(0, piece.size.Y / 2, 0))
	skin.Parent = part
	part.Transparency = 1
end

-- Habille un morceau du tableau de son modèle 3D (le Part reste le support : position, lueur, invite à maintenir) ; en cas d'échec de chargement, le Part doré simple reste visible.
-- Le modèle est un enfant « PieceSkin » du support : ExpeditionService le détruit quand le morceau est ramassé.
-- Habillage d'un morceau. "painting" : un éclat du tableau (Fouille Classique). "calendar" : comme "sarcophagus", remplacé par x_piece chez le client. "sarcophagus" : un cartouche d'or (Égypte), le maillage de la
-- relique « Cartouche » en métal doré, debout : sa lueur dépasse de sa cachette. Sans maillage chargé, la pièce de base reste visible.
local function dressPiece(part: BasePart, style: string?)
	local meshId: string
	local size: Vector3
	local golden = style == "sarcophagus" or style == "calendar"
	if golden then
		local cartouche = RelicModels.Meshes.egypt_cartouche
		meshId, size = cartouche.mesh, cartouche.size * 2.1 -- assez petit pour tenir derrière une urne
	else
		local piece = ClassicDecor.Pieces.painting_piece
		meshId, size = piece.mesh, piece.size * 0.7 -- tient derrière une caisse
	end
	local ok, mesh = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId))
	end)
	if not ok or mesh == nil then
		return
	end
	local skin = mesh :: MeshPart
	skin.Name = "PieceSkin"
	skin.Anchored = true
	skin.CanCollide = false
	skin.CanQuery = false
	skin.CanTouch = false
	if golden then
		skin.Color = Color3.fromRGB(242, 190, 58)
		skin.Material = Enum.Material.Metal
	else
		skin.TextureID = ClassicDecor.texture
	end
	skin.Size = size
	skin.CFrame = part.CFrame
	skin.Parent = part
	part.Transparency = 1
end

-- Cachettes d'une salle : juste DERRIÈRE un meuble (vu du centre de la salle), du côté du mur. Les meubles viennent du décor préconstruit.
local function hidingSpots(roomModel: Instance, center: Vector3, roomSize: Vector3): { Vector3 }
	local spots: { Vector3 } = {}
	local function scan(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("BasePart") and Labyrinth.HidingProps[child.Name] then
				local spot = LabyrinthRules.hideSpot(center, child.Position, child.Size, roomSize)
				if spot ~= nil then
					table.insert(spots, spot)
				end
			end
		end
	end
	scan(roomModel) -- Égypte : meubles posés directement dans la salle
	local furniture = roomModel:FindFirstChild("Furniture") -- Classique
	if furniture ~= nil then
		scan(furniture)
	end
	return spots
end

-- Couloir piégé : `redPerRow` dalles rouges par rangée, jamais les mêmes que la rangée d'avant (il faut zigzaguer), et le rocher qui attend au fond.
local function buildGauntlet(roomId: string, origin: Vector3, rng: Random, parent: Instance): Gauntlet
	local g = Temple.Gauntlet
	local function part(name: string, size: Vector3, position: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Size = size
		p.Position = position
		p.Color = color
		p.Parent = parent
		return p
	end
	local plates: { ArrowPlate } = {}
	local before = ""
	for _, z in g.rows do
		local columns: { number } = {}
		repeat
			columns = LabyrinthRules.pickTiles(rng, g.redPerRow, #g.plates)
			table.sort(columns)
		until table.concat(columns, ",") ~= before
		before = table.concat(columns, ",")
		for _, column in columns do
			local center = origin + Vector3.new(g.x + g.plates[column], g.floorY, z)
			local plate = part(
				"ArrowPlate",
				Vector3.new(g.plateSize, 0.5, g.plateSize),
				center + Vector3.new(0, 0.02, 0),
				Color3.fromRGB(194, 58, 53)
			)
			table.insert(plates, { part = plate, center = center, armedAt = 0 })
		end
	end
	local boulder = part(
		"Boulder",
		Vector3.one * g.boulderRadius * 2,
		origin + Vector3.new(g.x, g.floorY + g.boulderRadius, g.boulderFrom),
		Color3.fromRGB(140, 148, 130)
	)
	boulder.Shape = Enum.PartType.Ball
	return { roomId = roomId, plates = plates, boulder = boulder }
end

-- Pose les accessoires de l'expédition dans les salles cachées : un coffre (avec son invite à maintenir) dans chaque salle cachée qui en a un, et les dalles
-- de la salle piégée. Créés au départ, détruits à la libération (release) : le décor de base ne change pas.
function LabyrinthService.populate(
	model: Model,
	layout: LabyrinthRules.Layout,
	origin: Vector3,
	rng: Random,
	pieceCount: number,
	pieceStyle: string?
): Props
	local container = Instance.new("Folder")
	container.Name = "Props"
	local props: Props = { chests = {}, tiles = {}, plates = {}, gauntlet = nil }
	for _, room in layout.rooms do
		if room.kind == "gauntlet" then
			props.gauntlet = buildGauntlet(room.id, origin, rng, container)
		end
		if room.kind == "puzzle" then
			local center = LabyrinthRules.roomCenter(layout, room.id, origin)
			local size = Labyrinth.Puzzle.plateSize
			for _, side in { -1, 1 } do
				local part = Instance.new("Part")
				part.Name = "PuzzlePlate"
				part.Anchored = true
				part.CanCollide = false
				part.Size = Vector3.new(size, 0.4, size)
				part.Position = center + Vector3.new(side * Labyrinth.Puzzle.plateOffset, 0.2, 0)
				part.Parent = container
				local plate: Plate = { roomId = room.id, part = part, center = part.Position, litUntil = 0 }
				LabyrinthService.setPlateLook(plate, "off")
				table.insert(props.plates, plate)
			end
		end
		local config = (Labyrinth.Chests :: any)[room.kind]
		if room.kind ~= "treasure" and room.kind ~= "trap" then
			continue
		end
		local center = LabyrinthRules.roomCenter(layout, room.id, origin)
		if config ~= nil and config.fragments > 0 then
			local part = Instance.new("Part")
			part.Name = "Chest"
			part.Anchored = true
			part.Size = Vector3.new(5, 3.5, 3.5)
			part.Position = center + Vector3.new(0, 1.75, 0)
			part.Color = if room.kind == "treasure" then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(235, 140, 50)
			part.Material = Enum.Material.Metal
			part.Parent = container
			dressChest(part)
			local prompt = Instance.new("ProximityPrompt")
			prompt.HoldDuration = config.holdSeconds
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt:SetAttribute("Chest", room.kind)
			prompt.Parent = part
			table.insert(
				props.chests,
				{ roomId = room.id, kind = room.kind, part = part, prompt = prompt, opened = false }
			)
		end
		if room.kind == "trap" then
			for _, tileCenter in LabyrinthRules.trapTileCenters(center) do
				local part = Instance.new("Part")
				part.Name = "TrapTile"
				part.Anchored = true
				part.CanCollide = false
				part.Size = Vector3.new(Labyrinth.Trap.tileSize, 0.3, Labyrinth.Trap.tileSize)
				part.Position = tileCenter + Vector3.new(0, 0.15, 0)
				part.Parent = container
				local tile: Tile = { roomId = room.id, part = part, center = tileCenter, state = "idle", untilAt = 0 }
				LabyrinthService.setTileLook(tile, "idle")
				table.insert(props.tiles, tile)
			end
		end
	end
	-- Morceaux de la relique de la Fouille : `pieceCount` cachettes tirées AU HASARD (graine du serveur), toujours derrière un meuble (hidingSpots).
	-- Plan fixe (Classique) : dans les salles à fouiller. Égypte : une par salle de passage, hors du chemin du boss d'abord (LabyrinthRules.pieceRoomIds).
	-- Chacun est un coffre de kind « piece » (même invite, même vérification serveur, Fragments à la fin validée).
	if pieceCount > 0 then
		local function pick(n: number): number
			return rng:NextInteger(1, n)
		end
		local spots: { { roomId: string, position: Vector3 } } = {}
		local function spotsOf(roomId: string): { Vector3 }
			local roomModel = model:FindFirstChild("Room_" .. LabyrinthRules.cellId(layout.rooms[roomId]))
			local center = LabyrinthRules.roomCenter(layout, roomId, origin)
			return if roomModel ~= nil then hidingSpots(roomModel, center, layout.roomSize) else {}
		end
		for _, id in layout.order do
			local kind = layout.rooms[id].kind
			if layout.openRooms and (kind == "start" or kind == "search") then
				for _, position in spotsOf(id) do
					table.insert(spots, { roomId = id, position = position })
				end
			end
		end
		for index = #spots, 2, -1 do
			local other = pick(index)
			spots[index], spots[other] = spots[other], spots[index]
		end
		-- Temple du Serpent : un morceau par salle, à l'une de ses cachettes.
		for _, id in layout.order do
			local own = layout.rooms[id].pieceSpots
			if own ~= nil then
				table.insert(
					spots,
					{ roomId = id, position = LabyrinthRules.roomCenter(layout, id, origin) + own[pick(#own)] }
				)
			end
		end
		if #spots == 0 then
			for _, roomId in LabyrinthRules.pieceRoomIds(layout, pieceCount, pick) do
				local found = spotsOf(roomId)
				-- Décor sans meuble : dans un coin, jamais au milieu.
				local corner = LabyrinthRules.roomCenter(layout, roomId, origin)
					+ Vector3.new(layout.roomSize.X / 2 - 3, 0, layout.roomSize.Z / 2 - 3)
				table.insert(spots, {
					roomId = roomId,
					position = if #found > 0 then found[pick(#found)] else corner,
				})
			end
		end
		local config = Labyrinth.Chests.piece
		for index = 1, math.min(pieceCount, #spots) do
			local entry = spots[index]
			local part = Instance.new("Part")
			part.Name = "PaintingPiece"
			part.Anchored = true
			part.CanCollide = false
			part.Size = Vector3.new(3, 2.4, 0.5)
			part.Color = Color3.fromRGB(214, 168, 74)
			part.Material = Enum.Material.Metal
			part.CFrame = CFrame.new(entry.position + Vector3.new(0, 1.2, 0))
				* CFrame.Angles(0, rng:NextNumber() * math.pi * 2, math.rad(rng:NextInteger(-12, 12)))
			part.Parent = container
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 214, 120)
			glow.Range = 7
			glow.Brightness = 0.8
			glow.Shadows = false
			glow.Parent = part
			dressPiece(part, pieceStyle)
			local prompt = Instance.new("ProximityPrompt")
			prompt.HoldDuration = config.holdSeconds
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt:SetAttribute("Chest", "piece")
			prompt.Enabled = layout.rooms[entry.roomId].kind ~= "combat" -- gardé : il se prend une fois la salle vaincue
			prompt.Parent = part
			table.insert(
				props.chests,
				{ roomId = entry.roomId, kind = "piece", part = part, prompt = prompt, opened = false }
			)
		end
	end
	container.Parent = model
	return props
end

-- Ouvre (ou referme) la porte du plan entre deux salles. Une porte scellée n'est jamais ouverte.
function LabyrinthService.setDoor(model: Model, layout: LabyrinthRules.Layout, idA: string, idB: string, open: boolean)
	local corridor = model:FindFirstChild(LabyrinthRules.corridorName(layout, idA, idB))
	local door = if corridor ~= nil then corridor:FindFirstChild("Door") else nil
	if door ~= nil and door:IsA("BasePart") and door:GetAttribute("Sealed") ~= true then
		setDoorState(door, open)
	end
end

return LabyrinthService
