-- ROTONDE « musée classique en bois » (v3, optimisée) : la grande galerie couverte qui enferme toute la carte. La disposition ne change pas (musées en cercle au rayon ~158, tapis et Faille au
-- centre) ; on ajoute une enveloppe : boiseries, colonnes, hautes fenêtres, dôme à caissons de bois, parquet, grand lustre de laiton, puis des rappels de musée (tableaux, statues, bancs, plantes, cordons).
-- v3 (2026-11-08) : plafond BEAUCOUP plus haut (mur de 120, sommet du dôme vers 190) pour pouvoir empiler des musées en étages plus tard ; moins de pièces (environ 1 700 au lieu de 2 900) ; couches
-- espacées pour éviter le scintillement (z-fighting) ; aucune face coplanaire entre deux pièces visibles.
-- À exécuter en mode ÉDITION (execute_luau, datamodel Edit). Idempotent. Le résultat vit dans la place Studio (Workspace.Rotunda + éclairage) : Ctrl+S pour le garder.

local IS = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")

local R, WALL_H, WALL_T, WALL_N = 215, 120, 6, 48 -- rayon, hauteur du mur, épaisseur, segments (flèche de 0,5 stud : les décors suivent le mur)
local DOME_H, DOME_TIERS, DOME_N = 70, 7, 24
local COLUMN_COUNT, COLUMN_R = 12, 206
local WAIN = 17 -- hauteur du soubassement de boiseries
local WIN_H, WIN_Y = 62, 52 -- hauteur et centre des fenêtres

local WALNUT = Color3.fromRGB(78, 48, 30)
local OAK = Color3.fromRGB(140, 92, 56)
local MAPLE = Color3.fromRGB(196, 150, 100)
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
if old ~= nil then old:Destroy() end
local root = Instance.new("Folder")
root.Name = "Rotunda"
local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent or root
	return f
end
local shell, floorF, chand, decor = folder("Shell"), folder("Floor"), folder("Chandelier"), folder("Decor")
local paintings, statues, benches, plants, ropes, sconces, signs =
	folder("Paintings", decor), folder("Statues", decor), folder("Benches", decor), folder("Plants", decor), folder("Ropes", decor), folder("Sconces", decor), folder("Sign", decor)

local count = 0
local function part(parent, size, cf, color, material, collide, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = false
	if shape ~= nil then p.Shape = shape end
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
local function cyl(parent, height, diameter, center, color, material, collide) -- axe vertical
	return part(parent, Vector3.new(height, diameter, diameter), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), color, material, collide, Enum.PartType.Cylinder)
end
local function ball(parent, diameter, pos, color, material, transparency)
	local p = part(parent, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), color, material, false, Enum.PartType.Ball)
	p.Transparency = transparency or 0
	return p
end
local function bar(parent, a, b, thickness, color, material)
	return part(parent, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material or Enum.Material.Metal)
end
local function ringPos(radius, angle, y) return Vector3.new(radius * math.cos(angle), y, radius * math.sin(angle)) end
local function tangent(radius, angle, y) return CFrame.lookAt(ringPos(radius, angle, y), Vector3.new(0, y, 0)) end

