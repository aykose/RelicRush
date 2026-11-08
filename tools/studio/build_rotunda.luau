-- ROTONDE « musée classique en bois » : la grande galerie couverte qui enferme toute la carte (idée de l'utilisateur, 2026-11-08). La disposition ne change pas (musées en cercle au rayon ~158,
-- tapis et Faille au centre) ; on ajoute une enveloppe : mur d'enceinte en boiseries, colonnes, fenêtres chaudes, dôme à caissons de bois avec verrières et lanterne, parquet à rayons,
-- grand lustre de laiton, puis des rappels de musée (tableaux, statues sur piédestaux, bancs de velours, plantes taillées, cordons autour de la Faille, appliques, grande enseigne).
-- Touches Art déco : corniche à gradins, frise de carreaux verts et laiton, éventails de laiton, soleils de laiton au-dessus des fenêtres, rose des vents au sol.
-- À exécuter en mode ÉDITION (execute_luau, datamodel Edit). Idempotent : supprime l'ancienne rotonde puis la reconstruit. Le résultat vit dans la place Studio (Workspace.Rotunda + éclairage) :
-- Ctrl+S pour le garder. Besoin des modèles 3D téléversés (statues) : InsertService doit pouvoir charger les Models Roblox du jeu (voir Config/RelicModels).

local IS = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")

-- Paramètres (finesse volontairement limitée : le nombre de pièces pèse sur mobile)
local R, WALL_H, WALL_T, WALL_N = 215, 58, 6, 48
local DOME_H, DOME_TIERS, DOME_N = 62, 8, 32
local COLUMN_COUNT, COLUMN_R = 12, 206
local TOP_Y = 119 -- sommet du dôme (calculé plus bas, rappelé ici pour le lustre)

local WALNUT = Color3.fromRGB(78, 48, 30)
local OAK = Color3.fromRGB(140, 92, 56)
local OAK_WALL = Color3.fromRGB(150, 100, 62)
local MAPLE = Color3.fromRGB(196, 150, 100)
local PARQUET = Color3.fromRGB(122, 80, 48)
local BRASS = Color3.fromRGB(214, 168, 78)
local BRASS_D = Color3.fromRGB(150, 108, 40)
local BURG = Color3.fromRGB(110, 26, 38)
local GREEN = Color3.fromRGB(34, 62, 46)
local PLANT = Color3.fromRGB(40, 86, 56)
local CREAM = Color3.fromRGB(240, 232, 214)
local IVORY = Color3.fromRGB(232, 224, 206)
local AMBER = Color3.fromRGB(255, 214, 140)
local FLAME = Color3.fromRGB(255, 205, 120)
local ATLAS = { EGY = "rbxassetid://111786410239352", CLA = "rbxassetid://109002814199274" }

local old = workspace:FindFirstChild("Rotunda")
if old ~= nil then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "Rotunda"
local function folder(name: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent or root
	return f
end
local shell, floorF, chand, decor = folder("Shell"), folder("Floor"), folder("Chandelier"), folder("Decor")
local paintings, statues, benches, plants, ropes, sconces, signs =
	folder("Paintings", decor), folder("Statues", decor), folder("Benches", decor), folder("Plants", decor), folder("Ropes", decor), folder("Sconces", decor), folder("Sign", decor)

local count = 0
local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = false
	if shape ~= nil then
		p.Shape = shape
	end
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
-- Cylindre dont l'axe est VERTICAL : (hauteur, diamètre)
local function cyl(parent: Instance, height: number, diameter: number, center: Vector3, color: Color3, material: Enum.Material?, collide: boolean?): Part
	return part(parent, Vector3.new(height, diameter, diameter), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), color, material, collide, Enum.PartType.Cylinder)
end
local function ball(parent: Instance, diameter: number, pos: Vector3, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = part(parent, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), color, material, false, Enum.PartType.Ball)
	p.Transparency = transparency or 0
	return p
