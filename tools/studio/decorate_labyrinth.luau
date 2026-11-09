-- À coller dans la barre de commande de Studio (mode ÉDITION, après tools/studio/build_labyrinth.luau) : habille les labyrinthes préconstruits (Workspace.Labyrinths) avec le décor 3D des
-- Fouilles d'Égypte (Config/ExpeditionDecor). Idempotent : retire l'ancien décor (pièces portant l'attribut « DecorPiece », dossiers « Decor_* », feux de torche) avant de reposer.
-- Ce que fait ce script :
--   * restyle le sable / la pierre des sols, murs, piliers, portes ;
--   * piliers : chapiteau et base en enfants du Pilier (le serveur les masque avec lui) ;
--   * torches : support mural + feu ;
--   * couloirs : portique à l'entrée de chaque porte, plaque décorée sur les deux faces de la Porte (enfants de la Porte : le serveur les estompe avec elle) ;
--   * salles : décor générique visible partout (bannières, frises, urnes, gravats) et dossiers Decor_<type> (start, hall, combat, boss, treasure, trap) MASQUÉS : LabyrinthService.prepare
--     montre celui du type tiré pour la salle. Aucune pièce ne collisionne (CanCollide = false) : le décor ne gêne ni les joueurs ni les passages.
-- Rien ici n'est dans git (le décor vit dans la place : Ctrl+S après exécution).

local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local Decor = require(RS.Shared.Config.ExpeditionDecor)
local Labyrinth = require(RS.Shared.Config.Labyrinth)

local root = workspace:FindFirstChild("Labyrinths")
assert(root ~= nil, "Workspace.Labyrinths est introuvable : lancer d'abord tools/studio/build_labyrinth.luau")

local SIZE = Labyrinth.Layout.roomSize
local INNER = SIZE.X / 2 - 1 -- face intérieure d'un mur (murs de 2 centrés sur +-25)

local SAND = Color3.fromRGB(178, 146, 98)
local WALL = Color3.fromRGB(150, 120, 82)
local PILLAR = Color3.fromRGB(190, 160, 112)
local DOORCOL = Color3.fromRGB(120, 88, 48)

-- Gabarits de maillages (un par pièce) -----------------------------------------------------------------------------------------------------------------------------------
local templates: { [string]: MeshPart } = {}
local function template(pieceName: string): MeshPart
	local cached = templates[pieceName]
	if cached ~= nil then
		return cached
	end
	local piece = Decor.Pieces[pieceName]
	assert(piece ~= nil, "pièce inconnue : " .. pieceName)
	local mesh = AssetService:CreateMeshPartAsync(Content.fromUri(piece.mesh))
	templates[pieceName] = mesh
	return mesh
end

local count = 0
local function put(parent: Instance, pieceName: string, cframe: CFrame, hidden: boolean?): MeshPart
	local piece = Decor.Pieces[pieceName]
	local mesh = template(pieceName):Clone()
	mesh.Name = pieceName
	mesh.Size = piece.size
	mesh.TextureID = Decor.texture
	mesh.Material = Enum.Material.SmoothPlastic
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.CastShadow = false
	mesh.Transparency = if hidden then 1 else 0
	mesh.CFrame = cframe
	mesh:SetAttribute("DecorPiece", true)
	mesh.Parent = parent
	count += 1
	return mesh
end

-- Nettoyage de l'ancien décor ---------------------------------------------------------------------------------------------------------------------------------------------
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("DecorPiece") == true then
		d:Destroy()
	end
end
for _, d in root:GetDescendants() do
	if
		(d:IsA("Folder") and string.sub(d.Name, 1, 6) == "Decor_")
		or (d:IsA("Fire") and d:GetAttribute("DecorFire") == true)
	then
		d:Destroy()
	end
end

-- Poses --------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function onFloor(
	parent: Instance,
	pieceName: string,
	center: Vector3,
	floorY: number,
	dx: number,
	dz: number,
	hidden: boolean?
)
	local piece = Decor.Pieces[pieceName]
	local position = Vector3.new(center.X + dx, floorY + piece.size.Y / 2, center.Z + dz)
	local target = Vector3.new(center.X, position.Y, center.Z)
	if (target - position).Magnitude < 0.01 then
		target = position + Vector3.new(0, 0, 1)
	end
	put(parent, pieceName, CFrame.lookAt(position, target), hidden)
end

local WALLS = {
	N = { out = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0) },
	S = { out = Vector3.new(0, 0, 1), along = Vector3.new(1, 0, 0) },
	E = { out = Vector3.new(1, 0, 0), along = Vector3.new(0, 0, 1) },
	W = { out = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, 1) },
}
local function onWall(
	parent: Instance,
	pieceName: string,
	center: Vector3,
	floorY: number,
	side: string,
	along: number,
	height: number
)
	local piece = Decor.Pieces[pieceName]
	local wall = WALLS[side]
	local position = center + wall.out * (INNER - piece.size.Z / 2) + wall.along * along
	position = Vector3.new(position.X, floorY + height + piece.size.Y / 2, position.Z)
	put(parent, pieceName, CFrame.lookAt(position, position - wall.out))