-- 1. MURS : soubassement (noyer + panneau de chêne), papier peint bordeaux, chaise de laiton, corniche à gradins, frise vert et laiton. Chaque couche a sa propre profondeur : jamais deux faces dans le même plan.
local segLength = 2 * R * math.sin(math.pi / WALL_N) + 1.2
for i = 0, WALL_N - 1 do
	local a = (i + 0.5) * 2 * math.pi / WALL_N
	part(shell, Vector3.new(segLength, WAIN, WALL_T), tangent(R, a, WAIN / 2), WALNUT, Enum.Material.WoodPlanks, true)
	part(shell, Vector3.new(segLength - 3, WAIN - 5, 1), tangent(R - WALL_T / 2 - 0.5, a, WAIN / 2 + 0.5), OAK, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength + 0.4, WALL_H - WAIN, WALL_T - 0.2), tangent(R, a, WAIN + (WALL_H - WAIN) / 2), BURG, Enum.Material.Fabric, true)
	part(shell, Vector3.new(segLength, 1.6, WALL_T + 2.4), tangent(R - 1.2, a, WAIN + 0.4), BRASS, Enum.Material.Metal)
	part(shell, Vector3.new(segLength, 3, WALL_T + 3), tangent(R - 1.5, a, WALL_H - 9), WALNUT, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength, 1.2, WALL_T + 4.4), tangent(R - 2.2, a, WALL_H - 6.6), BRASS, Enum.Material.Metal)
	part(shell, Vector3.new(segLength, 3.4, WALL_T + 6), tangent(R - 3, a, WALL_H - 4.2), OAK, Enum.Material.WoodPlanks)
	part(shell, Vector3.new(segLength, 3, WALL_T + 8), tangent(R - 4, a, WALL_H - 1.4), WALNUT, Enum.Material.WoodPlanks)
	local green = i % 2 == 0
	part(shell, Vector3.new(segLength, 2.4, WALL_T + 0.8), tangent(R - 0.9, a, WALL_H - 13), green and GREEN or BRASS, green and Enum.Material.SmoothPlastic or Enum.Material.Metal)
end

-- 2. COLONNES de bois (12) : fût, bagues de laiton, chapiteau à étages, éventail déco au-dessus.
local shaftH = WALL_H - 18
for k = 0, COLUMN_COUNT - 1 do
	local a = math.rad(15 + k * 360 / COLUMN_COUNT)
	local base = ringPos(COLUMN_R, a, 0)
	local function block(size, y, color, material, collide)
		return part(shell, size, CFrame.new(base.X, y, base.Z) * CFrame.Angles(0, -a, 0), color, material, collide)
	end
	block(Vector3.new(12, 3, 12), 1.5, BRASS, Enum.Material.Metal, true)
	block(Vector3.new(10.4, 3, 10.4), 4.5, WALNUT, Enum.Material.WoodPlanks, true)
	cyl(shell, shaftH, 7.4, Vector3.new(base.X, 6 + shaftH / 2, base.Z), OAK, Enum.Material.WoodPlanks, true)
	for y = 22, WALL_H - 22, 26 do
		cyl(shell, 1.6, 8.2, Vector3.new(base.X, y, base.Z), BRASS, Enum.Material.Metal)
	end
	block(Vector3.new(11, 2.4, 11), WALL_H - 11.4, BRASS, Enum.Material.Metal)
	block(Vector3.new(13.4, 2.4, 13.4), WALL_H - 9.2, OAK, Enum.Material.WoodPlanks)
	block(Vector3.new(16.4, 2.4, 16.4), WALL_H - 7, BRASS, Enum.Material.Metal)
	for r = 0, 4 do
		local fa = (r - 2) * 0.22
		local c = CFrame.lookAt(ringPos(R - WALL_T / 2 - 1.6, a, WALL_H - 26), Vector3.new(0, WALL_H - 26, 0))
		part(shell, Vector3.new(1.4, 10, 0.5), c * CFrame.new(math.sin(fa) * 9, 0, 0) * CFrame.Angles(0, 0, fa), r % 2 == 0 and BRASS or GREEN, r % 2 == 0 and Enum.Material.Metal or Enum.Material.SmoothPlastic)
	end
end