end
local function bar(parent: Instance, a: Vector3, b: Vector3, thickness: number, color: Color3, material: Enum.Material?): Part
	return part(parent, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material or Enum.Material.Metal)
end
local function ringPos(radius: number, angle: number, y: number): Vector3
	return Vector3.new(radius * math.cos(angle), y, radius * math.sin(angle))
end
local function tangent(radius: number, angle: number, y: number): CFrame
	return CFrame.lookAt(ringPos(radius, angle, y), Vector3.new(0, y, 0))
end

-- ===== 1. MURS : soubassement de boiseries (noyer, panneaux de chêne), papier peint bordeaux, chaise de laiton, corniche à gradins déco, frise vert et laiton =====
local segLength = 2 * R * math.sin(math.pi / WALL_N) + 1
local WAIN = 17
for i = 0, WALL_N - 1 do
	local a = (i + 0.5) * 2 * math.pi / WALL_N
	part(shell, Vector3.new(segLength, WAIN, WALL_T), tangent(R, a, WAIN / 2), WALNUT, Enum.Material.WoodPlanks, true)
	part(shell, Vector3.new(segLength - 2.4, WAIN - 5, 1), tangent(R - WALL_T / 2 - 0.2, a, WAIN / 2 + 0.5), OAK, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength, WALL_H - WAIN, WALL_T), tangent(R, a, WAIN + (WALL_H - WAIN) / 2), BURG, Enum.Material.Fabric, true)
	part(shell, Vector3.new(segLength, 1.6, WALL_T + 1.6), tangent(R - 0.8, a, WAIN), BRASS, Enum.Material.Metal)
	part(shell, Vector3.new(segLength, 3, WALL_T + 2), tangent(R - 1, a, WALL_H - 9), WALNUT, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength, 1.2, WALL_T + 3), tangent(R - 1.5, a, WALL_H - 7), BRASS, Enum.Material.Metal)
	part(shell, Vector3.new(segLength, 3.4, WALL_T + 4), tangent(R - 2, a, WALL_H - 4.6), OAK, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength, 3, WALL_T + 6), tangent(R - 3, a, WALL_H - 1.6), WALNUT, Enum.Material.WoodPlanks)
	local green = i % 2 == 0
	part(shell, Vector3.new(segLength, 2.4, WALL_T + 1), tangent(R - 0.6, a, WALL_H - 12), if green then GREEN else BRASS, if green then Enum.Material.SmoothPlastic else Enum.Material.Metal)
end

-- ===== 2. COLONNES de bois cannelées, bases et chapiteaux de laiton, éventail déco au-dessus =====
for k = 0, COLUMN_COUNT - 1 do
	local a = math.rad(15 + k * 360 / COLUMN_COUNT)
	local base = ringPos(COLUMN_R, a, 0)
	local function block(size: Vector3, y: number, color: Color3, material: Enum.Material?, collide: boolean?)
		return part(shell, size, CFrame.new(base.X, y, base.Z) * CFrame.Angles(0, -a, 0), color, material, collide)
	end
	block(Vector3.new(11, 3, 11), 1.5, BRASS, Enum.Material.Metal, true)
	block(Vector3.new(9.4, 3, 9.4), 4.5, WALNUT, Enum.Material.WoodPlanks, true)
	cyl(shell, WALL_H - 16, 6.6, Vector3.new(base.X, 6 + (WALL_H - 16) / 2, base.Z), OAK, Enum.Material.WoodPlanks, true)
	for f = 0, 5 do
		local off = Vector3.new(math.cos(f * math.pi / 3), 0, math.sin(f * math.pi / 3)) * 3.3
		local at = Vector3.new(base.X + off.X, 6 + (WALL_H - 16) / 2, base.Z + off.Z)
		part(shell, Vector3.new(0.5, WALL_H - 18, 0.7), CFrame.lookAt(at, at + off), WALNUT, Enum.Material.WoodPlanks)
	end
	for _, y in { 16, 32, 46 } do
		cyl(shell, 1.4, 7.2, Vector3.new(base.X, y, base.Z), BRASS, Enum.Material.Metal)
	end
	block(Vector3.new(10, 2.4, 10), WALL_H - 9.4, BRASS, Enum.Material.Metal)
	block(Vector3.new(12.4, 2.4, 12.4), WALL_H - 7.2, OAK, Enum.Material.WoodPlanks)
	block(Vector3.new(15, 2.4, 15), WALL_H - 5, BRASS, Enum.Material.Metal)
	for r = 0, 6 do
		local fa = (r - 3) * 0.17
		local c = CFrame.lookAt(ringPos(R - WALL_T / 2 - 1, a, WALL_H - 22), Vector3.new(0, WALL_H - 22, 0))
		part(shell, Vector3.new(1.2, 9, 0.6), c * CFrame.new(math.sin(fa) * 8, 0, 0) * CFrame.Angles(0, 0, fa), if r % 2 == 0 then BRASS else GREEN, if r % 2 == 0 then Enum.Material.Metal else Enum.Material.SmoothPlastic)
	end
