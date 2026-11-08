-- Construit la ROTONDE : la grande galerie couverte qui enferme toute la carte (idée de l'utilisateur, 2026-11-08). La disposition ne change pas (musées en cercle au rayon ~158, tapis et Faille
-- au centre) ; on ajoute seulement une enveloppe : mur d'enceinte, colonnes entre les musées, fenêtres lumineuses, dôme à caissons dorés avec oculus, lustre central et éclairage intérieur.
-- Style « Déco costaud » (bleu nuit, or, turquoise, cornaline). À exécuter en mode ÉDITION (execute_luau, datamodel Edit). Idempotent : supprime l'ancienne rotonde puis la reconstruit.
-- Le résultat vit dans la place Studio (Workspace.Rotunda) : Ctrl+S pour le garder. Les paramètres sont en tête de fichier.

local Lighting = game:GetService("Lighting")

local R = 215 -- rayon du mur d'enceinte (axe)
local WALL_H = 58 -- hauteur du mur
local WALL_T = 6 -- épaisseur du mur
local WALL_N = 64 -- nombre de segments du mur
local DOME_H = 62 -- hauteur du dôme au-dessus du mur
local DOME_TIERS = 9 -- anneaux du dôme
local DOME_N = 40 -- segments par anneau
local COLUMN_COUNT = 12
local COLUMN_R = 206 -- rayon des colonnes (juste à l'intérieur du mur)

local NAVY = Color3.fromRGB(18, 38, 66)
local NAVY_DARK = Color3.fromRGB(10, 22, 40)
local GOLD = Color3.fromRGB(217, 162, 74)
local GOLD_DARK = Color3.fromRGB(168, 119, 20)
local TEAL = Color3.fromRGB(31, 160, 144)
local CARNELIAN = Color3.fromRGB(192, 64, 42)
local MARBLE = Color3.fromRGB(226, 228, 236)

local old = workspace:FindFirstChild("Rotunda")
if old ~= nil then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "Rotunda"

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end
local walls, columns, windows, banners, dome, chandelier = folder("Walls"), folder("Columns"), folder("Windows"), folder("Banners"), folder("Dome"), folder("Chandelier")

local count = 0
local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	count += 1
	return p
end

local function ringPos(radius: number, angle: number, y: number): Vector3
	return Vector3.new(radius * math.cos(angle), y, radius * math.sin(angle))
end

-- Pose un élément tangent au cercle (son X suit la tangente, son Z regarde le centre).
local function tangent(radius: number, angle: number, y: number): CFrame
	local pos = ringPos(radius, angle, y)
	return CFrame.lookAt(pos, Vector3.new(0, y, 0))
end

-- 1. Mur d'enceinte : mur plein (collision), soubassement d'or, frise turquoise, corniche d'or.
local segLength = 2 * R * math.sin(math.pi / WALL_N) + 1
for i = 0, WALL_N - 1 do
	local a = (i + 0.5) * 2 * math.pi / WALL_N
	part(walls, Vector3.new(segLength, WALL_H, WALL_T), tangent(R, a, WALL_H / 2), NAVY, Enum.Material.SmoothPlastic, true)
	part(walls, Vector3.new(segLength, 4, WALL_T + 1.5), tangent(R - 0.5, a, 2), GOLD, Enum.Material.Metal)
	part(walls, Vector3.new(segLength, 3, WALL_T + 1), tangent(R - 0.5, a, WALL_H - 9), TEAL, Enum.Material.SmoothPlastic)
	part(walls, Vector3.new(segLength, 2, WALL_T + 1), tangent(R - 0.5, a, WALL_H - 6.5), GOLD_DARK, Enum.Material.Metal)
	part(walls, Vector3.new(segLength, 4, WALL_T + 3), tangent(R - 1.5, a, WALL_H - 2), GOLD, Enum.Material.Metal)
end

-- 2. Colonnes : une entre chaque paire de musées (les musées sont à 0°, 30°, 60°... les colonnes à 15°, 45°...).
for k = 0, COLUMN_COUNT - 1 do
	local a = math.rad(15 + k * 360 / COLUMN_COUNT)
	local base = ringPos(COLUMN_R, a, 0)
	local function upright(size: Vector3, y: number, color: Color3, material: Enum.Material?)
		return part(columns, size, CFrame.new(base.X, y, base.Z) * CFrame.Angles(0, -a, 0), color, material, true)
	end
	upright(Vector3.new(11, 3, 11), 1.5, GOLD, Enum.Material.Metal) -- socle
	upright(Vector3.new(9, 2, 9), 4, MARBLE)
	local shaft = Instance.new("Part")
	shaft.Anchored = true
	shaft.CanCollide = true
	shaft.CastShadow = false
	shaft.Shape = Enum.PartType.Cylinder
	shaft.Size = Vector3.new(WALL_H - 14, 6, 6) -- hauteur sur X (cylindre couché) -> redressé par la rotation
	shaft.CFrame = CFrame.new(base.X, 5 + (WALL_H - 14) / 2, base.Z) * CFrame.Angles(0, 0, math.pi / 2)
	shaft.Color = MARBLE
	shaft.Material = Enum.Material.Marble
	shaft.Parent = columns
	count += 1
	-- bagues d'or le long du fût (cannelures stylisées)
	for _, y in { 14, 30, 46 } do
		local ring = Instance.new("Part")
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(1.6, 6.8, 6.8)
		ring.CFrame = CFrame.new(base.X, y, base.Z) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Color = GOLD
		ring.Material = Enum.Material.Metal
		ring.Parent = columns
		count += 1
	end
	upright(Vector3.new(11, 3, 11), WALL_H - 8.5, GOLD, Enum.Material.Metal) -- chapiteau
	upright(Vector3.new(14, 3, 14), WALL_H - 5.5, MARBLE)
	upright(Vector3.new(16, 2, 16), WALL_H - 3.5, GOLD, Enum.Material.Metal)
end

-- 3. Fenêtres lumineuses : une derrière chaque musée (dans l'axe du musée), verre turquoise et cadre d'or.
for k = 0, 11 do
	local a = math.rad(k * 30)
	local cf = tangent(R - WALL_T / 2 - 0.4, a, 30)
	part(windows, Vector3.new(15, 30, 0.6), cf, TEAL, Enum.Material.Neon).Transparency = 0.12
	for _, side in { -1, 1 } do
		part(windows, Vector3.new(1.4, 32, 1.2), cf * CFrame.new(side * 8, 0, 0.2), GOLD, Enum.Material.Metal)
	end
	part(windows, Vector3.new(17.4, 1.4, 1.2), cf * CFrame.new(0, 16, 0.2), GOLD, Enum.Material.Metal)
	part(windows, Vector3.new(17.4, 1.4, 1.2), cf * CFrame.new(0, -16, 0.2), GOLD, Enum.Material.Metal)
	part(windows, Vector3.new(0.8, 30, 0.8), cf * CFrame.new(0, 0, 0.3), GOLD, Enum.Material.Metal)
	-- arc au-dessus : demi-disque d'or
	local arch = Instance.new("Part")
	arch.Anchored = true
	arch.CanCollide = false
	arch.CastShadow = false
	arch.Shape = Enum.PartType.Cylinder
	arch.Size = Vector3.new(0.8, 17.4, 17.4)
	arch.CFrame = cf * CFrame.new(0, 16, 0.1) * CFrame.Angles(0, math.pi / 2, 0)
	arch.Color = GOLD
	arch.Material = Enum.Material.Metal
	arch.Parent = windows
	count += 1
end

-- 4. Bannières de cornaline entre les fenêtres et les colonnes (deux par colonne), avec filet d'or.
for k = 0, COLUMN_COUNT - 1 do
	for _, offset in { -5.5, 5.5 } do
		local a = math.rad(15 + k * 360 / COLUMN_COUNT + offset)
		local cf = tangent(R - WALL_T / 2 - 0.5, a, 36)
		part(banners, Vector3.new(5, 26, 0.5), cf, CARNELIAN, Enum.Material.Fabric)
		part(banners, Vector3.new(5.6, 1.2, 0.8), cf * CFrame.new(0, 13.4, 0.1), GOLD, Enum.Material.Metal)
		part(banners, Vector3.new(0.8, 24, 0.7), cf * CFrame.new(0, 0, 0.1), GOLD, Enum.Material.Metal)
	end
end

-- 5. Dôme : calotte sphérique en anneaux de dalles inclinées (caissons bleu nuit), nervures d'or, oculus lumineux au sommet.
local phiMax = math.rad(80)
local function domePoint(tier: number): (number, number)
	local phi = phiMax * tier / DOME_TIERS
	return R * math.cos(phi), WALL_H + DOME_H * math.sin(phi)
end
for tier = 0, DOME_TIERS - 1 do
	local rA, yA = domePoint(tier)
	local rB, yB = domePoint(tier + 1)
	local length = math.sqrt((rA - rB) ^ 2 + (yB - yA) ^ 2)
	local rm, ym = (rA + rB) / 2, (yA + yB) / 2
	local width = 2 * rm * math.tan(math.pi / DOME_N) * 1.08 + 0.4
	for i = 0, DOME_N - 1 do
		local a = (i + 0.5) * 2 * math.pi / DOME_N
		local pos = ringPos(rm, a, ym)
		local slope = Vector3.new((rB - rA) * math.cos(a), yB - yA, (rB - rA) * math.sin(a))
		local cf = CFrame.lookAt(pos, pos + slope)
		local color = if (tier + i) % 2 == 0 then NAVY else NAVY_DARK
		part(dome, Vector3.new(width, 2.4, length + 0.4), cf, color, Enum.Material.SmoothPlastic)
		if i % 2 == 0 then
			part(dome, Vector3.new(1.2, 3.6, length + 0.6), CFrame.lookAt(ringPos(rm, a - math.pi / DOME_N, ym), ringPos(rm, a - math.pi / DOME_N, ym) + Vector3.new((rB - rA) * math.cos(a - math.pi / DOME_N), yB - yA, (rB - rA) * math.sin(a - math.pi / DOME_N))), GOLD, Enum.Material.Metal)
		end
	end
	-- anneau d'or à chaque étage
	local rr, ry = domePoint(tier + 1)
	for i = 0, DOME_N - 1 do
		local a = (i + 0.5) * 2 * math.pi / DOME_N
		part(dome, Vector3.new(2 * rr * math.tan(math.pi / DOME_N) * 1.1 + 0.4, 1.6, 2.2), tangent(rr, a, ry - 0.8), GOLD_DARK, Enum.Material.Metal)
	end
end
local topR, topY = domePoint(DOME_TIERS)
local oculus = Instance.new("Part")
oculus.Name = "Oculus"
oculus.Anchored = true
oculus.CanCollide = false
oculus.CastShadow = false
oculus.Shape = Enum.PartType.Cylinder
oculus.Size = Vector3.new(1.5, topR * 2, topR * 2)
oculus.CFrame = CFrame.new(0, topY + 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
oculus.Color = Color3.fromRGB(150, 205, 255)
oculus.Material = Enum.Material.Neon
oculus.Parent = dome
count += 1
local oculusRing = oculus:Clone()
oculusRing.Name = "OculusRing"
oculusRing.Size = Vector3.new(2.4, topR * 2 + 5, topR * 2 + 5)
oculusRing.CFrame = CFrame.new(0, topY - 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
oculusRing.Color = GOLD
oculusRing.Material = Enum.Material.Metal
oculusRing.Parent = dome
count += 1

-- 6. Lustre central : chaîne, anneaux d'or, ampoules, une lumière douce (une seule PointLight).
local hangY = topY - 18
local chain = Instance.new("Part")
chain.Anchored = true
chain.CanCollide = false
chain.CastShadow = false
chain.Shape = Enum.PartType.Cylinder
chain.Size = Vector3.new(topY - hangY, 1.4, 1.4)
chain.CFrame = CFrame.new(0, (topY + hangY) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
chain.Color = GOLD_DARK
chain.Material = Enum.Material.Metal
chain.Parent = chandelier
count += 1
for ringIndex, ringR in { 12, 22 } do
	local y = hangY - (ringIndex - 1) * 5
	local lamps = 14 + ringIndex * 6
	for i = 0, lamps - 1 do
		local a = i * 2 * math.pi / lamps
		part(chandelier, Vector3.new(2 * math.pi * ringR / lamps * 0.9, 1.2, 1.4), tangent(ringR, a, y), GOLD, Enum.Material.Metal)
		local bulb = Instance.new("Part")
		bulb.Anchored = true
		bulb.CanCollide = false
		bulb.CastShadow = false
		bulb.Shape = Enum.PartType.Ball
		bulb.Size = Vector3.new(2.2, 2.2, 2.2)
		bulb.Position = ringPos(ringR, a, y + 1.8)
		bulb.Color = Color3.fromRGB(255, 226, 160)
		bulb.Material = Enum.Material.Neon
		bulb.Parent = chandelier
		count += 1
	end
end
for _, spoke in { 0, 1, 2, 3, 4, 5 } do
	local a = spoke * math.pi / 3
	local p0, p1 = Vector3.new(0, hangY, 0), ringPos(12, a, hangY)
	part(chandelier, Vector3.new(0.8, 0.8, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), GOLD_DARK, Enum.Material.Metal)
end
local lamp = Instance.new("Part")
lamp.Name = "LightSource"
lamp.Anchored = true
lamp.CanCollide = false
lamp.CastShadow = false
lamp.Transparency = 1
lamp.Size = Vector3.new(1, 1, 1)
lamp.Position = Vector3.new(0, hangY - 4, 0)
lamp.Parent = chandelier
local light = Instance.new("PointLight")
light.Range = 90
light.Brightness = 1.4
light.Color = Color3.fromRGB(255, 232, 190)
light.Shadows = false
light.Parent = lamp

-- 7. Éclairage intérieur : plus de ciel visible, ambiance bleu nuit chaude (le soleil traverse le dôme : les pièces ne projettent pas d'ombre).
Lighting.Ambient = Color3.fromRGB(52, 62, 92)
Lighting.OutdoorAmbient = Color3.fromRGB(104, 116, 146)
Lighting.Brightness = 2
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere ~= nil then
	atmosphere.Density = 0
	atmosphere.Haze = 0
end

root.Parent = workspace
return string.format("Rotonde construite : %d pièces, rayon %d, hauteur du mur %d, sommet du dôme %.0f", count, R, WALL_H, topY)