end

-- Décor propre à chaque type de salle : { pièce, dx, dz } (par rapport au centre), toujours tourné vers le centre de la salle.
local KIND_DECOR = {
	start = { { "obelisk", -18, 18 }, { "obelisk", 18, 18 }, { "brazier", -7, 21 }, { "brazier", 7, 21 } },
	hall = { { "sarcophagus", -21, -12 }, { "sarcophagus", 21, 12 }, { "urn", -21, 12 }, { "urn", 21, -12 } },
	combat = {
		{ "sarcophagus", -21, 12 },
		{ "sarcophagus", 21, -12 },
		{ "brazier", 21, 15 },
		{ "brazier", -21, -15 },
		{ "rubble", 14, 18 },
	},
	boss = {
		{ "dais", 0, -13 },
		{ "anubis_statue", -19, -15 },
		{ "anubis_statue", 19, -15 },
		{ "brazier", -6, -21 },
		{ "brazier", 6, -21 },
		{ "obelisk", -20, 20 },
		{ "obelisk", 20, 20 },
	},
	treasure = {
		{ "brazier", -8, 0 },
		{ "brazier", 8, 0 },
		{ "obelisk", -19, -19 },
		{ "obelisk", 19, -19 },
		{ "urn", -5, -5 },
		{ "urn", 5, -5 },
		{ "urn", -5, 5 },
		{ "urn", 5, 5 },
		{ "urn", 0, -7 },
		{ "urn", 0, 7 },
	},
	trap = { { "brazier", -22.3, -12 }, { "brazier", 22.3, -12 }, { "brazier", -22.3, 12 }, { "brazier", 22.3, 12 } },
}

local CORNERS = { { -20, -20 }, { 20, -20 }, { -20, 20 }, { 20, 20 } }

local function restyle(part: BasePart, color: Color3, material: Enum.Material)
	part.Color = color
	part.Material = material
end