end

-- ===== 3. FENÊTRES hautes derrière chaque musée : verre ambre, cadre de chêne, arc en plein cintre, meneaux de laiton, soleil de laiton =====
for k = 0, 11 do
	local a = math.rad(k * 30)
	local cf = tangent(R - WALL_T / 2 - 0.5, a, 33)
	part(shell, Vector3.new(15, 28, 0.6), cf, AMBER, Enum.Material.Neon).Transparency = 0.2
	part(shell, Vector3.new(15, 1.6, 1.6), cf * CFrame.new(0, -14.8, 0.3), OAK, Enum.Material.WoodPlanks)
	for _, s in { -1, 1 } do
		part(shell, Vector3.new(1.8, 30, 1.6), cf * CFrame.new(s * 8.4, 1, 0.3), OAK, Enum.Material.WoodPlanks)
	end
	part(shell, Vector3.new(0.6, 28, 0.9), cf * CFrame.new(0, 0, 0.4), BRASS, Enum.Material.Metal)
	for _, y in { -5, 5 } do
		part(shell, Vector3.new(15, 0.6, 0.9), cf * CFrame.new(0, y, 0.4), BRASS, Enum.Material.Metal)
	end
	local arch = cyl(shell, 0.8, 15, Vector3.new(0, 0, 0), AMBER, Enum.Material.Neon)
	arch.Transparency = 0.2
	arch.CFrame = cf * CFrame.new(0, 14, 0.1) * CFrame.Angles(0, math.pi / 2, 0)
	local archFrame = cyl(shell, 1.4, 18, Vector3.new(0, 0, 0), OAK, Enum.Material.WoodPlanks)
	archFrame.CFrame = cf * CFrame.new(0, 14, 0.5) * CFrame.Angles(0, math.pi / 2, 0)
	part(shell, Vector3.new(2.2, 2.6, 1.4), cf * CFrame.new(0, 23.4, 0.5), BRASS, Enum.Material.Metal)
	for r = 0, 8 do
		local ra = (r - 4) * 0.28
		part(shell, Vector3.new(0.7, 5, 0.5), cf * CFrame.new(math.sin(ra) * 8, 28 + math.cos(ra) * 0.5, 0.4) * CFrame.Angles(0, 0, -ra), BRASS, Enum.Material.Metal)
	end
end