-- 3. FENÊTRES hautes derrière chaque musée (sauf face à l'enseigne, à 270°) : verre ambre, cadre de chêne, meneau de laiton, arc et soleil de laiton.
for k = 0, 11 do
	if k ~= 9 then
		local a = math.rad(k * 30)
		local cf = tangent(R - WALL_T / 2 - 0.7, a, WIN_Y)
		part(shell, Vector3.new(15, WIN_H, 0.6), cf, AMBER, Enum.Material.Neon).Transparency = 0.2
		part(shell, Vector3.new(19, 2, 2.4), cf * CFrame.new(0, -WIN_H / 2 - 0.4, 0.6), OAK, Enum.Material.WoodPlanks)
		for _, s in { -1, 1 } do part(shell, Vector3.new(2, WIN_H + 2, 2), cf * CFrame.new(s * 8.6, 0, 0.6), OAK, Enum.Material.WoodPlanks) end
		part(shell, Vector3.new(0.7, WIN_H, 1.2), cf * CFrame.new(0, 0, 0.9), BRASS, Enum.Material.Metal)
		part(shell, Vector3.new(15, 0.7, 1.2), cf * CFrame.new(0, 6, 0.9), BRASS, Enum.Material.Metal)
		part(shell, Vector3.new(15, 0.7, 1.2), cf * CFrame.new(0, -14, 0.9), BRASS, Enum.Material.Metal)
		local arch = cyl(shell, 0.6, 15, Vector3.new(0, 0, 0), AMBER, Enum.Material.Neon)
		arch.Transparency = 0.2
		arch.CFrame = cf * CFrame.new(0, WIN_H / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
		local archFrame = cyl(shell, 1.4, 19, Vector3.new(0, 0, 0), OAK, Enum.Material.WoodPlanks)
		archFrame.CFrame = cf * CFrame.new(0, WIN_H / 2, 0.7) * CFrame.Angles(0, math.pi / 2, 0)
		part(shell, Vector3.new(2.4, 3, 2), cf * CFrame.new(0, WIN_H / 2 + 9.6, 1), BRASS, Enum.Material.Metal)
		for r = 0, 6 do
			local ra = (r - 3) * 0.3
			part(shell, Vector3.new(0.8, 6, 0.6), cf * CFrame.new(math.sin(ra) * 11, WIN_H / 2 + 13 + math.cos(ra), 0.9) * CFrame.Angles(0, 0, -ra), BRASS, Enum.Material.Metal)
		end
	end
end

-- 4. DÔME à caissons de bois, nervures de laiton, verrières ambrées dans les anneaux du haut, lanterne et calotte de laiton.
local phiMax = math.rad(80)
local function domePoint(tier)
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
		if tier >= 3 and i % 2 == 0 then
			part(shell, Vector3.new(width - 1.4, 1.2, length - 0.6), cf * CFrame.new(0, 0.9, 0), AMBER, Enum.Material.Neon)
			local glassPart = shell:GetChildren()[#shell:GetChildren()]
			glassPart.Transparency = 0.3
			glassPart.Color = Color3.fromRGB(255, 206, 140)
		else
			part(shell, Vector3.new(width, 2.4, length + 0.4), cf, (tier + i) % 2 == 0 and WALNUT or OAK, Enum.Material.WoodPlanks)
		end
		if i % 2 == 0 then
			local ra = a - math.pi / DOME_N
			local rpos = ringPos(rm, ra, ym)
			part(shell, Vector3.new(1.6, 4.2, length + 0.6), CFrame.lookAt(rpos, rpos + Vector3.new((rB - rA) * math.cos(ra), yB - yA, (rB - rA) * math.sin(ra))), BRASS, Enum.Material.Metal)
		end
	end
	local rr, ry = domePoint(tier + 1)
	for i = 0, DOME_N - 1 do
		local a = (i + 0.5) * 2 * math.pi / DOME_N
		part(shell, Vector3.new(2 * rr * math.tan(math.pi / DOME_N) * 1.1 + 0.4, 1.8, 2.8), tangent(rr, a, ry - 1.1), BRASS_D, Enum.Material.Metal)
	end
end
local topR, topY = domePoint(DOME_TIERS)
-- sous-couche sombre 2,2 studs au-dessus : bouche les interstices (sinon on voit le ciel bleu entre les dalles)
do
	local backing = folder("DomeBacking")
	for tier = 0, DOME_TIERS - 1 do
		local rA, yA = domePoint(tier)
		local rB, yB = domePoint(tier + 1)
		local len = math.sqrt((rA - rB) ^ 2 + (yB - yA) ^ 2)
		local rm, ym = (rA + rB) / 2, (yA + yB) / 2
		local w = 2 * rm * math.tan(math.pi / DOME_N) * 1.25 + 1
		for i = 0, DOME_N - 1 do
			local a = (i + 0.5) * 2 * math.pi / DOME_N
			local pos = ringPos(rm, a, ym)
			local slope = Vector3.new((rB - rA) * math.cos(a), yB - yA, (rB - rA) * math.sin(a))
			part(backing, Vector3.new(w, 0.6, len + 2), CFrame.lookAt(pos, pos + slope) * CFrame.new(0, 2.2, 0), Color3.fromRGB(60, 38, 24))
		end
	end
	cyl(backing, 1, 120, Vector3.new(0, topY + 1.5, 0), Color3.fromRGB(60, 38, 24))
end
cyl(shell, 12, topR * 2 + 2, Vector3.new(0, topY + 6, 0), WALNUT, Enum.Material.WoodPlanks)
for k = 0, 7 do
	local a = k * math.pi / 4
	part(shell, Vector3.new(topR * 0.7, 8, 0.6), CFrame.lookAt(ringPos(topR + 1.2, a, topY + 6), Vector3.new(0, topY + 6, 0)), AMBER, Enum.Material.Neon).Transparency = 0.15
end
cyl(shell, 2.6, topR * 2 + 7, Vector3.new(0, topY + 13.5, 0), BRASS, Enum.Material.Metal)
ball(shell, topR * 1.4, Vector3.new(0, topY + 15, 0), BRASS, Enum.Material.Metal)
cyl(shell, 1.2, topR * 2 - 1, Vector3.new(0, topY - 0.6, 0), AMBER, Enum.Material.Neon).Transparency = 0.3

-- 5. PARQUET : disques de bois épais (0,1) superposés avec 0,06 d'écart, filets de laiton (disques d'or recouverts), rayons et couronne de lames au-dessus de tout.
local y0 = 0.1
local bands = {
	{214, WALNUT}, {204, OAK}, {198, MAPLE}, {196.6, BRASS}, {195.6, MAPLE}, {150.8, BRASS}, {149.8, OAK}, {110.8, BRASS}, {109.8, WALNUT}, {104, MAPLE}, {84.8, BRASS}, {83.8, OAK}, {66, WALNUT},
}
for i, b in ipairs(bands) do cyl(floorF, 0.1, b[1] * 2, Vector3.new(0, y0 + i * 0.06, 0), b[2], Enum.Material.WoodPlanks) end
local topLayer = y0 + #bands * 0.06 + 0.1
for i = 0, 23 do
	local a = i * 2 * math.pi / 24
	part(floorF, Vector3.new(0.6, 0.1, 62), CFrame.lookAt(ringPos(117, a, topLayer), Vector3.new(0, topLayer, 0)), BRASS, Enum.Material.Metal)
	if i % 2 == 0 then
		part(floorF, Vector3.new(4, 0.1, 14), CFrame.lookAt(ringPos(160, a, topLayer + 0.06), Vector3.new(0, topLayer + 0.06, 0)), MAPLE, Enum.Material.WoodPlanks)
	end
end
-- Cases rectangulaires qui se chevauchent : lancer ensuite trim_rotunda_tiles.luau, qui les taille en éventail (sinon elles clignotent).
for i = 0, 47 do
	local a = (i + 0.5) * 2 * math.pi / 48
	part(floorF, Vector3.new(2 * 74 * math.sin(math.pi / 48) + 0.2, 0.1, 11), tangent(74, a, topLayer + 0.12), i % 2 == 0 and MAPLE or WALNUT, Enum.Material.WoodPlanks)
end

-- 6. LUSTRE (grand, bas de 130) : longue chaîne, moyeu, trois couronnes à bras courbes, bougies, pendeloques de cristal, une lumière chaude.
local S = 1.5 -- échelle du lustre
local hubY = 134
bar(chand, Vector3.new(0, topY - 1, 0), Vector3.new(0, hubY + 5 * S, 0), 1.4, BRASS_D)
for _, y in { topY - 14, topY - 28, topY - 42 } do ball(chand, 3.6, Vector3.new(0, y, 0), BRASS, Enum.Material.Metal) end
ball(chand, 10 * S, Vector3.new(0, hubY, 0), BRASS, Enum.Material.Metal)
ball(chand, 5 * S, Vector3.new(0, hubY - 7 * S, 0), BRASS, Enum.Material.Metal)
bar(chand, Vector3.new(0, hubY - 4 * S, 0), Vector3.new(0, hubY - 20 * S, 0), 1.2, BRASS_D)
ball(chand, 3 * S, Vector3.new(0, hubY - 22 * S, 0), Color3.fromRGB(215, 238, 255), Enum.Material.Glass, 0.2).Size = Vector3.new(3 * S, 8 * S, 3 * S)
local tiers = { { r = 12, y = 128, arms = 6, candles = 12 }, { r = 21, y = 121, arms = 8, candles = 18 }, { r = 30, y = 113, arms = 10, candles = 24 } }
for ti, tier in ipairs(tiers) do
	local rr = tier.r * S
	local n = 24
	for i = 0, n - 1 do
		local a = (i + 0.5) * 2 * math.pi / n
		part(chand, Vector3.new(2 * rr * math.sin(math.pi / n) + 0.4, 1.2, 1.8), tangent(rr, a, tier.y), BRASS, Enum.Material.Metal)
	end
	for k = 0, tier.arms - 1 do
		local a = k * 2 * math.pi / tier.arms + ti * 0.2
		local pts = {}
		for s = 0, 4 do
			local t = s / 4
			local y = hubY - 2 * S - (ti - 1) * 4 * S + math.sin(t * math.pi) * 8 * S - (hubY - 2 * S - (ti - 1) * 4 * S - tier.y) * t
			pts[#pts + 1] = ringPos(3 * S + (rr - 3 * S) * t, a, y)
		end
		for s = 1, #pts - 1 do bar(chand, pts[s], pts[s + 1], 1.3, BRASS) end
	end
	for i = 0, tier.candles - 1 do
		local base = ringPos(rr, i * 2 * math.pi / tier.candles, tier.y + 0.6)
		cyl(chand, 4.4, 1.5, base + Vector3.new(0, 2.6, 0), CREAM, Enum.Material.SmoothPlastic)
		ball(chand, 1.6, base + Vector3.new(0, 5.8, 0), FLAME, Enum.Material.Neon).Size = Vector3.new(1.2, 2.2, 1.2)
	end
	for i = 0, 11 do
		local top = ringPos(rr, i * 2 * math.pi / 12 + 0.1, tier.y - 0.6)
		local drop = ball(chand, 1.6, top - Vector3.new(0, 3, 0), Color3.fromRGB(215, 238, 255), Enum.Material.Glass, 0.25)
		drop.Size = Vector3.new(1.4, 4.2, 1.4)
	end
end
local lamp = Instance.new("Part")
lamp.Name = "LightSource"; lamp.Anchored = true; lamp.CanCollide = false; lamp.CastShadow = false; lamp.Transparency = 1
lamp.Size = Vector3.new(1, 1, 1); lamp.Position = Vector3.new(0, 112, 0); lamp.Parent = chand
local light = Instance.new("PointLight")
light.Range = 200; light.Brightness = 1.6; light.Color = Color3.fromRGB(255, 220, 170); light.Shadows = false; light.Parent = lamp

-- 7. DÉCOR DE MUSÉE
local PAINT = {
	{ sky = Color3.fromRGB(120, 170, 215), ground = Color3.fromRGB(70, 110, 70), accent = Color3.fromRGB(250, 220, 120) },
	{ sky = Color3.fromRGB(230, 170, 110), ground = Color3.fromRGB(110, 70, 50), accent = Color3.fromRGB(190, 60, 50) },
	{ sky = Color3.fromRGB(30, 50, 100), ground = Color3.fromRGB(20, 30, 60), accent = Color3.fromRGB(240, 220, 130) },
	{ sky = Color3.fromRGB(190, 200, 170), ground = Color3.fromRGB(100, 120, 80), accent = Color3.fromRGB(230, 130, 140) },
}
-- toiles peintes par tools/art/gen_paintings.py (téléversées)
local LANDSCAPES = { "rbxassetid://93009331749103", "rbxassetid://137871899691381", "rbxassetid://101924722332872", "rbxassetid://77083116150973" }
local PORTRAITS = { "rbxassetid://84568534768475", "rbxassetid://101751176868170", "rbxassetid://138741265622544" }
local pi, li, pj = 0, 0, 0
for k = 0, 11 do
	for _, off in { -9.2, 9.2 } do
		pi += 1
		local base = tangent(R - WALL_T / 2 - 0.8, math.rad(k * 30 + off), 42)
		local portrait = pi % 3 == 0
		local w, h = (portrait and 10 or 16) * 1.9, (portrait and 15 or 11) * 1.9
		part(paintings, Vector3.new(w + 4.5, h + 4.5, 1.0), base, BRASS, Enum.Material.Metal)
		local canvas = part(paintings, Vector3.new(w, h, 0.4), base * CFrame.new(0, 0, -0.7), Color3.new(1, 1, 1))
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Front
		if portrait then
			pj += 1
			decal.Texture = PORTRAITS[(pj - 1) % #PORTRAITS + 1]
		else
			li += 1
			decal.Texture = LANDSCAPES[(li - 1) % #LANDSCAPES + 1]
		end
		decal.Parent = canvas
		part(paintings, Vector3.new(9.5, 2.6, 0.6), base * CFrame.new(0, -h / 2 - 5, -0.3), BRASS, Enum.Material.Metal)
		part(paintings, Vector3.new(w * 0.6, 1.1, 1.5), base * CFrame.new(0, h / 2 + 4.5, -1.2), AMBER, Enum.Material.Neon)
	end
end
for k = 0, 11 do
	for _, off in { -2.6, 2.6 } do
		local cf = tangent(R - WALL_T / 2 - 0.8, math.rad(15 + k * 30 + off), 27)
		part(sconces, Vector3.new(1.6, 5, 1.2), cf, BRASS, Enum.Material.Metal)
		ball(sconces, 2.4, (cf * CFrame.new(0, 0.8, 1.2)).Position, AMBER, Enum.Material.Neon, 0.1)
	end
end

local function loadMeshes(assetId)
	local ok, model = pcall(function() return IS:LoadAsset(assetId) end)
	local found = {}
	if ok and model ~= nil then
		for _, d in model:GetDescendants() do if d:IsA("MeshPart") then found[d.Name] = d end end
	end
	return found, ok and model or nil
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
	part(statues, Vector3.new(9, 1.2, 9), face * CFrame.new(0, 0.7, 0), BRASS, Enum.Material.Metal)
	part(statues, Vector3.new(8, 4.2, 8), face * CFrame.new(0, 3.5, 0), IVORY, Enum.Material.Marble)
	part(statues, Vector3.new(9, 0.8, 9), face * CFrame.new(0, 6.0, 0), BRASS, Enum.Material.Metal)
	part(statues, Vector3.new(3.4, 0.8, 0.3), face * CFrame.new(0, 3.2, 4.2), BRASS, Enum.Material.Metal)
	local template = entry[1][entry[2]]
	if template ~= nil then
		local m = template:Clone()
		local s = m.Size
		m.Size = s * (entry[4] / math.max(s.X, s.Y, s.Z))
		m.TextureID = ATLAS[entry[3]]
		m.Color = Color3.new(1, 1, 1)
		m.Anchored = true; m.CanCollide = false; m.CanQuery = false; m.CastShadow = false
		m.CFrame = face * CFrame.new(0, 6.5 + m.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		m.Parent = statues
		count += 1
	end
	for _, side in { -1, 1 } do
		local at = face * CFrame.new(side * 8.4, 0, 0)
		cyl(plants, 3.4, 3.6, (at * CFrame.new(0, 1.7, 0)).Position, BRASS_D, Enum.Material.Metal)
		ball(plants, 5, (at * CFrame.new(0, 6.2, 0)).Position, PLANT, Enum.Material.Grass)
	end
	local bench = face * CFrame.new(0, 0, 14)
	part(benches, Vector3.new(11, 1.2, 3.6), bench * CFrame.new(0, 2.6, 0), BURG, Enum.Material.Fabric)
	part(benches, Vector3.new(11.4, 0.8, 4), bench * CFrame.new(0, 1.8, 0), WALNUT, Enum.Material.WoodPlanks)
	for _, dx in { -4.6, 4.6 } do part(benches, Vector3.new(0.9, 1.4, 3), bench * CFrame.new(dx, 0.7, 0), BRASS, Enum.Material.Metal) end
end
if claModel ~= nil then claModel:Destroy() end
if egyModel ~= nil then egyModel:Destroy() end

-- bannières de velours entre les colonnes
do
	local banners = folder("Banners", decor)
	for k = 0, COLUMN_COUNT - 1 do
		local a = math.rad(15 + k * 30)
		local cf = CFrame.lookAt(ringPos(COLUMN_R - 5.6, a, 78), Vector3.new(0, 78, 0))
		part(banners, Vector3.new(10, 40, 0.5), cf, BURG, Enum.Material.Fabric)
		part(banners, Vector3.new(10.8, 1.2, 0.9), cf * CFrame.new(0, 20.6, 0), BRASS, Enum.Material.Metal)
		part(banners, Vector3.new(1.4, 1.4, 0.9), cf * CFrame.new(0, -20.6, 0), BRASS, Enum.Material.Metal)
		for _, s in { -1, 1 } do part(banners, Vector3.new(0.8, 40, 0.7), cf * CFrame.new(s * 5.2, 0, 0), BRASS, Enum.Material.Metal) end
		part(banners, Vector3.new(6, 6, 0.4), cf * CFrame.new(0, 6, -0.4) * CFrame.Angles(0, 0, math.pi / 4), BRASS, Enum.Material.Metal)
		part(banners, Vector3.new(3, 3, 0.5), cf * CFrame.new(0, 6, -0.6) * CFrame.Angles(0, 0, math.pi / 4), GREEN)
		part(banners, Vector3.new(6.4, 0.8, 0.5), cf * CFrame.new(0, -6, -0.4), BRASS, Enum.Material.Metal)
		part(banners, Vector3.new(4, 0.8, 0.5), cf * CFrame.new(0, -9, -0.4), BRASS, Enum.Material.Metal)
	end
end

local POSTS, RP = 20, 30
local postPos = {}
for i = 0, POSTS - 1 do
	local p = ringPos(RP, i * 2 * math.pi / POSTS, 0)
	postPos[i + 1] = p
	cyl(ropes, 3.8, 0.8, Vector3.new(p.X, 1.9, p.Z), BRASS, Enum.Material.Metal)
	ball(ropes, 1.3, Vector3.new(p.X, 4.2, p.Z), BRASS, Enum.Material.Metal)
end
for i = 1, POSTS do
	local p0, p1 = postPos[i], postPos[i % POSTS + 1]
	local a, b = Vector3.new(p0.X, 3, p0.Z), Vector3.new(p1.X, 3, p1.Z)
	part(ropes, Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), BURG, Enum.Material.Fabric)
end

local signCF = tangent(R - WALL_T / 2 - 1.2, math.rad(270), 66)
part(signs, Vector3.new(119, 20.4, 1.6), signCF, WALNUT, Enum.Material.WoodPlanks)
for _, dy in { 9.9, -9.9 } do part(signs, Vector3.new(122.4, 2, 2.4), signCF * CFrame.new(0, dy, -0.4), BRASS, Enum.Material.Metal) end
for _, dx in { -60.5, 60.5 } do part(signs, Vector3.new(2, 22.4, 2.4), signCF * CFrame.new(dx, 0, -0.4), BRASS, Enum.Material.Metal) end
local board = part(signs, Vector3.new(112, 15.3, 0.4), signCF * CFrame.new(0, 0, -1.0), Color3.fromRGB(26, 20, 16), Enum.Material.SmoothPlastic)
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front; gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; gui.PixelsPerStud = 40; gui.Parent = board
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1); label.BackgroundTransparency = 1; label.TextScaled = true
label.Font = Enum.Font.Bodoni; label.TextColor3 = Color3.fromRGB(240, 200, 110); label.Text = "RELIC RUSH  ·  MUSÉE DES RELIQUES"; label.Parent = gui
for _, dx in { -47.6, 47.6 } do
	local gem = part(signs, Vector3.new(4.4, 4.4, 0.6), signCF * CFrame.new(dx, 0, -1.5), Color3.fromRGB(192, 64, 42), Enum.Material.Neon)
	gem.CFrame = gem.CFrame * CFrame.Angles(0, 0, math.pi / 4)
end

-- plaques « Sign » des musées : bois et cadre de laiton
local signFrames = folder("SignFrames", decor)
for _, m in workspace.Museums:GetChildren() do
	local sign = m:FindFirstChild("Sign")
	if sign ~= nil then
		sign.Color = Color3.fromRGB(62, 38, 24)
		sign.Material = Enum.Material.WoodPlanks
		local sg = sign:FindFirstChild("SignGui")
		local ownerLabel = sg and sg:FindFirstChild("Owner")
		if ownerLabel ~= nil then
			ownerLabel.Font = Enum.Font.Bodoni
			ownerLabel.TextColor3 = Color3.fromRGB(240, 200, 110)
		end
		for _, spec in { { Vector3.new(15.4, 0.7, 0.9), Vector3.new(0, 2.15, 0) }, { Vector3.new(15.4, 0.7, 0.9), Vector3.new(0, -2.15, 0) }, { Vector3.new(0.7, 4.6, 0.9), Vector3.new(7.35, 0, 0) }, { Vector3.new(0.7, 4.6, 0.9), Vector3.new(-7.35, 0, 0) } } do
			part(signFrames, spec[1], sign.CFrame * CFrame.new(spec[2]), BRASS, Enum.Material.Metal)
		end
	end
end

-- 8. LUMIÈRE chaude de galerie + faisceaux du tapis discrets
Lighting.ClockTime = 15.5
Lighting.Ambient = Color3.fromRGB(96, 76, 60)
Lighting.OutdoorAmbient = Color3.fromRGB(150, 124, 98)
Lighting.Brightness = 2.4
Lighting.ColorShift_Top = Color3.fromRGB(255, 226, 184)
Lighting.EnvironmentDiffuseScale = 0.4
Lighting.EnvironmentSpecularScale = 0.3
for _, name in { "WarmTone", "WarmBloom" } do local e = Lighting:FindFirstChild(name); if e ~= nil then e:Destroy() end end
local cc = Instance.new("ColorCorrectionEffect"); cc.Name = "WarmTone"
cc.TintColor = Color3.fromRGB(255, 246, 232); cc.Saturation = 0.05; cc.Contrast = 0.06; cc.Parent = Lighting
local bloom = Instance.new("BloomEffect"); bloom.Name = "WarmBloom"
bloom.Intensity = 0.3; bloom.Size = 20; bloom.Threshold = 1.7; bloom.Parent = Lighting
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere ~= nil then atmosphere.Density = 0; atmosphere.Haze = 0 end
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
return string.format("Rotonde v3 : %d pièces, mur %d, sommet du dôme %.0f", count, WALL_H, topY)