local rooms, corridors = 0, 0
for _, lab in root:GetChildren() do
	if not (lab:IsA("Model") and string.sub(lab.Name, 1, 10) == "Labyrinth_") then
		continue
	end
	for _, child in lab:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		if string.sub(child.Name, 1, 5) == "Room_" then
			rooms += 1
			local floor = child:FindFirstChild("Floor") :: BasePart
			local center = floor.Position
			local floorY = floor.Position.Y + floor.Size.Y / 2
			restyle(floor, SAND, Enum.Material.Sandstone)
			-- Murs, piliers, torche
			for _, p in child:GetChildren() do
				if p:IsA("BasePart") then
					if string.sub(p.Name, 1, 4) == "Wall" then
						restyle(p, WALL, Enum.Material.Sandstone)
					elseif p.Name == "Pillar" then
						restyle(p, PILLAR, Enum.Material.Sandstone)
						-- chapiteau agrandi de 15 % et remonté : il recouvre le fût carré (ses coins dépasseraient du chapiteau d'origine)
						local cap = put(
							p,
							"pillar_cap",
							CFrame.new(p.Position.X, p.Position.Y + p.Size.Y / 2 - 0.37, p.Position.Z)
						)
						cap.Size = Decor.Pieces.pillar_cap.size * 1.15
						put(
							p,
							"pillar_base",
							CFrame.new(p.Position.X, floorY + Decor.Pieces.pillar_base.size.Y / 2, p.Position.Z)
						)
					elseif p.Name == "Torch" then
						local fire = Instance.new("Fire")
						fire.Size = 3.2
						fire.Heat = 6
						fire.Color = Color3.fromRGB(255, 150, 50)
						fire.SecondaryColor = Color3.fromRGB(220, 60, 30)
						fire:SetAttribute("DecorFire", true)
						fire.Parent = p
					end
				end
			end
			-- Décor générique (toujours visible)
			onWall(child, "torch_holder", center, floorY, "N", 0, 6.2)
			onWall(child, "banner", center, floorY, "N", -12, 4.2)
			onWall(child, "banner", center, floorY, "N", 12, 4.2)
			onWall(child, "banner", center, floorY, "S", -12, 4.2)
			onWall(child, "banner", center, floorY, "S", 12, 4.2)
			onWall(child, "frieze", center, floorY, "E", -14, 12.3)
			onWall(child, "frieze", center, floorY, "E", 14, 12.3)
			onWall(child, "frieze", center, floorY, "W", -14, 12.3)
			onWall(child, "frieze", center, floorY, "W", 14, 12.3)
			local pick = (math.floor(center.X / 10) + math.floor(center.Z / 10)) % 4 + 1
			for index, corner in CORNERS do
				if index == pick then
					onFloor(child, "rubble", center, floorY, corner[1], corner[2])
				else
					onFloor(child, "urn", center, floorY, corner[1], corner[2])
				end
			end
			-- Dossiers par type de salle (masqués : LabyrinthService.prepare montre celui du type tiré)
			for kind, list in KIND_DECOR do
				local folder = Instance.new("Folder")
				folder.Name = "Decor_" .. kind
				folder.Parent = child
				for _, entry in list do
					onFloor(folder, entry[1], center, floorY, entry[2], entry[3], true)
				end
			end
		elseif string.sub(child.Name, 1, 9) == "Corridor_" then
			corridors += 1
			local floor = child:FindFirstChild("Floor") :: BasePart
			local door = child:FindFirstChild("Door") :: BasePart
			restyle(floor, SAND, Enum.Material.Sandstone)
			for _, p in child:GetChildren() do
				if p:IsA("BasePart") and p.Name == "Wall" then
					restyle(p, WALL, Enum.Material.Sandstone)
				end
			end
			if door ~= nil then
				restyle(door, DOORCOL, Enum.Material.Sandstone)
				local floorY = floor.Position.Y + floor.Size.Y / 2
				local horizontal = door.Size.X < door.Size.Z -- porte mince en X : le couloir va d'ouest en est
				-- Plaque décorée sur les deux faces de la porte (enfants de la porte : ils suivent son ouverture)
				local normal = if horizontal then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
				local half = (if horizontal then door.Size.X else door.Size.Z) / 2
				for _, sign in { -1, 1 } do
					local artPosition = door.Position + normal * sign * (half + Decor.Pieces.door_art.size.Z / 2)
					put(door, "door_art", CFrame.lookAt(artPosition, artPosition + normal * sign))
				end
				-- Portique (statique) autour de la porte
				local gate = Decor.Pieces.gate_frame
				local gatePosition = Vector3.new(door.Position.X, floorY + gate.size.Y / 2, door.Position.Z)
				local look = if horizontal then Vector3.new(0, 0, 1) else Vector3.new(0, 0, 1)
				put(
					child,
					"gate_frame",
					CFrame.lookAt(gatePosition, gatePosition + look)
						* (if horizontal then CFrame.Angles(0, math.rad(90), 0) else CFrame.new())
				)
			end
		end
		if (rooms + corridors) % 6 == 0 then
			task.wait() -- rend la main à Studio régulièrement (des milliers de pièces à poser)
		end
	end
end

return rooms .. " salles et " .. corridors .. " couloirs décorés, " .. count .. " pièces de décor posées"