-- ===== 4. DÔME à caissons de bois, nervures de laiton, verrières ambrées en haut, lanterne et calotte de laiton =====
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
		if tier >= 4 and i % 2 == 0 then
			part(shell, Vector3.new(width - 1.4, 1.2, length - 0.4), cf, AMBER, Enum.Material.Neon).Transparency = 0.25
		else
			part(shell, Vector3.new(width, 2.4, length + 0.4), cf, if (tier + i) % 2 == 0 then WALNUT else OAK, Enum.Material.WoodPlanks)
		end
		if i % 2 == 0 then
			local ra = a - math.pi / DOME_N
			local rpos = ringPos(rm, ra, ym)
			part(shell, Vector3.new(1.4, 3.8, length + 0.6), CFrame.lookAt(rpos, rpos + Vector3.new((rB - rA) * math.cos(ra), yB - yA, (rB - rA) * math.sin(ra))), BRASS, Enum.Material.Metal)
		end
	end
	local rr, ry = domePoint(tier + 1)
	for i = 0, DOME_N - 1 do
		local a = (i + 0.5) * 2 * math.pi / DOME_N
		part(shell, Vector3.new(2 * rr * math.tan(math.pi / DOME_N) * 1.1 + 0.4, 1.6, 2.4), tangent(rr, a, ry - 0.9), BRASS_D, Enum.Material.Metal)
	end
end
local topR, topY = domePoint(DOME_TIERS)
cyl(shell, 10, topR * 2 + 2, Vector3.new(0, topY + 5, 0), WALNUT, Enum.Material.WoodPlanks)
for k = 0, 11 do
	local a = k * math.pi / 6
	part(shell, Vector3.new(topR * 0.5, 7, 0.6), CFrame.lookAt(ringPos(topR + 0.9, a, topY + 5), Vector3.new(0, topY + 5, 0)), AMBER, Enum.Material.Neon).Transparency = 0.15
end
cyl(shell, 2.4, topR * 2 + 6, Vector3.new(0, topY + 11, 0), BRASS, Enum.Material.Metal)
ball(shell, topR * 1.4, Vector3.new(0, topY + 12, 0), BRASS, Enum.Material.Metal)
cyl(shell, 1.2, topR * 2, Vector3.new(0, topY - 0.2, 0), AMBER, Enum.Material.Neon).Transparency = 0.3

