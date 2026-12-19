-- À coller dans la barre de commande de Studio (mode ÉDITION) : prépare la place pour le Gouffre (refonte 2026-12-19, docs/REFONTE_2026-12-19.md).
-- 1. Pose « PitOrigin » (pièce invisible au centre de la plaza, au niveau du sol) : PitService et PitView y accrochent la grille.
-- 2. Construit l'enveloppe « PitShell » : un mur circulaire et un fond, pour qu'aucun joueur ne sorte de la grille sous la plaza.
-- 3. Perce le sol de la plaza au-dessus du Gouffre (SubtractAsync sur les grandes pièces, suppression des petites) ; le rapport liste ce qui a changé.
-- 4. Pousse la Faille des Fouilles (Workspace.Portal) au bord du Gouffre : elle deviendra l'entrée du Tombeau.
-- Les blocs eux-mêmes ne sont PAS dans la place : chaque client les dessine à partir de la graine du serveur.
-- Idempotent pour 1, 2 et 4 (ne refait rien si c'est déjà là). Ctrl+S ensuite, et garder une copie de la place AVANT (le sol est modifié).
-- ÉCRIT SANS STUDIO : lire le rapport affiché à la fin.

local BLOCK = 4 -- Config/Pit.Grid.blockSize
local RADIUS_BLOCKS = 6 -- Config/Pit.Grid.radius
local DEPTH_BLOCKS = 22 -- PitRules.depth (somme des rangées de Config/Pit.Layers)
local HOLE_RADIUS = (RADIUS_BLOCKS + 0.75) * BLOCK -- rayon du trou dans le sol (studs), un peu plus large que la grille
local WALL_RADIUS = (RADIUS_BLOCKS + 1) * BLOCK
local PORTAL_OFFSET = Vector3.new(0, 0, -(HOLE_RADIUS + 9)) -- la Faille au bord nord du Gouffre, entre le trou et l'anneau du tapis (rayon 55)

local report = {}
local function say(line)
	table.insert(report, line)
end

-- Niveau du sol au centre (on ignore la Faille, le tapis et ce que ce script a déjà posé).
local ignore = {}
for _, name in { "Portal", "PitShell", "PitOrigin", "PitBlocks", "Rotunda" } do
	local found = workspace:FindFirstChild(name)
	if found then
		table.insert(ignore, found)
	end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = ignore
-- Le rayon part JUSTE au-dessus du sol : parti de y = 300, il touchait le dôme de la Rotonde (vu en Studio le 2026-12-19).
local hit = workspace:Raycast(Vector3.new(0, 20, 0), Vector3.new(0, -100, 0), params)
local groundY = if hit then hit.Position.Y else 0
say(("sol au centre : y = %.2f (%s)"):format(groundY, if hit then hit.Instance:GetFullName() else "aucune pièce, 0 par défaut"))

-- 1. Repère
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
	say("PitOrigin posé")
else
	say("PitOrigin existait déjà : " .. tostring(origin.Position))
end
local top = origin.Position.Y
local bottom = top - DEPTH_BLOCKS * BLOCK

-- 2. Enveloppe : 32 pans de mur + un fond, couleur roche sombre, sans ombre (mobile).
if workspace:FindFirstChild("PitShell") == nil then
	local shell = Instance.new("Model")
	shell.Name = "PitShell"
	local segments = 32
	local height = DEPTH_BLOCKS * BLOCK + BLOCK
	local width = 2 * math.pi * WALL_RADIUS / segments + 1
	for i = 0, segments - 1 do
		local angle = (i + 0.5) / segments * 2 * math.pi
		local wall = Instance.new("Part")
		wall.Name = "Wall" .. i
		wall.Anchored = true
		wall.CastShadow = false
		wall.Material = Enum.Material.Slate
		wall.Color = Color3.fromRGB(60, 52, 48)
		wall.Size = Vector3.new(width, height, 2)
		wall.CFrame = CFrame.new(Vector3.new(0, top - height / 2, 0))
			* CFrame.Angles(0, -angle + math.pi / 2, 0)
			* CFrame.new(0, 0, -WALL_RADIUS - 1)
		wall.Parent = shell
	end
	local floor = Instance.new("Part")
	floor.Name = "Bottom"
	floor.Shape = Enum.PartType.Cylinder
	floor.Anchored = true
	floor.CastShadow = false
	floor.Material = Enum.Material.Slate
	floor.Color = Color3.fromRGB(40, 34, 32)
	floor.Size = Vector3.new(2, WALL_RADIUS * 2 + 4, WALL_RADIUS * 2 + 4)
	floor.CFrame = CFrame.new(0, bottom - 1, 0) * CFrame.Angles(0, 0, math.pi / 2)
	floor.Parent = shell
	shell.Parent = workspace
	say(("PitShell construit : mur de rayon %d, fond à y = %.1f"):format(WALL_RADIUS, bottom))
end

-- 3. Trou dans le sol : toutes les pièces qui touchent la tranche de sol au-dessus du Gouffre.
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = ignore
local slab = workspace:GetPartBoundsInBox(
	CFrame.new(0, top - 0.5, 0),
	Vector3.new(HOLE_RADIUS * 2, 3, HOLE_RADIUS * 2),
	overlap
)
-- Les pièces d'origine ne sont jamais détruites : elles vont dans ServerStorage.PitFloorBackup (pour revenir en arrière).
local backup = game:GetService("ServerStorage"):FindFirstChild("PitFloorBackup")
if backup == nil then
	backup = Instance.new("Folder")
	backup.Name = "PitFloorBackup"
	backup.Parent = game:GetService("ServerStorage")
end
local function stash(part)
	part:SetAttribute("OriginalParent", part.Parent:GetFullName())
	part.Parent = backup
end
local cutter = Instance.new("Part")
cutter.Shape = Enum.PartType.Cylinder
cutter.Anchored = true
cutter.Size = Vector3.new(40, HOLE_RADIUS * 2, HOLE_RADIUS * 2)
cutter.CFrame = CFrame.new(0, top, 0) * CFrame.Angles(0, 0, math.pi / 2)
local removed, cut, kept = 0, 0, 0
for _, part in slab do
	if part:IsA("BasePart") and part.Anchored and part.Parent ~= nil then
		local flat = Vector3.new(part.Position.X, 0, part.Position.Z)
		local biggest = math.max(part.Size.X, part.Size.Z)
		if flat.Magnitude + biggest / 2 <= HOLE_RADIUS + 1 then
			stash(part) -- entièrement au-dessus du trou
			removed += 1
		elseif part:IsA("Part") or part:IsA("UnionOperation") or part:IsA("MeshPart") then
			local ok, result = pcall(function()
				return part:SubtractAsync({ cutter }, Enum.CollisionFidelity.PreciseConvexDecomposition)
			end)
			if ok and result then
				result.Name = part.Name
				result.Anchored = true
				-- Textures et décalques ne suivent pas une découpe : on en met une copie sur la pièce percée.
				for _, child in part:GetChildren() do
					if child:IsA("Texture") or child:IsA("Decal") or child:IsA("SurfaceAppearance") then
						child:Clone().Parent = result
					end
				end
				result.Parent = part.Parent
				stash(part)
				cut += 1
			else
				kept += 1
				say("NON percé (à faire à la main) : " .. part:GetFullName() .. " : " .. tostring(result))
			end
		end
	end
end
cutter:Destroy()
say(("sol : %d pièces retirées, %d percées, %d gardées"):format(removed, cut, kept))

-- 4. La Faille au bord du Gouffre.
local portal = workspace:FindFirstChild("Portal")
if portal and portal:IsA("Model") then
	if portal:GetAttribute("MovedForPit") ~= true then
		portal:PivotTo(portal:GetPivot() + PORTAL_OFFSET)
		portal:SetAttribute("MovedForPit", true)
		say("Faille déplacée au bord nord du Gouffre")
	end
else
	say("pas de Workspace.Portal (rien à déplacer)")
end

return table.concat(report, "\n")
