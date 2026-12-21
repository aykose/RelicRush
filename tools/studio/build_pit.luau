-- À coller dans la barre de commande de Studio (mode ÉDITION) : prépare la place pour le Gouffre (refonte 2026-12-19, docs/REFONTE_2026-12-19.md).
-- Version vérifiée en Studio le 2026-12-19 (la première, écrite sans Studio, visait le dôme et laissait un trou polygonal).
--
-- Ce que fait le script :
-- 1. Pose « PitOrigin » au centre, au niveau du sol (Baseplate, y = 0). PitService et PitView y accrochent la grille de blocs.
-- 2. Construit « PitShell » : 32 pans de paroi ÉPAIS (face intérieure ronde à 26,8 studs, dessus au niveau du sol jusqu'à 44,8) et un fond.
--    2b. Bouche les fentes entre la grille en escalier et la paroi ronde (PitShell.Fill).
-- 3. Remplace la Baseplate (le vrai sol porteur) par 4 rectangles autour d'un trou carré de 62 x 62 : les parois épaisses remplissent les coins.
--    (Une découpe CSG ronde donne un polygone grossier qui mordait sur les blocs.)
-- 4. Perce les disques fins du parquet de la Rotonde (Rotunda.Floor, CanQuery = false, purement visuels) au rayon 27.
-- 5. Ouvre la corde (Rotunda.Decor.Ropes) au nord, au sud, à l'est et à l'ouest.
-- 6. Place la Faille (Workspace.Portal) au bord nord, tournée vers le Gouffre, socle réduit pour ne pas mordre sur le tapis.
-- 7. Habille le bord : lèvre de laiton (cache le bord polygonal du parquet) et 4 lanternes aux diagonales (« PitDecor »).
-- Rien n'est détruit : toute pièce retirée va dans ServerStorage.PitFloorBackup (attribut OriginalParent). Idempotent.
-- 2026-12-21 : tout se calcule à partir de GRID_RADIUS (Config/Pit.Grid.radius). Si le rayon change, la coque, la Baseplate, le parquet
-- et la lèvre faits pour l'ancien rayon sont rangés dans la sauvegarde puis refaits ; la corde, alors dans le trou, est rangée aussi.
-- La Faille (Workspace.Portal) n'est pas déplacée : elle est retirée au lancement tant que Settings.Features.riftEntry = false.
-- Les blocs ne sont PAS dans la place : chaque client les dessine à partir de la graine du serveur.

local ServerStorage = game:GetService("ServerStorage")

local DEPTH_BLOCKS = 36 -- PitRules.depth (somme des rangées de Config/Pit.Layers ; 22 -> 28 -> 36 le 2026-12-21)
local BLOCK = 4 -- Config/Pit.Grid.blockSize
local GRID_RADIUS = 9 -- Config/Pit.Grid.radius (6 -> 9 le 2026-12-21)
local BLOCKS_EDGE = GRID_RADIUS * BLOCK + BLOCK / 2 -- bord extérieur des blocs les plus loin (26 au rayon 6, 38 au rayon 9)
local HOLE = BLOCKS_EDGE + 1 -- rayon du trou visible
local WALL_INNER, WALL_THICK, SEGMENTS = BLOCKS_EDGE + 0.8, 18, 32
-- Demi-côté du trou carré dans la Baseplate : les parois épaisses (jusqu'à WALL_INNER + WALL_THICK) en couvrent les coins.
local SQUARE = math.ceil(HOLE)
assert(SQUARE * math.sqrt(2) < WALL_INNER + WALL_THICK, "parois trop minces pour couvrir les coins du trou carré")
local PORTAL_Z = -38.5 -- la Faille entre la corde (rayon 30) et le tapis (rayon 47)

local report = {}
local function say(line)
	table.insert(report, line)
end

local backup = ServerStorage:FindFirstChild("PitFloorBackup")
if backup == nil then
	backup = Instance.new("Folder")
	backup.Name = "PitFloorBackup"
	backup.Parent = ServerStorage
end
local function stash(part)
	part:SetAttribute("OriginalParent", part.Parent:GetFullName())
	part.Parent = backup
end

-- 1. Repère (sol porteur = Baseplate, dessus à y = 0)
local base = workspace:FindFirstChild("Baseplate")
local groundY = 0
if base and base:IsA("BasePart") then
	groundY = base.Position.Y + base.Size.Y / 2
end
local origin = workspace:FindFirstChild("PitOrigin")
if origin == nil then
	origin = Instance.new("Part")
	origin.Name = "PitOrigin"
	origin.Anchored = true
	origin.CanCollide = false
	origin.CanQuery = false
	origin.CanTouch = false
	origin.Transparency = 1
	origin.Size = Vector3.new(1, 1, 1)
	origin.Position = Vector3.new(0, groundY, 0)
	origin.Parent = workspace
	say("PitOrigin posé à y = " .. groundY)
end
local top = origin.Position.Y
local bottom = top - DEPTH_BLOCKS * BLOCK

-- 2. Parois épaisses + fond. Coque faite pour un autre rayon (ou sans attribut : rayon 6) : rangée, puis refaite.
local oldShell = workspace:FindFirstChild("PitShell")
if oldShell ~= nil and oldShell:GetAttribute("GridRadius") ~= GRID_RADIUS then
	stash(oldShell)
	say("ancienne coque rangée (rayon " .. tostring(oldShell:GetAttribute("GridRadius") or 6) .. ")")
end
if workspace:FindFirstChild("PitShell") == nil then
	local shell = Instance.new("Model")
	shell.Name = "PitShell"
	shell:SetAttribute("GridRadius", GRID_RADIUS)
	local height = DEPTH_BLOCKS * BLOCK + BLOCK
	local center = WALL_INNER + WALL_THICK / 2
	local width = 2 * math.pi * (WALL_INNER + WALL_THICK) / SEGMENTS + 1
	for i = 0, SEGMENTS - 1 do
		local angle = (i + 0.5) / SEGMENTS * 2 * math.pi
		local wall = Instance.new("Part")
		wall.Name = "Wall" .. i
		wall.Anchored = true
		wall.CastShadow = false
		wall.Material = Enum.Material.Rock
		wall.Color = Color3.fromRGB(78, 58, 42)
		wall.Size = Vector3.new(width, height, WALL_THICK)
		wall.CFrame = CFrame.new(0, top - height / 2, 0)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)
			* CFrame.new(0, 0, -center)
		wall.Parent = shell
	end
	local floor = Instance.new("Part")
	floor.Name = "Bottom"
	floor.Shape = Enum.PartType.Cylinder
	floor.Anchored = true
	floor.CastShadow = false
	floor.Material = Enum.Material.Rock
	floor.Color = Color3.fromRGB(45, 34, 28)
	floor.Size = Vector3.new(2, (WALL_INNER + 2) * 2, (WALL_INNER + 2) * 2)
	floor.CFrame = CFrame.new(0, bottom - 1, 0) * CFrame.Angles(0, 0, math.pi / 2)
	floor.Parent = shell
	shell.Parent = workspace
	say(("PitShell construit, fond à y = %.1f"):format(bottom))
end

-- 2b. Bouchons (2026-12-20) : la grille de blocs est ronde « en escalier » (colonnes x² + z² <= rayon², blocs de 4), la paroi est un cercle à
-- WALL_INNER studs. Entre les marches et la paroi, il restait des fentes de quelques studs sur toute la profondeur : on tombait jusqu'au fond.
-- Une colonne de roche pleine par case hors de la grille qui touche le disque de la paroi.
local shellModel = workspace:FindFirstChild("PitShell")
if shellModel ~= nil and shellModel:FindFirstChild("Fill") == nil then
	local fill = Instance.new("Model")
	fill.Name = "Fill"
	local height = DEPTH_BLOCKS * BLOCK
	local count = 0
	local reach = math.ceil(WALL_INNER / BLOCK) + 1
	for x = -reach, reach do
		for z = -reach, reach do
			if x * x + z * z > GRID_RADIUS * GRID_RADIUS then
				-- point de la case le plus proche du centre : si la case entame le disque de la paroi, on la bouche
				local nx = math.max(math.abs(x) * BLOCK - BLOCK / 2, 0)
				local nz = math.max(math.abs(z) * BLOCK - BLOCK / 2, 0)
				if nx * nx + nz * nz < WALL_INNER * WALL_INNER then
					local col = Instance.new("Part")
					col.Name = ("Fill_%d_%d"):format(x, z)
					col.Anchored = true
					col.CastShadow = false
					col.Material = Enum.Material.Rock
					col.Color = Color3.fromRGB(78, 58, 42)
					col.Size = Vector3.new(BLOCK, height, BLOCK)
					col.Position = Vector3.new(x * BLOCK, top - height / 2, z * BLOCK)
					col.Parent = fill
					count += 1
				end
			end
		end
	end
	fill.Parent = shellModel
	say(("Bouchons : %d colonnes entre la grille et la paroi"):format(count))
end

-- 2c. Profondeur changée (2026-12-21 : 22 -> 28 rangées) : parois, fond et bouchons DÉJÀ construits sont mis à la bonne hauteur.
-- Sans effet s'ils ont déjà la bonne taille (idempotent).
if shellModel ~= nil then
	local resized = 0
	local wallHeight = DEPTH_BLOCKS * BLOCK + BLOCK
	for _, part in shellModel:GetDescendants() do
		if part:IsA("BasePart") then
			local wanted: number? = nil
			if string.sub(part.Name, 1, 4) == "Wall" then
				wanted = wallHeight
			elseif string.sub(part.Name, 1, 5) == "Fill_" then
				wanted = DEPTH_BLOCKS * BLOCK
			end
			if wanted ~= nil and math.abs(part.Size.Y - wanted) > 0.01 then
				local rotation = part.CFrame.Rotation
				part.Size = Vector3.new(part.Size.X, wanted, part.Size.Z)
				part.CFrame = CFrame.new(part.Position.X, top - wanted / 2, part.Position.Z) * rotation
				resized += 1
			elseif part.Name == "Bottom" and math.abs(part.Position.Y - (bottom - 1)) > 0.01 then
				part.CFrame = CFrame.new(part.Position.X, bottom - 1, part.Position.Z) * part.CFrame.Rotation
				resized += 1
			end
		end
	end
	if resized > 0 then
		say(("Profondeur %d rangées : %d pièces de la coque ajustées, fond à y = %.1f"):format(DEPTH_BLOCKS, resized, bottom))
	end
end

-- 3. Baseplate en 4 rectangles. Déjà découpée pour un autre trou : le modèle est rangé et on repart de l'originale (dans la sauvegarde).
if base ~= nil and base:IsA("Model") and base:GetAttribute("Square") ~= SQUARE then
	local original = backup:FindFirstChild("Baseplate")
	if original ~= nil and original:IsA("BasePart") then
		stash(base)
		say("Baseplate découpée pour l'ancien trou rangée")
		base = original:Clone()
	end
end
if base and base:IsA("Part") then
	local cf, half, h = base.CFrame, base.Size / 2, base.Size.Y
	local pieces = {
		{ "Baseplate_N", -half.X, half.X, -half.Z, -SQUARE },
		{ "Baseplate_S", -half.X, half.X, SQUARE, half.Z },
		{ "Baseplate_W", -half.X, -SQUARE, -SQUARE, SQUARE },
		{ "Baseplate_E", SQUARE, half.X, -SQUARE, SQUARE },
	}
	local model = Instance.new("Model")
	model.Name = "Baseplate"
	model:SetAttribute("Square", SQUARE)
	for _, p in pieces do
		local part = base:Clone()
		part.Name = p[1]
		part.Size = Vector3.new(p[3] - p[2], h, p[5] - p[4])
		part.CFrame = CFrame.new(cf.X + (p[2] + p[3]) / 2, cf.Y, cf.Z + (p[4] + p[5]) / 2)
		part.Parent = model
	end
	if base.Parent == workspace then
		stash(base) -- la toute première fois ; sinon `base` est une copie de l'originale, déjà dans la sauvegarde
	end
	model.Parent = workspace
	say("Baseplate remplacée par 4 rectangles (trou carré de " .. SQUARE * 2 .. ")")
end

-- 4. Parquet de la Rotonde (disques fins centrés)
local rotunda = workspace:FindFirstChild("Rotunda")
local rotundaFloor = rotunda and rotunda:FindFirstChild("Floor")
-- Rayon déjà percé : attribut CutRadius (avant le 2026-12-21, CutForPit = true voulait dire 27).
local cutRadius = rotundaFloor and (rotundaFloor:GetAttribute("CutRadius") or (rotundaFloor:GetAttribute("CutForPit") and 27) or 0)
if rotundaFloor and cutRadius < HOLE then
	local cutter = Instance.new("Part")
	cutter.Shape = Enum.PartType.Cylinder
	cutter.Anchored = true
	cutter.Size = Vector3.new(20, HOLE * 2, HOLE * 2)
	cutter.CFrame = CFrame.new(0, top, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local n = 0
	for _, part in rotundaFloor:GetChildren() do
		if
			part:IsA("BasePart") -- Part, ou disque déjà percé à un rayon plus petit (PartOperation)
			and Vector2.new(part.Position.X, part.Position.Z).Magnitude < 1
			and part.Size.Y > HOLE * 2
		then
			local ok, result = pcall(function()
				return part:SubtractAsync({ cutter }, Enum.CollisionFidelity.Box)
			end)
			if ok and result then
				result.Name = part.Name
				result.Anchored = true
				result.CanQuery = part.CanQuery
				result.CanCollide = part.CanCollide
				result.CanTouch = part.CanTouch
				result.CastShadow = part.CastShadow
				for _, child in part:GetChildren() do
					child:Clone().Parent = result
				end
				result.Parent = part.Parent
				stash(part)
				n += 1
			end
			task.wait()
		end
	end
	cutter:Destroy()
	rotundaFloor:SetAttribute("CutForPit", true)
	rotundaFloor:SetAttribute("CutRadius", HOLE)
	say("parquet percé : " .. n .. " disques")
end

-- 5. Corde autour du trou (rayon 30). Au rayon 6 : passages ouverts au nord, au sud, à l'est et à l'ouest. Si le trou l'atteint
-- (rayon 9 : trou à 39), elle est rangée en entier : entre la lèvre et le tapis (46), il ne reste que la place de marcher.
local decor = rotunda and rotunda:FindFirstChild("Decor")
local ropes = decor and decor:FindFirstChild("Ropes")
if ropes then
	local n = 0
	for _, p in ropes:GetDescendants() do
		if p:IsA("BasePart") and p.Parent ~= nil then
			local x, z = p.Position.X, p.Position.Z
			local inHole = Vector2.new(x, z).Magnitude < HOLE + 4
			local gap = p.Size.Z > 5 and ((math.abs(z) > 28 and math.abs(x) < 6) or (math.abs(x) > 28 and math.abs(z) < 6))
			if inHole or gap then
				stash(p)
				n += 1
			end
		end
	end
	if n > 0 then
		say("corde : " .. n .. " pièces rangées")
	end
end

-- 6. La Faille au bord nord, tournée vers le Gouffre
local portal = workspace:FindFirstChild("Portal")
if portal and portal:IsA("Model") and portal:GetAttribute("PlacedForPit") ~= true then
	local pivot = portal:GetPivot()
	portal:PivotTo(CFrame.new(0, pivot.Position.Y, PORTAL_Z) * CFrame.Angles(0, math.rad(90), 0) * pivot.Rotation)
	local portalBase = portal:FindFirstChild("Base")
	if portalBase and portalBase:IsA("BasePart") then
		local cf = portalBase.CFrame
		portalBase.Size = Vector3.new(10, portalBase.Size.Y, 29)
		portalBase.CFrame = cf
	end
	portal:SetAttribute("PlacedForPit", true)
	say("Faille placée au bord nord")
end

-- 7. Lèvre de laiton et lanternes (ajoutées le 2026-12-19 après un test en Play : le bord polygonal du parquet se voyait en gris).
-- La lèvre va de HOLE - 1,4 à HOLE + 1,6 et de y 0,02 à 1,52 : elle surplombe un peu les blocs (CanQuery = false, les clics la traversent).
local oldDecor = workspace:FindFirstChild("PitDecor")
if oldDecor ~= nil and oldDecor:GetAttribute("GridRadius") ~= GRID_RADIUS then
	stash(oldDecor)
	say("ancienne lèvre rangée")
end
if workspace:FindFirstChild("PitDecor") == nil then
	local decor = Instance.new("Model")
	decor.Name = "PitDecor"
	decor:SetAttribute("GridRadius", GRID_RADIUS)
	local BRASS = Color3.fromRGB(201, 162, 74)
	local DARK = Color3.fromRGB(60, 44, 30)
	local function part(props)
		local made = Instance.new("Part")
		made.Anchored = true
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		for key, value in props do
			made[key] = value
		end
		made.Parent = decor
		return made
	end
	local inner, outer = HOLE - 1.4, HOLE + 1.6
	local count = math.ceil(48 * outer / 28.6) -- même longueur de segment qu'au rayon 6
	local middle = (inner + outer) / 2
	local length = 2 * math.pi * outer / count + 0.1
	for i = 0, count - 1 do
		local angle = (i + 0.5) / count * 2 * math.pi
		local position = Vector3.new(math.cos(angle) * middle, 0.77, math.sin(angle) * middle)
		part({
			Name = "Rim",
			Size = Vector3.new(length, 1.5, outer - inner),
			CFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0)),
			Material = Enum.Material.SmoothPlastic,
			Color = BRASS,
			CanQuery = false,
		})
	end
	local FLOOR = 1.1 -- dessus du parquet visible de la Rotonde
	for i = 0, 3 do
		local angle = math.rad(45 + i * 90)
		local base = Vector3.new(math.cos(angle) * (outer + 2.4), FLOOR, math.sin(angle) * (outer + 2.4))
		local sideways = CFrame.Angles(0, 0, math.rad(90))
		part({
			Name = "LanternFoot",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, 2.2, 2.2),
			CFrame = CFrame.new(base + Vector3.new(0, 0.3, 0)) * sideways,
			Material = Enum.Material.Metal,
			Color = DARK,
		})
		part({
			Name = "LanternPost",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(7, 0.6, 0.6),
			CFrame = CFrame.new(base + Vector3.new(0, 3.8, 0)) * sideways,
			Material = Enum.Material.Metal,
			Color = DARK,
		})
		part({
			Name = "LanternCage",
			Size = Vector3.new(1.5, 1.8, 1.5),
			CFrame = CFrame.new(base + Vector3.new(0, 8.1, 0)),
			Material = Enum.Material.Metal,
			Color = BRASS,
			Transparency = 0.55,
		})
		local flame = part({
			Name = "LanternFlame",
			Size = Vector3.new(1, 1.3, 1),
			CFrame = CFrame.new(base + Vector3.new(0, 8.1, 0)),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 170, 70),
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		part({
			Name = "LanternCap",
			Size = Vector3.new(1.9, 0.35, 1.9),
			CFrame = CFrame.new(base + Vector3.new(0, 9.15, 0)),
			Material = Enum.Material.Metal,
			Color = DARK,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 100)
		light.Range = 20
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = flame
	end
	decor:SetAttribute("PlacedForPit", true)
	decor.Parent = workspace
	say("Lèvre de laiton et 4 lanternes posées (PitDecor)")
end

return table.concat(report, "\n")