-- ===== 5. PARQUET : disques de bois superposés (bandes), filets de laiton (disques d'or recouverts), rayons déco, couronne de lames autour du tapis =====
local y0 = 0.03
local bands = {
	{214, WALNUT}, {204, OAK}, {198, MAPLE}, {196.6, BRASS}, {195.8, MAPLE}, {150.8, BRASS}, {150, OAK}, {110.8, BRASS}, {110, WALNUT}, {104, MAPLE}, {84.8, BRASS}, {84, OAK}, {66, WALNUT},
}
for i, b in ipairs(bands) do
	cyl(floorF, 0.04, b[1] * 2, Vector3.new(0, y0 + i * 0.012, 0), b[2], Enum.Material.WoodPlanks)
end
for i = 0, 23 do
	local a = i * 2 * math.pi / 24
	part(floorF, Vector3.new(0.6, 0.06, 62), CFrame.lookAt(ringPos(117, a, y0 + 0.2), Vector3.new(0, y0 + 0.2, 0)), BRASS, Enum.Material.Metal)
	if i % 2 == 0 then
		part(floorF, Vector3.new(4, 0.05, 14), CFrame.lookAt(ringPos(160, a, y0 + 0.2), Vector3.new(0, y0 + 0.2, 0)), MAPLE, Enum.Material.WoodPlanks)
	end
end
for i = 0, 47 do
	local a = (i + 0.5) * 2 * math.pi / 48
	part(floorF, Vector3.new(2 * 74 * math.sin(math.pi / 48) + 0.2, 0.05, 11), tangent(74, a, y0 + 0.17), if i % 2 == 0 then MAPLE else WALNUT, Enum.Material.WoodPlanks)
end

-- ===== 6. LUSTRE : chaîne, moyeu, trois couronnes à bras courbes, bougies, pendeloques de cristal, une lumière chaude =====
local hubY = 96
for k = 0, 8 do
	part(chand, Vector3.new(1.0, 2.6, 0.5), CFrame.new(0, topY - 1 - k * 2.4, 0) * CFrame.Angles(0, k * 0.8, 0), BRASS_D, Enum.Material.Metal)
end
ball(chand, 3.6, Vector3.new(0, topY - 24, 0), BRASS, Enum.Material.Metal)
bar(chand, Vector3.new(0, topY - 25, 0), Vector3.new(0, hubY + 3, 0), 1.2, BRASS_D)
ball(chand, 10, Vector3.new(0, hubY, 0), BRASS, Enum.Material.Metal)
ball(chand, 5, Vector3.new(0, hubY - 7, 0), BRASS, Enum.Material.Metal)
bar(chand, Vector3.new(0, hubY - 4, 0), Vector3.new(0, hubY - 20, 0), 1.0, BRASS_D)
ball(chand, 3, Vector3.new(0, hubY - 22, 0), Color3.fromRGB(215, 238, 255), Enum.Material.Glass, 0.2).Size = Vector3.new(3, 8, 3)
local tiers = { { r = 12, y = 92, arms = 6, candles = 12 }, { r = 21, y = 85, arms = 8, candles = 18 }, { r = 30, y = 77, arms = 10, candles = 24 } }
for ti, tier in ipairs(tiers) do
	local n = 40
	for i = 0, n - 1 do
		local a = (i + 0.5) * 2 * math.pi / n
		part(chand, Vector3.new(2 * tier.r * math.sin(math.pi / n) + 0.4, 1.0, 1.6), tangent(tier.r, a, tier.y), BRASS, Enum.Material.Metal)
	end
	for k = 0, tier.arms - 1 do
		local a = k * 2 * math.pi / tier.arms + ti * 0.2
		local pts = {}
		for s = 0, 8 do
			local t = s / 8
			local y = hubY - 2 - (ti - 1) * 4 + math.sin(t * math.pi) * 8 - (hubY - 2 - (ti - 1) * 4 - tier.y) * t
			pts[#pts + 1] = ringPos(3 + (tier.r - 3) * t, a, y)
		end
		for s = 1, #pts - 1 do
			bar(chand, pts[s], pts[s + 1], 1.1, BRASS)
		end
		ball(chand, 2.2, pts[#pts], BRASS, Enum.Material.Metal)
	end
	for i = 0, tier.candles - 1 do
		local base = ringPos(tier.r, i * 2 * math.pi / tier.candles, tier.y + 0.5)
		part(chand, Vector3.new(1.8, 1.0, 1.8), CFrame.new(base + Vector3.new(0, 0.5, 0)), BRASS, Enum.Material.Metal)
		part(chand, Vector3.new(1.1, 4, 1.1), CFrame.new(base + Vector3.new(0, 3, 0)), CREAM, Enum.Material.SmoothPlastic)
		ball(chand, 1.4, base + Vector3.new(0, 5.6, 0), FLAME, Enum.Material.Neon).Size = Vector3.new(1.1, 2, 1.1)
	end
	for i = 0, 15 do
		local top = ringPos(tier.r, i * 2 * math.pi / 16 + 0.06, tier.y - 0.5)
		bar(chand, top, top - Vector3.new(0, 2.6, 0), 0.25, BRASS_D)
		local drop = ball(chand, 1.6, top - Vector3.new(0, 4.6, 0), Color3.fromRGB(215, 238, 255), Enum.Material.Glass, 0.25)
		drop.Size = Vector3.new(1.3, 3.6, 1.3)
		drop.Reflectance = 0.2
	end
end
local lamp = Instance.new("Part")
lamp.Name = "LightSource"
lamp.Anchored = true
lamp.CanCollide = false
lamp.CastShadow = false
lamp.Transparency = 1
lamp.Size = Vector3.new(1, 1, 1)
lamp.Position = Vector3.new(0, 86, 0)
lamp.Parent = chand
local light = Instance.new("PointLight")
light.Range = 130
light.Brightness = 1.6
light.Color = Color3.fromRGB(255, 220, 170)
light.Shadows = false
light.Parent = lamp

-- ===== 7. DÉCOR DE MUSÉE : tableaux, appliques, statues, plantes, bancs, cordons, enseigne =====
local PAINT = {
	{ sky = Color3.fromRGB(120, 170, 215), ground = Color3.fromRGB(70, 110, 70), accent = Color3.fromRGB(250, 220, 120) },
	{ sky = Color3.fromRGB(230, 170, 110), ground = Color3.fromRGB(110, 70, 50), accent = Color3.fromRGB(190, 60, 50) },
	{ sky = Color3.fromRGB(30, 50, 100), ground = Color3.fromRGB(20, 30, 60), accent = Color3.fromRGB(240, 220, 130) },
	{ sky = Color3.fromRGB(190, 200, 170), ground = Color3.fromRGB(100, 120, 80), accent = Color3.fromRGB(230, 130, 140) },
}
local pi = 0
for k = 0, 11 do
	for _, off in { -9.2, 9.2 } do
		pi += 1
		local base = tangent(R - WALL_T / 2 - 0.5, math.rad(k * 30 + off), 32)
		local pal = PAINT[(pi % #PAINT) + 1]
		local portrait = pi % 3 == 0
		local w, h = if portrait then 10 else 16, if portrait then 15 else 11
		part(paintings, Vector3.new(w + 2.4, h + 2.4, 0.8), base, BRASS, Enum.Material.Metal)
		part(paintings, Vector3.new(w + 0.6, h + 0.6, 1.0), base * CFrame.new(0, 0, -0.1), WALNUT, Enum.Material.WoodPlanks)
		part(paintings, Vector3.new(w, h, 1.1), base * CFrame.new(0, 0, -0.2), pal.sky)
		part(paintings, Vector3.new(w, h * 0.38, 1.2), base * CFrame.new(0, -h * 0.31, -0.3), pal.ground)
		if portrait then
			ball(paintings, 4, (base * CFrame.new(0, h * 0.12, -0.4)).Position, pal.accent, Enum.Material.SmoothPlastic)
			part(paintings, Vector3.new(6, 6.5, 1.3), base * CFrame.new(0, -h * 0.12, -0.4), BURG, Enum.Material.Fabric)
		else
			ball(paintings, 3, (base * CFrame.new(w * 0.25, h * 0.2, -0.4)).Position, pal.accent, Enum.Material.Neon)
			part(paintings, Vector3.new(7, 3.2, 1.3), base * CFrame.new(-w * 0.18, -h * 0.1, -0.4), pal.accent)
		end
		part(paintings, Vector3.new(5, 1.4, 0.5), base * CFrame.new(0, -h / 2 - 2.4, 0.2), BRASS, Enum.Material.Metal)
		part(paintings, Vector3.new(w * 0.7, 0.5, 0.6), base * CFrame.new(0, h / 2 + 2.2, 1.4), BRASS, Enum.Material.Metal)
		part(paintings, Vector3.new(w * 0.6, 0.4, 0.4), base * CFrame.new(0, h / 2 + 1.9, 1.5), AMBER, Enum.Material.Neon)
	end
end
for k = 0, 11 do
	for _, off in { -2.4, 2.4 } do
		local cf = tangent(R - WALL_T / 2 - 0.6, math.rad(15 + k * 30 + off), 27)
		part(sconces, Vector3.new(1.4, 5, 1.0), cf, BRASS, Enum.Material.Metal)
		part(sconces, Vector3.new(2.4, 1.0, 2.4), cf * CFrame.new(0, -2.4, 0.9), BRASS, Enum.Material.Metal)
		ball(sconces, 2.2, (cf * CFrame.new(0, 0.2, 0.9)).Position, AMBER, Enum.Material.Neon, 0.1)
	end
end

local function loadMeshes(assetId: number): ({ [string]: MeshPart }, Instance?)
	local ok, model = pcall(function()
		return IS:LoadAsset(assetId)
	end)
	local found: { [string]: MeshPart } = {}
	if ok and model ~= nil then
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				found[d.Name] = d
			end
		end
	end
	return found, if ok then model else nil
end
local cla, claModel = loadMeshes(71392421040074)
local egy, egyModel = loadMeshes(111952237735045)
local lineup = {
	{ cla, "REL_CLA_027_david", "CLA", 12 }, { egy, "REL_EGY_012_anubis", "EGY", 11 }, { cla, "REL_CLA_024_venus_milo", "CLA", 12 },
	{ egy, "REL_EGY_019_nefertiti", "EGY", 10 }, { cla, "REL_CLA_023_penseur", "CLA", 11 }, { egy, "REL_EGY_017_masque_tout", "EGY", 11 },
	{ cla, "REL_CLA_026_discobole", "CLA", 12 }, { egy, "REL_EGY_020_pschent", "EGY", 11 }, { cla, "REL_CLA_025_victoire_samothrace", "CLA", 13 },
	{ egy, "REL_EGY_007_canope", "EGY", 10 }, { cla, "REL_CLA_029_pieta", "CLA", 11 }, { egy, "REL_EGY_018_sarcophage", "EGY", 9 },
}
for k, entry in ipairs(lineup) do
	local pos = ringPos(104, math.rad(15 + (k - 1) * 30), 0)
	local face = CFrame.lookAt(Vector3.new(pos.X, 0, pos.Z), Vector3.new(0, 0, 0))
	part(statues, Vector3.new(9, 1.2, 9), face * CFrame.new(0, 0.6, 0), BRASS, Enum.Material.Metal)
	part(statues, Vector3.new(8, 4.4, 8), face * CFrame.new(0, 3.4, 0), IVORY, Enum.Material.Marble)
	part(statues, Vector3.new(9, 0.8, 9), face * CFrame.new(0, 5.9, 0), BRASS, Enum.Material.Metal)
	part(statues, Vector3.new(3.4, 0.8, 0.3), face * CFrame.new(0, 3.2, 4.1), BRASS, Enum.Material.Metal)
	local template = entry[1][entry[2]]
	if template ~= nil then
		local m = template:Clone()
		local s = m.Size
		m.Size = s * (entry[4] / math.max(s.X, s.Y, s.Z))
		m.TextureID = ATLAS[entry[3]]
		m.Color = Color3.new(1, 1, 1)
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.CastShadow = false
		m.CFrame = face * CFrame.new(0, 6.3 + m.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		m.Parent = statues
		count += 1
	end
	for _, side in { -1, 1 } do
		local at = face * CFrame.new(side * 8.2, 0, 0)
		cyl(plants, 3.2, 3.6, (at * CFrame.new(0, 1.6, 0)).Position, BRASS_D, Enum.Material.Metal)
		part(plants, Vector3.new(0.7, 3, 0.7), at * CFrame.new(0, 4.4, 0), WALNUT, Enum.Material.Wood)
		ball(plants, 4.6, (at * CFrame.new(0, 7, 0)).Position, PLANT, Enum.Material.Grass)
	end
	local bench = face * CFrame.new(0, 0, 14)
	part(benches, Vector3.new(11, 1.2, 3.6), bench * CFrame.new(0, 2.4, 0), BURG, Enum.Material.Fabric)
	part(benches, Vector3.new(11.4, 0.6, 4), bench * CFrame.new(0, 1.8, 0), WALNUT, Enum.Material.WoodPlanks)
	for _, dx in { -4.6, 4.6 } do
		part(benches, Vector3.new(0.9, 1.8, 3), bench * CFrame.new(dx, 0.9, 0), BRASS, Enum.Material.Metal)
	end
end
if claModel ~= nil then
	claModel:Destroy()
end
if egyModel ~= nil then
	egyModel:Destroy()
end

local POSTS, RP = 28, 30
local postPos: { Vector3 } = {}
for i = 0, POSTS - 1 do
	local p = ringPos(RP, i * 2 * math.pi / POSTS, 0)
	postPos[i + 1] = p
	cyl(ropes, 3.6, 0.7, Vector3.new(p.X, 1.8, p.Z), BRASS, Enum.Material.Metal)
	cyl(ropes, 0.5, 2.2, Vector3.new(p.X, 0.3, p.Z), BRASS, Enum.Material.Metal)
	ball(ropes, 1.1, Vector3.new(p.X, 3.8, p.Z), BRASS, Enum.Material.Metal)
end
for i = 1, POSTS do
	local p0, p1 = postPos[i], postPos[i % POSTS + 1]
	local a, b = Vector3.new(p0.X, 2.7, p0.Z), Vector3.new(p1.X, 2.7, p1.Z)
	part(ropes, Vector3.new(0.45, 0.45, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), BURG, Enum.Material.Fabric)
end

local signCF = tangent(R - WALL_T / 2 - 1.2, math.rad(270), 44)
part(signs, Vector3.new(66, 11, 1.4), signCF, WALNUT, Enum.Material.WoodPlanks)
for _, dy in { 5.2, -5.2 } do
	part(signs, Vector3.new(68, 1, 1.8), signCF * CFrame.new(0, dy, -0.2), BRASS, Enum.Material.Metal)
end
for _, dx in { -33.5, 33.5 } do
	part(signs, Vector3.new(1, 12, 1.8), signCF * CFrame.new(dx, 0, -0.2), BRASS, Enum.Material.Metal)
end
local board = part(signs, Vector3.new(62, 8, 0.4), signCF * CFrame.new(0, 0, -0.9), Color3.fromRGB(26, 20, 16), Enum.Material.SmoothPlastic)
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 40
gui.Parent = board
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.TextScaled = true
label.Font = Enum.Font.Bodoni
label.TextColor3 = Color3.fromRGB(240, 200, 110)
label.Text = "RELIC RUSH  ·  MUSÉE DES RELIQUES"
label.Parent = gui
for _, dx in { -26, 26 } do
	local gem = part(signs, Vector3.new(2.4, 2.4, 0.6), signCF * CFrame.new(dx, 0, -1.2), Color3.fromRGB(192, 64, 42), Enum.Material.Neon)
	gem.CFrame = gem.CFrame * CFrame.Angles(0, 0, math.pi / 4)
end

-- ===== 8. LUMIÈRE CHAUDE de galerie + faisceaux du tapis discrets =====
Lighting.ClockTime = 15.5
Lighting.Ambient = Color3.fromRGB(96, 76, 60)
Lighting.OutdoorAmbient = Color3.fromRGB(150, 124, 98)
Lighting.Brightness = 2.4
Lighting.ColorShift_Top = Color3.fromRGB(255, 226, 184)
Lighting.EnvironmentDiffuseScale = 0.4
Lighting.EnvironmentSpecularScale = 0.3
for _, name in { "WarmTone", "WarmBloom" } do
	local e = Lighting:FindFirstChild(name)
	if e ~= nil then
		e:Destroy()
	end
end
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "WarmTone"
cc.TintColor = Color3.fromRGB(255, 246, 232)
cc.Saturation = 0.05
cc.Contrast = 0.06
cc.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Name = "WarmBloom"
bloom.Intensity = 0.3
bloom.Size = 20
bloom.Threshold = 1.7
bloom.Parent = Lighting
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere ~= nil then
	atmosphere.Density = 0
	atmosphere.Haze = 0
end
for _, name in { "BeaconStart", "BeaconEnd" } do
	local b = workspace:FindFirstChild("Conveyor") and workspace.Conveyor:FindFirstChild(name)
	if b ~= nil then
		b.Size = Vector3.new(1.4, 44, 1.4)
		b.Position = Vector3.new(b.Position.X, 22, b.Position.Z)
		b.Transparency = 0.72
		b.Color = Color3.fromRGB(255, 214, 140)
	end
end

root.Parent = workspace
return string.format("Rotonde construite : %d pièces, sommet du dôme %.0f", count, topY)
