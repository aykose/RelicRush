--!nocheck
-- Reliques en Parts Roblox (refonte « plus Roblox », 2026-12-20) : modèles de RÉFÉRENCE du style, construits dans
-- Workspace.MapDrafts.RelicGallery (brouillon, jamais chargé par le jeu). Étape suivante : refaire chacune en UN maillage
-- Blender d'après ce modèle (perf mobile). Lancer depuis la barre de commande de Studio ou execute_luau (mode Édition).
-- Style : vraies couleurs (la rareté se voit à l'aura), formes rondes et lisses, 3-4 couleurs + or, 10-35 parts, ~6 studs.
-- Peintures : vraies œuvres du domaine public (Wikimedia), recadrées sur un détail sans nudité quand il le faut.

local RGB = Color3.fromRGB
local GOLD, GOLD_D = RGB(240, 186, 60), RGB(196, 140, 34)
local MARBLE, MARBLE_D = RGB(244, 242, 236), RGB(218, 214, 206)
local BRONZE, BRONZE_L = RGB(78, 98, 80), RGB(112, 134, 108)
local LAPIS, TURQ, BLACK, WHITE = RGB(36, 70, 190), RGB(44, 196, 186), RGB(26, 24, 30), RGB(250, 248, 240)
local SAND, RED, CREAM, WOOD = RGB(226, 192, 132), RGB(200, 58, 48), RGB(246, 232, 200), RGB(150, 98, 54)
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local SPHERE, HEAD = Enum.MeshType.Sphere, Enum.MeshType.Head
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylindre debout
local AXZ = CFrame.Angles(0, math.rad(90), 0) -- cylindre dont l'axe pointe vers la caméra (-Z = face)
local NEON = Enum.Material.Neon

local function P(parent, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new(opts.wedge and "WedgePart" or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = opts.mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	if opts.shape then
		p.Shape = opts.shape
	end
	if opts.mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = opts.mesh
		m.Parent = p
	end
	p.Parent = parent
	return p
end
local function E(m, size, cf, color, mat) -- ellipsoïde
	return P(m, size, cf, color, { mesh = SPHERE, mat = mat })
end
local function B(m, d, cf, color, mat) -- boule
	return P(m, Vector3.new(d, d, d), cf, color, { shape = BALL, mat = mat })
end
local function Cy(m, h, d, cf, color, mat) -- cylindre debout
	return P(m, Vector3.new(h, d, d), cf * UP, color, { shape = CYL, mat = mat })
end
local function Disc(m, t, d, cf, color, mat) -- disque face caméra
	return P(m, Vector3.new(t, d, d), cf * AXZ, color, { shape = CYL, mat = mat })
end
local function limb(m, a: Vector3, b: Vector3, t, color) -- bloc tendu entre deux points
	return P(m, Vector3.new(t, t, (b - a).Magnitude + t * 0.4), CFrame.lookAt((a + b) / 2, b), color)
end
local function ring(m, center: CFrame, r, count, d, color, from, to) -- anneau de boules dans le plan XY (face caméra)
	from, to = from or 0, to or 360
	for i = 0, count - 1 do
		local a = math.rad(from + (to - from) * i / math.max(1, count - (to - from == 360 and 0 or 1)))
		B(m, d, center * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0), color)
	end
end
local function face(h)
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Front
	d.Texture = "rbxasset://textures/face.png"
	d.Parent = h
	return h
end
local function head(m, cf, color, hair) -- tête Roblox + calotte de cheveux (facultative)
	local h = P(m, Vector3.new(1.3, 1.3, 1.3), cf, color, { mesh = HEAD })
	if hair then
		E(m, Vector3.new(1.42, 0.95, 1.42), cf * CFrame.new(0, 0.38, 0.12), hair)
		for _, spec in { { 0.62, 0.32, 8 }, { 0.42, 0.58, 6 }, { 0, 0.72, 1 } } do
			for i = 0, spec[3] - 1 do
				local a = math.rad(i * 360 / spec[3] + 20)
				local x, z = math.cos(a) * spec[1], math.sin(a) * spec[1] + 0.12
				if not (z < -0.35 and spec[2] < 0.5) then
					B(m, 0.36, cf * CFrame.new(x, spec[2], z), hair)
				end
			end
		end
	end
	return h
end
local function plinth(m, o, color, w)
	w = w or 2.6
	P(m, Vector3.new(w, 0.7, w * 0.85), CFrame.new(o + Vector3.new(0, 0.35, 0)), color or MARBLE_D)
	P(m, Vector3.new(w + 0.1, 0.15, w * 0.85 + 0.1), CFrame.new(o + Vector3.new(0, 0.72, 0)), GOLD)
	P(m, Vector3.new(w * 0.45, 0.34, 0.08), CFrame.new(o + Vector3.new(0, 0.35, -w * 0.425 - 0.02)), GOLD)
	return 0.8
end

-- Peintures (images téléversées le 2026-12-20). Le 2026-12-20, les 6 œuvres à risque pour la modération (nu, violence)
-- et Le Baiser sont REMPLACÉES par des œuvres sans personnage dénudé ni couple ; les ids restent (sauvegardes) :
-- art_olympia = La Chambre à Arles, art_birth_venus = La Femme à l'ombrelle, art_liberty = Surpris ! (Rousseau),
-- art_medusa_raft = Le Voyageur contemplant une mer de nuages, art_kiss = Les Ménines, art_creation_adam = La Tour de Babel,
-- art_vitruvian = La Dame à l'hermine. Images téléversées le 2026-12-20.
local PAINTINGS = {
	art_milkmaid = { "rbxassetid://96196866646284", 0.89, "rect" },
	art_sunflowers = { "rbxassetid://74365259040298", 0.79, "rect" },
	art_scream = { "rbxassetid://91786232723717", 0.81, "rect" },
	art_gleaners = { "rbxassetid://96025334319125", 1.33, "rect" },
	art_olympia = { "rbxassetid://78219437480485", 1.26, "rect" },
	art_great_wave = { "rbxassetid://115434164377117", 1.49, "dark" },
	art_birth_venus = { "rbxassetid://120185906663384", 0.805, "rect" },
	art_liberty = { "rbxassetid://71425208824452", 1.25, "rect" },
	art_water_lilies = { "rbxassetid://102369470095684", 2.34, "rect" },
	art_medusa_raft = { "rbxassetid://102926311175103", 0.78, "dark" },
	art_pearl_girl = { "rbxassetid://106430645278638", 0.84, "ornate", RGB(190, 120, 255) },
	-- art_kiss : l'image du Baiser a valu un avertissement de la modération (2026-12-20) ; remplacée par Les Ménines. Ne JAMAIS téléverser Le Baiser.
	art_kiss = { "rbxassetid://108402718230487", 0.869, "ornate", RGB(190, 120, 255) },
	art_starry_night = { "rbxassetid://125654740246342", 1.25, "ornate", RGB(190, 120, 255) },
	art_impression = { "rbxassetid://107335686763607", 1.29, "ornate", RGB(190, 120, 255) },
	art_creation_adam = { "rbxassetid://100911200933086", 1.366, "ornate", RGB(255, 90, 90) },
	art_last_supper = { "rbxassetid://94777820615043", 2.0, "ornate", RGB(255, 230, 90) },
	art_vitruvian = { "rbxassetid://134747823219246", 0.744, "ornate", RGB(255, 230, 90) },
	art_mona_lisa = { "rbxassetid://120369807573591", 0.667, "ornate", RGB(120, 230, 255) },
}

local function painting(m, o, spec)
	local image, aspect, style, accent = spec[1], spec[2], spec[3], spec[4]
	local maxW, maxH = (aspect > 1.6) and 5.4 or 4.4, 4.6
	local cw = maxW - 1.1
	local ch = cw / aspect
	if ch > maxH - 1.1 then
		ch = maxH - 1.1
		cw = ch * aspect
	end
	local Bd = 0.5
	local W, H = cw + 2 * Bd, ch + 2 * Bd
	local c = CFrame.new(o + Vector3.new(0, H / 2 + 0.55, 0))
	local frame = style == "dark" and RGB(70, 44, 26) or GOLD
	P(m, Vector3.new(W - 0.2, H - 0.2, 0.15), c * CFrame.new(0, 0, 0.14), RGB(50, 32, 20))
	local canvas = P(m, Vector3.new(cw + 0.06, ch + 0.06, 0.1), c * CFrame.new(0, 0, 0.03), RGB(255, 255, 255))
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Front
	d.Texture = image or ""
	d.Parent = canvas
	P(m, Vector3.new(W, Bd, 0.6), c * CFrame.new(0, (H - Bd) / 2, 0), frame)
	P(m, Vector3.new(W, Bd, 0.6), c * CFrame.new(0, -(H - Bd) / 2, 0), frame)
	P(m, Vector3.new(Bd, H, 0.6), c * CFrame.new((W - Bd) / 2, 0, 0), frame)
	P(m, Vector3.new(Bd, H, 0.6), c * CFrame.new(-(W - Bd) / 2, 0, 0), frame)
	P(m, Vector3.new(cw + 0.1, 0.12, 0.12), c * CFrame.new(0, ch / 2 + 0.02, -0.28), GOLD_D)
	if style ~= "dark" then
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				B(m, 0.75, c * CFrame.new(x * (W - Bd) / 2, y * (H - Bd) / 2, -0.1), GOLD_D)
			end
		end
	end
	if style == "ornate" then
		E(m, Vector3.new(1.3, 0.85, 0.5), c * CFrame.new(0, H / 2 + 0.28, 0), GOLD)
		B(m, 0.45, c * CFrame.new(0, H / 2 + 0.32, -0.25), accent, NEON)
	end
	for _, s in { -1, 1 } do
		P(
			m,
			Vector3.new(0.28, H * 0.6, 0.28),
			CFrame.new(o + Vector3.new(s * (W / 2 - 0.6), H * 0.28, 0.55)) * CFrame.Angles(math.rad(-12), 0, 0),
			RGB(90, 56, 30)
		)
	end
end

local BUILD = {}

-- ======================= AILE CLASSIQUE =======================

BUILD.art_palette = function(m, o)
	local base = CFrame.new(o + Vector3.new(0, 2.2, 0)) * CFrame.Angles(math.rad(-55), 0, math.rad(-8))
	E(m, Vector3.new(4.6, 0.4, 3.4), base, RGB(214, 160, 96))
	P(m, Vector3.new(0.45, 0.7, 0.7), base * CFrame.new(1.4, 0, 0.6) * UP, RGB(120, 80, 44), { shape = CYL })
	local paints =
		{ RGB(230, 50, 50), RGB(40, 110, 230), RGB(250, 210, 40), RGB(60, 190, 80), WHITE, RGB(170, 70, 200) }
	local spots = { { -1.5, -0.4 }, { -0.8, -1.0 }, { 0.1, -1.15 }, { 0.95, -0.85 }, { -1.3, 0.55 }, { -0.4, 0.9 } }
	for i, c in paints do
		E(m, Vector3.new(0.75, 0.4, 0.75), base * CFrame.new(spots[i][1], 0.2, spots[i][2]), c)
	end
	local brush = base * CFrame.new(0.3, 0.45, 0.1) * CFrame.Angles(0, math.rad(30), 0)
	P(m, Vector3.new(3.6, 0.28, 0.28), brush, RGB(150, 40, 40), { shape = CYL })
	P(m, Vector3.new(0.4, 0.34, 0.34), brush * CFrame.new(-1.9, 0, 0), GOLD, { shape = CYL })
	E(m, Vector3.new(0.7, 0.4, 0.4), brush * CFrame.new(-2.4, 0, 0), RGB(40, 110, 230))
end

BUILD.art_easel = function(m, o)
	local wood = RGB(176, 118, 66)
	limb(m, o + Vector3.new(-1.2, 0, -0.3), o + Vector3.new(-0.25, 5.6, 0.1), 0.3, wood)
	limb(m, o + Vector3.new(1.2, 0, -0.3), o + Vector3.new(0.25, 5.6, 0.1), 0.3, wood)
	limb(m, o + Vector3.new(0, 0, 1.4), o + Vector3.new(0, 5.2, 0.15), 0.28, wood)
	P(m, Vector3.new(2.6, 0.3, 0.5), CFrame.new(o + Vector3.new(0, 1.7, -0.25)), wood)
	local c = CFrame.new(o + Vector3.new(0, 3.3, -0.35)) * CFrame.Angles(math.rad(-6), 0, 0)
	P(m, Vector3.new(2.8, 2.6, 0.16), c, CREAM)
	P(m, Vector3.new(2.7, 0.9, 0.05), c * CFrame.new(0, -0.8, -0.09), RGB(100, 190, 90)) -- colline
	P(m, Vector3.new(2.7, 1.6, 0.05), c * CFrame.new(0, 0.45, -0.085), RGB(120, 190, 240)) -- ciel
	Disc(m, 0.05, 0.6, c * CFrame.new(0.7, 0.7, -0.12), RGB(250, 210, 50))
	E(m, Vector3.new(0.9, 0.5, 0.06), c * CFrame.new(-0.5, -0.35, -0.12), RGB(60, 150, 70))
end

BUILD.art_plaster_bust = function(m, o)
	local PL = RGB(238, 234, 224)
	Cy(m, 1.4, 1.5, CFrame.new(o + Vector3.new(0, 0.7, 0)), MARBLE_D)
	Cy(m, 0.2, 1.8, CFrame.new(o + Vector3.new(0, 1.5, 0)), GOLD)
	E(m, Vector3.new(3.0, 1.6, 1.5), CFrame.new(o + Vector3.new(0, 2.4, 0)), PL)
	Cy(m, 0.7, 0.75, CFrame.new(o + Vector3.new(0, 3.3, 0)), PL)
	head(m, CFrame.new(o + Vector3.new(0, 4.15, 0)) * CFrame.Angles(0, math.rad(-15), 0), PL, MARBLE_D)
	E(m, Vector3.new(0.45, 0.6, 0.5), CFrame.new(o + Vector3.new(0, 3.65, -0.62)), PL) -- barbe courte
end

BUILD.art_greek_mask = function(m, o)
	P(m, Vector3.new(0.25, 2.2, 0.25), CFrame.new(o + Vector3.new(0, 1.1, 0.2)), WOOD)
	local c = CFrame.new(o + Vector3.new(0, 3.6, 0)) * CFrame.Angles(0, 0, math.rad(-8))
	E(m, Vector3.new(2.8, 3.4, 1.0), c, RGB(250, 232, 190))
	E(m, Vector3.new(2.9, 1.2, 1.05), c * CFrame.new(0, 1.3, 0.05), GOLD) -- couronne
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.75, 0.45, 0.3), c * CFrame.new(s * 0.6, 0.35, -0.42), BLACK)
		E(m, Vector3.new(0.6, 0.25, 0.25), c * CFrame.new(s * 0.62, 0.75, -0.44), RGB(150, 60, 40))
		E(m, Vector3.new(0.55, 0.35, 0.2), c * CFrame.new(s * 0.9, -0.3, -0.42), RGB(240, 140, 130)) -- joues
		B(m, 0.5, c * CFrame.new(s * 0.9, 1.75, -0.2), RGB(70, 160, 70)) -- feuilles de laurier
	end
	E(m, Vector3.new(1.3, 0.55, 0.3), c * CFrame.new(0, -0.75, -0.42), BLACK) -- grand sourire
	E(m, Vector3.new(1.0, 0.25, 0.25), c * CFrame.new(0, -0.6, -0.48), RGB(250, 232, 190))
	P(m, Vector3.new(0.2, 1.6, 0.08), c * CFrame.new(1.45, -0.9, 0) * CFrame.Angles(0, 0, math.rad(15)), RED) -- ruban
end

BUILD.art_gold_brush = function(m, o)
	Cy(m, 1.6, 1.8, CFrame.new(o + Vector3.new(0, 0.8, 0)), RGB(60, 110, 200))
	Cy(m, 0.2, 1.95, CFrame.new(o + Vector3.new(0, 1.55, 0)), GOLD)
	local axis = CFrame.new(o + Vector3.new(0, 3.3, 0)) * CFrame.Angles(0, 0, math.rad(10))
	Cy(m, 3.6, 0.42, axis, GOLD)
	Cy(m, 0.6, 0.55, axis * CFrame.new(0, 1.9, 0), RGB(200, 210, 225))
	E(m, Vector3.new(0.8, 1.3, 0.8), axis * CFrame.new(0, 2.7, 0), RGB(90, 60, 40))
	E(m, Vector3.new(0.7, 0.6, 0.7), axis * CFrame.new(0, 3.2, 0), GOLD_D)
	B(m, 0.35, axis * CFrame.new(0.5, 3.6, -0.2), RGB(255, 240, 160), NEON)
	B(m, 0.25, axis * CFrame.new(-0.6, 3.0, -0.2), RGB(255, 240, 160), NEON)
end

BUILD.art_charcoal = function(m, o)
	local tray = CFrame.new(o + Vector3.new(0, 0.35, 0))
	P(m, Vector3.new(3.6, 0.7, 2.4), tray, WOOD)
	P(m, Vector3.new(3.3, 0.3, 2.1), tray * CFrame.new(0, 0.25, 0), RGB(200, 160, 110))
	local paper = CFrame.new(o + Vector3.new(0, 2.6, 0.5)) * CFrame.Angles(math.rad(-20), 0, 0)
	P(m, Vector3.new(3.2, 3.6, 0.08), paper, CREAM)
	for i, l in { { -0.6, 0.6, 1.6, 20 }, { 0.3, 0.2, 1.8, -10 }, { -0.2, -0.6, 1.4, 35 }, { 0.5, -1.1, 1.0, -30 } } do
		P(
			m,
			Vector3.new(l[3], 0.12, 0.04),
			paper * CFrame.new(l[1], l[2], -0.06) * CFrame.Angles(0, 0, math.rad(l[4])),
			RGB(60, 60, 66)
		)
	end
	for i = 0, 3 do
		Cy(
			m,
			2.4,
			0.32,
			tray * CFrame.new(-1.1 + i * 0.55, 0.6, -0.4) * CFrame.Angles(math.rad(90), 0, math.rad(8 * i)),
			BLACK
		)
	end
end

BUILD.art_sketchbook = function(m, o)
	local c = CFrame.new(o + Vector3.new(0, 2.3, 0)) * CFrame.Angles(math.rad(-50), 0, 0)
	for _, s in { -1, 1 } do
		local half = c * CFrame.new(s * 1.15, 0, 0) * CFrame.Angles(0, 0, math.rad(-s * 10))
		P(m, Vector3.new(2.3, 0.18, 3.2), half * CFrame.new(0, -0.12, 0), RGB(120, 50, 40))
		P(m, Vector3.new(2.15, 0.14, 3.0), half, CREAM)
	end
	Cy(m, 3.2, 0.3, c * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0, 0.05), RGB(120, 50, 40))
	for i, l in { { 1.0, 0.8, 1.2, 15 }, { 1.2, 0.1, 1.5, -5 }, { 0.9, -0.7, 1.0, 25 } } do
		P(
			m,
			Vector3.new(l[3], 0.06, 0.1),
			c * CFrame.new(l[1], 0.09, l[2]) * CFrame.Angles(0, math.rad(l[4]), 0),
			RGB(70, 70, 80)
		)
	end
	E(m, Vector3.new(0.9, 0.08, 0.9), c * CFrame.new(-1.1, 0.09, 0.3), RGB(240, 140, 60)) -- tache de couleur
	local pencil = c * CFrame.new(-0.9, 0.3, -0.6) * CFrame.Angles(0, math.rad(40), 0)
	P(m, Vector3.new(2.6, 0.26, 0.26), pencil, RGB(250, 200, 40), { shape = CYL })
	P(m, Vector3.new(0.4, 0.2, 0.2), pencil * CFrame.new(-1.45, 0, 0), RGB(240, 200, 160), { shape = CYL })
	P(m, Vector3.new(0.3, 0.27, 0.27), pencil * CFrame.new(1.4, 0, 0), RGB(240, 120, 140), { shape = CYL })
end

BUILD.art_amphora = function(m, o)
	local TERRA = RGB(222, 112, 50)
	local function at(y)
		return CFrame.new(o + Vector3.new(0, y, 0))
	end
	Cy(m, 0.4, 1.7, at(0.2), BLACK)
	Cy(m, 0.6, 1.0, at(0.65), TERRA)
	E(m, Vector3.new(3.3, 3.4, 3.3), at(2.5), TERRA)
	Cy(m, 0.9, 3.42, at(2.5), BLACK)
	Cy(m, 0.14, 3.45, at(2.0), GOLD)
	Cy(m, 0.14, 3.45, at(3.0), GOLD)
	Cy(m, 1.5, 1.25, at(4.55), TERRA)
	Cy(m, 0.4, 1.9, at(5.35), BLACK)
	Cy(m, 0.12, 1.95, at(5.58), CREAM)
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.4, 1.5, 0.4), at(4.25) * CFrame.new(s * 1.3, 0, 0), BLACK)
		P(m, Vector3.new(0.8, 0.4, 0.4), at(4.95) * CFrame.new(s * 1.0, 0, 0), BLACK)
	end
end

-- Statues v2 (2026-12-20) : couleurs de jouet ou matière iconique, silhouettes qu'un enfant reconnaît.
-- Le marbre blanc est abandonné (illisible en petit). Vénus de Milo, Victoire de Samothrace et Pietà sont remplacées
-- par la Statue de la Liberté, un Moaï et un Guerrier de terre cuite (à reporter dans Config/Relics après validation).
local SKIN, HAIR = RGB(240, 196, 150), RGB(104, 64, 36)

-- Tunique : le torse prend la couleur du vêtement, on ajoute la jupe, une ceinture d'or et une bande d'épaule.
-- Règle : aucune statue au corps nu (jeu tout public, modération Roblox).
-- `skirt` = hauteur de la jupe. Jupe DROITE (bloc) : en ovale, elle faisait un slip ou une couche autour des hanches.
local function tunic(m, t, dark, skirt)
	local cf, s = t.CFrame, t.Size
	skirt = skirt or 1.3
	P(m, Vector3.new(s.X + 0.2, skirt, s.Z + 0.15), cf * CFrame.new(0, -s.Y / 2 - skirt / 2 + 0.15, 0), t.Color)
	P(m, Vector3.new(s.X + 0.06, 0.2, s.Z + 0.06), cf * CFrame.new(0, -s.Y / 2 + 0.1, 0), GOLD)
	P(
		m,
		Vector3.new(0.5, s.Y + 0.1, s.Z + 0.04),
		cf * CFrame.new(0.35, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-30)),
		dark
	)
end

BUILD.art_thinker = function(m, o)
	local function v(x, y, z)
		return o + Vector3.new(x, y, z)
	end
	P(m, Vector3.new(3.0, 0.5, 2.8), CFrame.new(v(0, 0.25, 0)), RGB(196, 188, 176))
	P(m, Vector3.new(1.6, 0.3, 0.06), CFrame.new(v(0, 0.25, -1.42)), GOLD)
	local ROCK = RGB(92, 96, 104)
	E(m, Vector3.new(2.3, 1.9, 2.0), CFrame.new(v(0, 1.3, 0.4)), ROCK)
	E(m, Vector3.new(1.3, 1.1, 1.3), CFrame.new(v(-0.8, 0.95, 0.9)), ROCK)
	E(m, Vector3.new(1.7, 0.8, 1.2), CFrame.new(v(0, 2.35, 0.35)), BRONZE)
	for _, s in { -1, 1 } do
		limb(m, v(s * 0.42, 2.35, 0.3), v(s * 0.45, 2.45, -1.15), 0.82, BRONZE)
		limb(m, v(s * 0.45, 2.35, -1.2), v(s * 0.42, 0.75, -1.05), 0.74, BRONZE)
		E(m, Vector3.new(0.75, 0.4, 1.1), CFrame.new(v(s * 0.42, 0.7, -1.35)), BRONZE)
		B(m, 0.84, CFrame.new(v(s * 0.45, 2.42, -1.2)), BRONZE)
	end
	local torso = CFrame.new(v(0, 3.3, -0.05)) * CFrame.Angles(math.rad(-32), math.rad(12), 0)
	E(m, Vector3.new(1.9, 2.1, 1.15), torso, BRONZE)
	B(m, 0.85, torso * CFrame.new(-0.9, 0.62, 0), BRONZE)
	B(m, 0.85, torso * CFrame.new(0.9, 0.62, 0), BRONZE)
	local shoulderR = (torso * CFrame.new(-0.95, 0.6, 0)).Position
	local shoulderL = (torso * CFrame.new(0.95, 0.6, 0)).Position
	local elbowR = v(0.2, 2.8, -1.15)
	local chin = v(-0.05, 3.95, -1.5)
	limb(m, shoulderR, elbowR, 0.68, BRONZE)
	B(m, 0.7, CFrame.new(elbowR), BRONZE)
	limb(m, elbowR, chin + Vector3.new(0, -0.3, 0), 0.62, BRONZE)
	B(m, 0.66, CFrame.new(chin + Vector3.new(0, -0.22, 0.05)), BRONZE_L)
	local elbowL = v(0.95, 2.8, -0.75)
	limb(m, shoulderL, elbowL, 0.68, BRONZE)
	limb(m, elbowL, v(0.6, 2.6, -1.55), 0.62, BRONZE)
	-- tête lisse baissée sur le poing, cheveux en calotte simple (plus de boucles)
	local hd = CFrame.new(v(-0.05, 4.4, -1.25)) * CFrame.Angles(math.rad(-30), math.rad(10), 0)
	P(m, Vector3.new(1.3, 1.3, 1.3), hd, BRONZE, { mesh = HEAD })
	E(m, Vector3.new(1.4, 0.8, 1.4), hd * CFrame.new(0, 0.42, 0.1), RGB(60, 78, 62))
	E(m, Vector3.new(0.5, 0.18, 0.2), hd * CFrame.new(0, 0.12, -0.62), RGB(60, 78, 62)) -- sourcils froncés
end

-- Statue de la Liberté : vert-de-gris, torche dorée levée, couronne à pointes, tablette.
BUILD.art_venus_milo = function(m, o)
	local GREEN, GREEN_D = RGB(110, 190, 160), RGB(78, 150, 124)
	P(m, Vector3.new(2.4, 0.9, 2.4), CFrame.new(o + Vector3.new(0, 0.45, 0)), RGB(196, 188, 176))
	P(m, Vector3.new(2.5, 0.15, 2.5), CFrame.new(o + Vector3.new(0, 0.95, 0)), GOLD)
	local y = 1.0
	local function at(x, yy, z)
		return CFrame.new(o + Vector3.new(x, y + yy, z))
	end
	-- robe droite (cylindre) + ourlet + épaules : les deux boules d'avant faisaient un bonhomme de neige
	Cy(m, 0.5, 2.0, at(0, 0.25, 0), GREEN_D) -- ourlet
	Cy(m, 3.0, 1.7, at(0, 1.75, 0), GREEN) -- robe
	E(m, Vector3.new(2.0, 1.0, 1.45), at(0, 3.2, 0), GREEN) -- épaules
	P(m, Vector3.new(0.3, 3.2, 0.12), at(0.3, 1.9, -0.84) * CFrame.Angles(0, 0, math.rad(-14)), GREEN_D) -- pli de la toge
	P(m, Vector3.new(0.22, 2.4, 0.12), at(-0.4, 1.4, -0.84) * CFrame.Angles(0, 0, math.rad(6)), GREEN_D)
	Cy(m, 0.35, 0.55, at(0, 3.7, -0.05), GREEN) -- cou
	local hd = at(0, 3.95, -0.05)
	P(m, Vector3.new(1.05, 1.05, 1.05), hd, GREEN, { mesh = HEAD })
	Cy(m, 0.22, 1.15, hd * CFrame.new(0, 0.42, 0), GREEN_D)
	for i = 0, 6 do
		local a = math.rad(-90 + (i - 3) * 30)
		P(
			m,
			Vector3.new(0.14, 0.7, 0.14),
			hd
				* CFrame.new(math.sin(a) * 0.5, 0.75, math.cos(a) * -0.5 + 0.05)
				* CFrame.Angles(math.cos(a) * math.rad(25), 0, -math.sin(a) * math.rad(25)),
			GREEN
		)
	end
	-- bras droit levé avec la torche (bras droit = gauche de l'écran, +X)
	limb(m, (at(0.65, 3.25, 0)).Position, (at(0.85, 4.9, 0)).Position, 0.42, GREEN)
	Cy(m, 0.6, 0.32, at(0.88, 5.2, 0), GOLD_D)
	E(m, Vector3.new(0.55, 0.85, 0.55), at(0.88, 5.75, 0), RGB(255, 170, 40), NEON) -- flamme
	-- bras gauche plié qui tient la tablette
	limb(m, (at(-0.7, 3.2, 0)).Position, (at(-0.85, 2.4, -0.4)).Position, 0.4, GREEN)
	P(m, Vector3.new(0.3, 1.2, 0.8), at(-0.95, 2.6, -0.3) * CFrame.Angles(math.rad(-15), 0, math.rad(8)), GREEN_D)
end

-- Moaï de l'île de Pâques : grosse tête de pierre, front lourd, long nez, chapeau rouge (pukao).
BUILD.art_samothrace = function(m, o)
	local STONE, STONE_D = RGB(128, 116, 104), RGB(98, 88, 80)
	P(m, Vector3.new(3.2, 0.7, 2.4), CFrame.new(o + Vector3.new(0, 0.35, 0)), RGB(84, 78, 72)) -- ahu
	P(m, Vector3.new(2.3, 2.0, 1.7), CFrame.new(o + Vector3.new(0, 1.7, 0.1)), STONE) -- torse
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.3, 1.5, 0.3), CFrame.new(o + Vector3.new(s * 1.0, 1.7, -0.72)), STONE_D) -- bras le long du corps
		P(m, Vector3.new(0.9, 0.25, 0.3), CFrame.new(o + Vector3.new(s * 0.55, 1.0, -0.82)), STONE_D) -- mains sur le ventre
	end
	local hd = CFrame.new(o + Vector3.new(0, 4.0, 0.05))
	P(m, Vector3.new(2.0, 2.8, 1.7), hd, STONE)
	P(m, Vector3.new(2.1, 0.45, 0.6), hd * CFrame.new(0, 0.75, -0.75), STONE_D) -- front lourd
	P(m, Vector3.new(0.55, 1.4, 0.6), hd * CFrame.new(0, -0.1, -0.95), STONE) -- long nez
	P(m, Vector3.new(0.8, 0.35, 0.45), hd * CFrame.new(0, -0.72, -0.9), STONE_D) -- narines
	P(m, Vector3.new(1.3, 0.2, 0.2), hd * CFrame.new(0, -1.05, -0.88), STONE_D) -- bouche
	P(m, Vector3.new(1.6, 0.5, 0.9), hd * CFrame.new(0, -1.35, -0.5), STONE) -- menton
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.5, 0.3, 0.12), hd * CFrame.new(s * 0.55, 0.38, -0.86), WHITE) -- yeux de corail
		B(m, 0.2, hd * CFrame.new(s * 0.55, 0.38, -0.92), BLACK)
		P(m, Vector3.new(0.25, 1.6, 0.45), hd * CFrame.new(s * 1.08, 0, 0), STONE_D) -- longues oreilles
	end
	Cy(m, 0.9, 1.7, hd * CFrame.new(0, 1.85, 0.15), RGB(178, 74, 50)) -- pukao
	Cy(m, 0.2, 1.1, hd * CFrame.new(0, 2.35, 0.15), RGB(150, 60, 42))
end

BUILD.art_discobolus = function(m, o)
	local y = plinth(m, o, nil, 2.8)
	local function v(x, yy, z)
		return o + Vector3.new(x, y + yy, z)
	end
	limb(m, v(-0.35, 2.0, 0), v(-0.4, 1.0, -0.5), 0.75, SKIN)
	limb(m, v(-0.4, 1.0, -0.5), v(-0.4, 0.15, -0.35), 0.7, SKIN)
	limb(m, v(0.4, 2.0, 0.1), v(0.7, 0.9, 0.7), 0.72, SKIN)
	limb(m, v(0.7, 0.9, 0.7), v(0.95, 0.2, 1.0), 0.66, SKIN)
	P(m, Vector3.new(0.75, 0.3, 1.05), CFrame.new(v(-0.4, 0.15, -0.5)), RGB(150, 100, 60)) -- sandales
	P(m, Vector3.new(1.9, 0.9, 1.2), CFrame.new(v(0, 2.15, 0.05)), RGB(220, 60, 50)) -- short d'athlète
	local torso = CFrame.new(v(-0.1, 3.0, -0.25)) * CFrame.Angles(math.rad(-35), math.rad(-35), math.rad(-10))
	tunic(m, P(m, Vector3.new(1.65, 1.7, 0.9), torso, RGB(220, 60, 50)), RGB(170, 40, 36))
	local sR = (torso * CFrame.new(-0.9, 0.55, 0)).Position
	local sL = (torso * CFrame.new(0.9, 0.55, 0)).Position
	local handR = v(-1.6, 4.0, 1.0)
	limb(m, sR, handR, 0.6, SKIN)
	Disc(m, 0.25, 1.2, CFrame.new(handR + Vector3.new(-0.1, 0.25, 0.1)) * CFrame.Angles(0, math.rad(60), 0), GOLD)
	limb(m, sL, v(-0.1, 2.2, -0.9), 0.58, SKIN)
	face(head(m, CFrame.new(v(-0.35, 3.85, -0.75)) * CFrame.Angles(math.rad(-25), math.rad(30), 0), SKIN, HAIR))
end

BUILD.art_david = function(m, o)
	local y = plinth(m, o)
	local function at(x, yy, z)
		return CFrame.new(o + Vector3.new(x, y + yy, z))
	end
	P(m, Vector3.new(0.8, 2.0, 0.8), at(0.45, 1.0, 0.05), SKIN)
	P(m, Vector3.new(0.8, 2.0, 0.8), at(-0.5, 0.98, -0.25) * CFrame.Angles(math.rad(10), 0, math.rad(7)), SKIN)
	local torso = at(0, 2.95, 0) * CFrame.Angles(math.rad(-4), math.rad(-10), math.rad(-4))
	tunic(m, P(m, Vector3.new(1.85, 1.95, 0.95), torso, RGB(60, 110, 200)), RGB(40, 80, 160), 1.6)
	for _, s in { -1, 1 } do
		B(m, 0.8, torso * CFrame.new(s * 0.95, 0.7, 0), SKIN)
	end
	P(m, Vector3.new(0.7, 1.9, 0.7), torso * CFrame.new(-1.28, -0.1, 0) * CFrame.Angles(0, 0, math.rad(-4)), SKIN)
	B(m, 0.5, torso * CFrame.new(-1.33, -1.15, -0.05), RGB(150, 150, 156)) -- la pierre
	P(m, Vector3.new(0.68, 1.1, 0.68), torso * CFrame.new(1.32, 0.35, 0) * CFrame.Angles(0, 0, math.rad(18)), SKIN)
	P(
		m,
		Vector3.new(0.62, 1.05, 0.62),
		torso * CFrame.new(1.05, 0.55, -0.45) * CFrame.Angles(math.rad(-15), 0, math.rad(-60)),
		SKIN
	)
	P(
		m,
		Vector3.new(0.13, 2.7, 0.13),
		torso * CFrame.new(0.25, 0.2, 0.55) * CFrame.Angles(0, 0, math.rad(-35)),
		RGB(150, 104, 64)
	) -- fronde
	Cy(m, 0.6, 0.6, torso * CFrame.new(0, 1.12, 0), SKIN)
	face(head(m, torso * CFrame.new(0, 1.62, 0) * CFrame.Angles(0, math.rad(35), 0), SKIN, HAIR))
end

-- Guerrier de terre cuite (Xi'an), avec ses couleurs d'origine : tunique rouge, armure sombre, chignon.
BUILD.art_pieta = function(m, o)
	local CLAY, ARMOR, TUNIC = RGB(196, 128, 86), RGB(70, 56, 52), RGB(196, 60, 50)
	P(m, Vector3.new(2.6, 0.5, 2.2), CFrame.new(o + Vector3.new(0, 0.25, 0)), RGB(150, 104, 74))
	local function at(x, y, z)
		return CFrame.new(o + Vector3.new(x, y, z))
	end
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.75, 1.6, 0.8), at(s * 0.45, 1.3, 0), RGB(60, 60, 90)) -- jambières
		P(m, Vector3.new(0.85, 0.35, 1.1), at(s * 0.45, 0.67, -0.12), ARMOR) -- bottes
	end
	E(m, Vector3.new(2.1, 1.4, 1.5), at(0, 2.35, 0), TUNIC) -- bas de tunique
	P(m, Vector3.new(1.9, 1.8, 1.1), at(0, 3.35, 0), TUNIC)
	for r = 0, 2 do
		for c = -1, 1 do
			P(m, Vector3.new(0.55, 0.45, 0.08), at(c * 0.58, 3.85 - r * 0.5, -0.57), ARMOR) -- plaques d'armure
			B(m, 0.12, at(c * 0.58, 3.85 - r * 0.5, -0.63), GOLD) -- rivets
		end
	end
	P(m, Vector3.new(2.0, 0.22, 1.15), at(0, 2.5, 0), ARMOR) -- ceinture
	for _, s in { -1, 1 } do
		B(m, 0.85, at(s * 1.05, 4.0, 0), ARMOR) -- épaulières
		limb(m, at(s * 1.1, 3.9, 0).Position, at(s * 0.45, 2.9, -0.65).Position, 0.5, TUNIC) -- bras vers l'avant
	end
	B(m, 0.55, at(0, 2.85, -0.75), CLAY) -- mains jointes
	Cy(m, 0.4, 0.65, at(0, 4.4, 0), CLAY)
	local hd = at(0, 5.0, 0)
	P(m, Vector3.new(1.25, 1.25, 1.25), hd, CLAY, { mesh = HEAD })
	E(m, Vector3.new(1.35, 0.7, 1.35), hd * CFrame.new(0, 0.38, 0.12), BLACK)
	B(m, 0.55, hd * CFrame.new(0.25, 0.85, 0.1), BLACK) -- chignon sur le côté
	E(m, Vector3.new(0.5, 0.12, 0.1), hd * CFrame.new(0, -0.3, -0.6), BLACK) -- moustache
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.2, 0.12, 0.08), hd * CFrame.new(s * 0.22, 0.05, -0.62), BLACK)
	end
end

-- ======================= AILE ÉGYPTE =======================

local function egyStand(m, o, h)
	h = h or 0.6
	P(m, Vector3.new(2.6, h, 2.0), CFrame.new(o + Vector3.new(0, h / 2, 0)), SAND)
	P(m, Vector3.new(2.7, 0.14, 2.1), CFrame.new(o + Vector3.new(0, h + 0.07, 0)), GOLD)
	P(m, Vector3.new(2.6, 0.12, 0.05), CFrame.new(o + Vector3.new(0, h * 0.5, -1.02)), LAPIS)
	return h + 0.14
end

BUILD.egypt_scarab = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 1.0, 0)) * CFrame.Angles(math.rad(-35), 0, 0)
	E(m, Vector3.new(2.6, 1.3, 3.0), c, TURQ)
	P(m, Vector3.new(0.12, 0.2, 2.6), c * CFrame.new(0, 0.6, 0.15), GOLD) -- séparation des ailes
	E(m, Vector3.new(1.6, 0.9, 0.9), c * CFrame.new(0, 0.1, -1.6), LAPIS) -- tête
	for _, s in { -1, 1 } do
		for k = -1, 1 do
			limb(
				m,
				(c * CFrame.new(s * 1.1, -0.3, k * 0.8)).Position,
				(c * CFrame.new(s * 1.8, -0.7, k * 1.0)).Position,
				0.18,
				GOLD
			)
		end
	end
	B(m, 1.6, CFrame.new(o + Vector3.new(0, y + 3.3, -0.2)), RGB(240, 90, 50)) -- soleil poussé par Khépri
	Disc(m, 0.1, 1.75, CFrame.new(o + Vector3.new(0, y + 3.3, -0.15)), GOLD)
end

BUILD.egypt_ankh = function(m, o)
	local y = egyStand(m, o)
	P(m, Vector3.new(0.7, 3.0, 0.7), CFrame.new(o + Vector3.new(0, y + 1.5, 0)), GOLD)
	P(m, Vector3.new(2.8, 0.7, 0.7), CFrame.new(o + Vector3.new(0, y + 3.1, 0)), GOLD)
	ring(m, CFrame.new(o + Vector3.new(0, y + 4.35, 0)), 0.85, 12, 0.6, GOLD)
	B(m, 0.5, CFrame.new(o + Vector3.new(0, y + 3.1, -0.35)), LAPIS)
end

BUILD.egypt_ushabti = function(m, o)
	local y = egyStand(m, o)
	local F = RGB(60, 180, 170) -- faïence turquoise
	E(m, Vector3.new(1.6, 4.0, 1.3), CFrame.new(o + Vector3.new(0, y + 2.0, 0)), F)
	E(m, Vector3.new(1.7, 1.4, 1.4), CFrame.new(o + Vector3.new(0, y + 4.1, 0.05)), BLACK) -- perruque
	E(m, Vector3.new(1.05, 1.15, 0.8), CFrame.new(o + Vector3.new(0, y + 3.95, -0.35)), RGB(90, 200, 185)) -- visage
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.22, 0.12, 0.1), CFrame.new(o + Vector3.new(s * 0.22, y + 4.05, -0.74)), BLACK)
		limb(m, o + Vector3.new(s * 0.65, y + 3.3, -0.4), o + Vector3.new(-s * 0.2, y + 2.85, -0.62), 0.28, F) -- bras croisés
		P(m, Vector3.new(0.3, 0.45, 0.2), CFrame.new(o + Vector3.new(s * 0.25, y + 2.8, -0.68)), GOLD) -- houes
	end
	for i = 0, 3 do
		P(m, Vector3.new(0.5, 0.12, 0.08), CFrame.new(o + Vector3.new(0, y + 2.2 - i * 0.35, -0.66)), BLACK) -- hiéroglyphes
	end
end

BUILD.egypt_djed = function(m, o)
	local y = egyStand(m, o)
	Cy(m, 3.4, 1.1, CFrame.new(o + Vector3.new(0, y + 1.7, 0)), SAND)
	for i = 0, 3 do
		Cy(m, 0.32, 2.0 - i * 0.05, CFrame.new(o + Vector3.new(0, y + 3.6 + i * 0.5, 0)), i % 2 == 0 and LAPIS or GOLD)
		Cy(m, 0.18, 1.2, CFrame.new(o + Vector3.new(0, y + 3.85 + i * 0.5, 0)), SAND)
	end
	Cy(m, 0.4, 1.4, CFrame.new(o + Vector3.new(0, y + 5.55, 0)), GOLD)
	for i = 0, 2 do
		Cy(m, 0.15, 1.15, CFrame.new(o + Vector3.new(0, y + 0.8 + i * 0.9, 0)), GOLD)
	end
end

BUILD.egypt_palette = function(m, o)
	local y = egyStand(m, o)
	local SLATE = RGB(96, 112, 104)
	local c = CFrame.new(o + Vector3.new(0, y + 2.4, 0))
	E(m, Vector3.new(2.8, 4.0, 0.5), c, SLATE)
	for _, s in { -1, 1 } do
		B(m, 0.8, c * CFrame.new(s * 0.9, 1.75, 0), SLATE) -- têtes de vache
		E(m, Vector3.new(0.5, 0.25, 0.2), c * CFrame.new(s * 1.3, 2.0, 0), SLATE)
	end
	Disc(m, 0.2, 1.2, c * CFrame.new(0, 0.1, -0.2), RGB(70, 84, 78)) -- creux à fard
	Disc(m, 0.1, 0.8, c * CFrame.new(0, 0.1, -0.28), RGB(40, 170, 150))
	P(m, Vector3.new(1.4, 0.15, 0.1), c * CFrame.new(0, -1.1, -0.25), GOLD)
	P(m, Vector3.new(0.9, 0.15, 0.1), c * CFrame.new(0, -1.45, -0.22), GOLD)
end

BUILD.egypt_oudjat = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 2.9, 0))
	E(m, Vector3.new(4.2, 3.6, 0.4), c * CFrame.new(0, 0, 0.2), GOLD)
	E(m, Vector3.new(3.0, 1.4, 0.3), c * CFrame.new(0, 0.3, -0.05), WHITE)
	B(m, 1.1, c * CFrame.new(0.1, 0.3, -0.1), LAPIS)
	B(m, 0.45, c * CFrame.new(0.1, 0.3, -0.5), BLACK)
	P(m, Vector3.new(3.3, 0.3, 0.3), c * CFrame.new(0, 1.3, -0.1) * CFrame.Angles(0, 0, math.rad(-4)), LAPIS) -- sourcil
	P(m, Vector3.new(1.3, 0.25, 0.25), c * CFrame.new(1.9, 0.25, -0.1), LAPIS) -- trait vers la tempe
	P(m, Vector3.new(0.3, 1.2, 0.25), c * CFrame.new(-0.4, -0.9, -0.1), LAPIS) -- larme
	limb(m, (c * CFrame.new(0.4, -0.5, -0.1)).Position, (c * CFrame.new(1.2, -1.3, -0.1)).Position, 0.25, LAPIS)
	B(m, 0.5, c * CFrame.new(1.3, -1.25, -0.1), LAPIS) -- spirale
end

BUILD.egypt_canopic = function(m, o)
	local y = egyStand(m, o)
	local ALAB = RGB(240, 228, 200)
	Cy(m, 0.4, 1.5, CFrame.new(o + Vector3.new(0, y + 0.2, 0)), ALAB)
	E(m, Vector3.new(2.2, 3.0, 2.2), CFrame.new(o + Vector3.new(0, y + 1.8, 0)), ALAB)
	for i = 0, 2 do
		P(m, Vector3.new(0.12, 0.5, 0.05), CFrame.new(o + Vector3.new(-0.4 + i * 0.4, y + 1.9, -1.08)), LAPIS)
	end
	Cy(m, 0.25, 1.6, CFrame.new(o + Vector3.new(0, y + 3.25, 0)), GOLD)
	local hd = CFrame.new(o + Vector3.new(0, y + 4.05, 0))
	E(m, Vector3.new(1.9, 1.5, 1.4), hd * CFrame.new(0, 0.05, 0.2), LAPIS) -- coiffe
	for i = 0, 2 do
		P(m, Vector3.new(1.92, 0.15, 1.42), hd * CFrame.new(0, -0.35 + i * 0.35, 0.2), GOLD)
	end
	E(m, Vector3.new(1.05, 1.25, 0.9), hd * CFrame.new(0, 0, -0.35), RGB(232, 210, 170))
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.28, 0.13, 0.1), hd * CFrame.new(s * 0.22, 0.12, -0.78), BLACK)
	end
end

BUILD.egypt_tyet = function(m, o)
	local y = egyStand(m, o)
	local J = RGB(196, 52, 52) -- jaspe rouge
	ring(m, CFrame.new(o + Vector3.new(0, y + 4.5, 0)), 0.7, 10, 0.5, J)
	for _, s in { -1, 1 } do
		limb(m, o + Vector3.new(0, y + 3.6, 0), o + Vector3.new(s * 1.2, y + 3.0, 0), 0.5, J) -- bras qui retombent
		limb(m, o + Vector3.new(s * 1.2, y + 3.0, 0), o + Vector3.new(s * 1.05, y + 2.4, 0), 0.45, J)
	end
	E(m, Vector3.new(1.2, 3.6, 0.7), CFrame.new(o + Vector3.new(0, y + 1.85, 0)), J) -- jupe
	P(m, Vector3.new(1.3, 0.2, 0.75), CFrame.new(o + Vector3.new(0, y + 3.55, 0)), GOLD)
end

BUILD.egypt_sistrum = function(m, o)
	local y = egyStand(m, o)
	Cy(m, 2.0, 0.4, CFrame.new(o + Vector3.new(0, y + 1.0, 0)), GOLD)
	local face = CFrame.new(o + Vector3.new(0, y + 2.4, 0))
	E(m, Vector3.new(1.1, 1.0, 0.6), face, GOLD_D) -- visage d'Hathor
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.5, 0.3, 0.2), face * CFrame.new(s * 0.65, 0.2, 0), GOLD_D) -- oreilles de vache
		E(m, Vector3.new(0.18, 0.1, 0.1), face * CFrame.new(s * 0.2, 0.1, -0.3), BLACK)
	end
	ring(m, CFrame.new(o + Vector3.new(0, y + 4.2, 0)), 1.1, 9, 0.38, GOLD, 0, 180)
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.35, 1.2, 0.35), CFrame.new(o + Vector3.new(s * 1.1, y + 3.5, 0)), GOLD)
	end
	for i = 0, 2 do
		local yy = y + 3.2 + i * 0.5
		P(m, Vector3.new(2.4, 0.1, 0.1), CFrame.new(o + Vector3.new(0, yy, 0)), RGB(200, 210, 225))
		for k = -1, 1, 2 do
			Disc(m, 0.08, 0.35, CFrame.new(o + Vector3.new(k * 0.45, yy, -0.05)), GOLD)
		end
	end
end

BUILD.egypt_book_dead = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 2.3, 0)) * CFrame.Angles(math.rad(-15), 0, 0)
	local PAPY = RGB(234, 210, 160)
	P(m, Vector3.new(4.0, 2.8, 0.06), c, PAPY)
	for _, s in { -1, 1 } do
		Cy(m, 3.0, 0.55, c * CFrame.new(s * 2.1, 0, 0.05), RGB(214, 186, 132))
	end
	-- la pesée du cœur, en aplats
	P(m, Vector3.new(0.5, 1.4, 0.04), c * CFrame.new(-1.2, -0.2, -0.05), RED)
	B(m, 0.5, c * CFrame.new(-1.2, 0.75, -0.05), BLACK)
	P(m, Vector3.new(0.12, 1.4, 0.04), c * CFrame.new(0, -0.2, -0.05), BLACK)
	P(m, Vector3.new(1.2, 0.1, 0.04), c * CFrame.new(0, 0.5, -0.05), BLACK)
	for _, s in { -1, 1 } do
		Disc(m, 0.04, 0.4, c * CFrame.new(s * 0.55, 0.15, -0.06), GOLD)
	end
	P(m, Vector3.new(0.5, 1.4, 0.04), c * CFrame.new(1.2, -0.2, -0.05), LAPIS)
	P(m, Vector3.new(0.6, 0.35, 0.04), c * CFrame.new(1.3, 0.7, -0.05), BLACK) -- tête d'Anubis
	P(m, Vector3.new(3.8, 0.12, 0.04), c * CFrame.new(0, 1.2, -0.05), RED)
	P(m, Vector3.new(3.8, 0.12, 0.04), c * CFrame.new(0, -1.2, -0.05), LAPIS)
end

BUILD.egypt_rosetta = function(m, o)
	local y = egyStand(m, o, 0.4)
	local STONE, LINE = RGB(62, 62, 70), RGB(150, 150, 160)
	local c = CFrame.new(o + Vector3.new(0, y + 2.2, 0)) * CFrame.Angles(math.rad(-6), 0, 0)
	P(m, Vector3.new(3.0, 4.0, 0.9), c, STONE)
	P(
		m,
		Vector3.new(0.9, 1.0, 1.4),
		c * CFrame.new(-1.0, 2.2, 0) * CFrame.Angles(0, math.rad(90), 0),
		STONE,
		{ wedge = true }
	) -- haut cassé
	P(
		m,
		Vector3.new(0.9, 0.7, 1.0),
		c * CFrame.new(0.9, 2.15, 0) * CFrame.Angles(0, math.rad(-90), 0),
		STONE,
		{ wedge = true }
	)
	for band = 0, 2 do
		for row = 0, 2 do
			P(m, Vector3.new(2.5, 0.08, 0.04), c * CFrame.new(0, 1.4 - band * 1.25 - row * 0.3, -0.47), LINE)
		end
	end
end

BUILD.egypt_anubis_statue = function(m, o)
	local chest = CFrame.new(o + Vector3.new(0, 0.8, 0))
	P(m, Vector3.new(3.0, 1.6, 2.2), chest, BLACK)
	P(m, Vector3.new(3.1, 0.18, 2.3), chest * CFrame.new(0, 0.85, 0), GOLD)
	for i = -1, 1 do
		P(m, Vector3.new(0.6, 1.2, 0.05), chest * CFrame.new(i * 0.9, 0, -1.12), GOLD)
	end
	local y = 1.75
	E(m, Vector3.new(1.4, 1.2, 2.4), CFrame.new(o + Vector3.new(0, y + 0.55, 0.2)), BLACK) -- corps couché
	E(
		m,
		Vector3.new(1.0, 1.6, 1.0),
		CFrame.new(o + Vector3.new(0, y + 1.3, -0.4)) * CFrame.Angles(math.rad(-20), 0, 0),
		BLACK
	) -- poitrail
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.35, 0.3, 1.2), CFrame.new(o + Vector3.new(s * 0.35, y + 0.15, -0.8)), BLACK) -- pattes avant
	end
	local hd = CFrame.new(o + Vector3.new(0, y + 2.35, -0.55))
	E(m, Vector3.new(0.9, 0.85, 0.95), hd, BLACK)
	P(m, Vector3.new(0.45, 0.4, 1.0), hd * CFrame.new(0, -0.15, -0.65), BLACK) -- museau
	for _, s in { -1, 1 } do
		P(
			m,
			Vector3.new(0.3, 0.9, 0.25),
			hd * CFrame.new(s * 0.28, 0.75, 0.05) * CFrame.Angles(0, 0, math.rad(-s * 8)),
			BLACK
		) -- oreilles
		P(m, Vector3.new(0.12, 0.5, 0.05), hd * CFrame.new(s * 0.28, 0.75, -0.1), GOLD)
		E(m, Vector3.new(0.22, 0.1, 0.1), hd * CFrame.new(s * 0.2, 0.1, -0.45), GOLD)
	end
	Cy(m, 0.22, 1.05, CFrame.new(o + Vector3.new(0, y + 1.85, -0.45)), GOLD) -- collier
	P(m, Vector3.new(0.12, 0.12, 0.12), CFrame.new(o + Vector3.new(0, y + 0.55, 1.45)), BLACK)
end

BUILD.egypt_cartouche = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 2.5, 0))
	E(m, Vector3.new(2.2, 4.0, 0.3), c, CREAM)
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		B(m, 0.42, c * CFrame.new(math.cos(a) * 1.15, math.sin(a) * 2.05, 0), GOLD)
	end
	P(m, Vector3.new(2.2, 0.4, 0.4), c * CFrame.new(0, -2.35, 0), GOLD)
	-- signes : soleil, oiseau, eau, scarabée
	B(m, 0.55, c * CFrame.new(0, 1.3, -0.15), RED)
	E(m, Vector3.new(0.8, 0.45, 0.15), c * CFrame.new(0, 0.5, -0.15), LAPIS)
	B(m, 0.25, c * CFrame.new(0.35, 0.7, -0.17), LAPIS)
	for k = 0, 2 do
		P(
			m,
			Vector3.new(0.25, 0.12, 0.08),
			c * CFrame.new(-0.4 + k * 0.4, -0.25, -0.17) * CFrame.Angles(0, 0, math.rad(k % 2 == 0 and 25 or -25)),
			TURQ
		)
	end
	E(m, Vector3.new(0.6, 0.7, 0.15), c * CFrame.new(0, -1.1, -0.15), TURQ)
end

BUILD.egypt_was = function(m, o)
	local y = egyStand(m, o)
	Cy(m, 5.2, 0.35, CFrame.new(o + Vector3.new(0, y + 2.6, 0)), LAPIS)
	for i = 0, 5 do
		Cy(m, 0.15, 0.42, CFrame.new(o + Vector3.new(0, y + 0.6 + i * 0.8, 0)), GOLD)
	end
	local top = CFrame.new(o + Vector3.new(0, y + 5.35, 0))
	P(m, Vector3.new(1.3, 0.45, 0.5), top * CFrame.new(-0.35, 0, 0) * CFrame.Angles(0, 0, math.rad(25)), GOLD) -- tête d'animal
	P(m, Vector3.new(0.2, 0.5, 0.2), top * CFrame.new(-0.3, 0.45, 0), GOLD) -- oreilles
	P(m, Vector3.new(0.2, 0.45, 0.2), top * CFrame.new(0.0, 0.42, 0), GOLD)
	for _, s in { -1, 1 } do
		P(m, Vector3.new(0.18, 0.45, 0.2), CFrame.new(o + Vector3.new(s * 0.18, y + 0.2, 0)), GOLD) -- fourche
	end
end

BUILD.egypt_crook_flail = function(m, o)
	local y = egyStand(m, o)
	local crook = CFrame.new(o + Vector3.new(0, y + 2.5, 0)) * CFrame.Angles(0, 0, math.rad(-22))
	P(m, Vector3.new(0.4, 4.6, 0.4), crook, LAPIS)
	for i = 0, 6 do
		P(m, Vector3.new(0.45, 0.22, 0.45), crook * CFrame.new(0, -2.0 + i * 0.65, 0), GOLD)
	end
	ring(m, crook * CFrame.new(-0.5, 2.3, 0), 0.5, 6, 0.42, GOLD, 0, 180) -- crosse
	local flail = CFrame.new(o + Vector3.new(0, y + 2.5, 0.3)) * CFrame.Angles(0, 0, math.rad(22))
	P(m, Vector3.new(0.35, 4.2, 0.35), flail, GOLD)
	for k = -1, 1 do
		for b = 0, 3 do
			B(m, 0.3, flail * CFrame.new(k * 0.3 + 0.2, 2.0 - b * 0.32, 0), b % 2 == 0 and LAPIS or RED)
		end
	end
end

BUILD.egypt_pectoral = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 2.4, 0))
	P(m, Vector3.new(3.6, 2.6, 0.3), c, GOLD)
	P(m, Vector3.new(3.2, 2.2, 0.32), c * CFrame.new(0, 0, -0.02), RGB(30, 40, 90))
	E(m, Vector3.new(1.0, 1.3, 0.4), c * CFrame.new(0, -0.1, -0.15), LAPIS) -- scarabée
	B(m, 0.75, c * CFrame.new(0, 0.85, -0.15), RED) -- soleil
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			P(
				m,
				Vector3.new(1.2 - k * 0.2, 0.22, 0.1),
				c * CFrame.new(s * (0.95 + k * 0.05), 0.1 - k * 0.3, -0.18) * CFrame.Angles(0, 0, math.rad(s * 12)),
				({ TURQ, RED, GOLD })[k + 1]
			)
		end
	end
	-- chaîne de perles jusqu'en haut
	for i = 0, 7 do
		local t = i / 7
		B(
			m,
			0.28,
			CFrame.new(o + Vector3.new(-1.5 + 3.0 * t, y + 3.9 + math.sin(t * math.pi) * 0.8, 0)),
			i % 2 == 0 and TURQ or GOLD
		)
	end
end

BUILD.egypt_mask_tut = function(m, o)
	local function at(x, y, z)
		return CFrame.new(o + Vector3.new(x, y, z))
	end
	for i, r in { { 4.2, LAPIS }, { 3.7, GOLD }, { 3.2, TURQ }, { 2.7, GOLD } } do
		Disc(m, 0.3, r[1], at(0, 1.25, 0.8 - i * 0.05), r[2])
	end
	P(m, Vector3.new(3.2, 3.2, 0.9), at(0, 3.9, 0.6), GOLD)
	for i = 0, 3 do
		P(m, Vector3.new(3.22, 0.3, 0.92), at(0, 2.75 + i * 0.75, 0.6), LAPIS)
	end
	for _, s in { -1, 1 } do
		local flap = at(s * 1.45, 2.3, -0.05) * CFrame.Angles(0, 0, math.rad(s * 10))
		P(m, Vector3.new(1.0, 3.0, 0.6), flap, GOLD)
		for i = -1, 1 do
			P(m, Vector3.new(1.02, 0.28, 0.62), flap * CFrame.new(0, i * 0.85, 0), LAPIS)
		end
	end
	P(m, Vector3.new(3.4, 0.55, 1.4), at(0, 5.5, 0.2), GOLD)
	E(m, Vector3.new(2.1, 2.7, 1.4), at(0, 3.75, -0.35), RGB(250, 196, 72))
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.8, 0.38, 0.12), at(s * 0.47, 4.15, -1.0), BLACK)
		E(m, Vector3.new(0.6, 0.26, 0.12), at(s * 0.45, 4.15, -1.04), WHITE)
		E(m, Vector3.new(0.24, 0.24, 0.12), at(s * 0.45, 4.15, -1.08), BLACK)
		P(m, Vector3.new(0.4, 0.1, 0.1), at(s * 0.92, 4.08, -0.92) * CFrame.Angles(0, 0, math.rad(s * 15)), BLACK)
		P(m, Vector3.new(0.85, 0.16, 0.15), at(s * 0.5, 4.55, -0.95), LAPIS)
	end
	P(m, Vector3.new(0.32, 0.55, 0.3), at(0, 3.7, -1.05), GOLD_D)
	P(m, Vector3.new(0.6, 0.16, 0.2), at(0, 3.15, -1.02), RGB(214, 120, 70))
	P(m, Vector3.new(0.45, 1.0, 0.45), at(0, 2.05, -0.75), LAPIS)
	for i = 0, 2 do
		P(m, Vector3.new(0.5, 0.1, 0.5), at(0, 1.75 + i * 0.3, -0.75), GOLD)
	end
	P(m, Vector3.new(0.3, 0.45, 0.3), at(0, 5.4, -0.75), GOLD_D)
	B(m, 0.4, at(0, 5.75, -0.8), LAPIS)
end

BUILD.egypt_sarcophagus = function(m, o)
	local c = CFrame.new(o + Vector3.new(0, 3.0, 0))
	E(m, Vector3.new(2.6, 6.0, 1.6), c, GOLD)
	for i = 0, 4 do
		P(
			m,
			Vector3.new(2.3 - math.abs(i - 2) * 0.25, 0.22, 0.2),
			c * CFrame.new(0, -0.6 - i * 0.5, -0.72),
			i % 2 == 0 and LAPIS or RED
		)
	end
	E(m, Vector3.new(2.7, 2.4, 1.5), c * CFrame.new(0, 1.85, 0.08), LAPIS) -- coiffe
	for i = 0, 3 do
		P(m, Vector3.new(2.72, 0.2, 1.52), c * CFrame.new(0, 1.2 + i * 0.4, 0.08), GOLD)
	end
	E(m, Vector3.new(1.4, 1.6, 0.9), c * CFrame.new(0, 1.8, -0.5), RGB(250, 196, 72)) -- visage
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.4, 0.2, 0.1), c * CFrame.new(s * 0.3, 2.0, -0.94), BLACK)
		E(m, Vector3.new(0.25, 0.14, 0.1), c * CFrame.new(s * 0.3, 2.0, -0.97), WHITE)
		limb(
			m,
			(c * CFrame.new(s * 0.9, 0.5, -0.6)).Position,
			(c * CFrame.new(-s * 0.2, 0.15, -0.85)).Position,
			0.3,
			RGB(250, 196, 72)
		) -- bras croisés
	end
	P(m, Vector3.new(0.18, 1.6, 0.15), c * CFrame.new(-0.25, 0.4, -0.95) * CFrame.Angles(0, 0, math.rad(20)), LAPIS) -- sceptres
	P(m, Vector3.new(0.18, 1.6, 0.15), c * CFrame.new(0.25, 0.4, -0.95) * CFrame.Angles(0, 0, math.rad(-20)), GOLD_D)
	P(m, Vector3.new(0.3, 0.8, 0.3), c * CFrame.new(0, 1.0, -0.78), LAPIS) -- barbe
	E(m, Vector3.new(2.4, 0.5, 0.3), c * CFrame.new(0, -0.15, -0.72), TURQ) -- ailes d'Isis
end

BUILD.egypt_nefertiti = function(m, o)
	local y = egyStand(m, o, 0.5)
	local SKIN = RGB(196, 132, 88)
	E(m, Vector3.new(3.0, 1.4, 1.6), CFrame.new(o + Vector3.new(0, y + 0.7, 0)), SKIN) -- épaules
	-- collier large : bandes en demi-lune posées sur la poitrine (un disque entier faisait une assiette rouge)
	for i, col in { LAPIS, GOLD, TURQ, RED } do
		E(
			m,
			Vector3.new(2.9 - i * 0.35, 1.0 - i * 0.12, 0.3),
			CFrame.new(o + Vector3.new(0, y + 1.05 + i * 0.06, -0.55 - i * 0.03)),
			col
		)
	end
	limb(m, o + Vector3.new(0, y + 1.2, 0), o + Vector3.new(0, y + 2.3, -0.15), 0.8, SKIN) -- long cou
	local hd = CFrame.new(o + Vector3.new(0, y + 2.95, -0.2))
	E(m, Vector3.new(1.3, 1.6, 1.3), hd, SKIN)
	for _, s in { -1, 1 } do
		E(m, Vector3.new(0.34, 0.15, 0.1), hd * CFrame.new(s * 0.27, 0.18, -0.62), BLACK)
		P(m, Vector3.new(0.34, 0.07, 0.07), hd * CFrame.new(s * 0.33, 0.4, -0.6), BLACK)
	end
	E(m, Vector3.new(0.36, 0.14, 0.1), hd * CFrame.new(0, -0.42, -0.62), RGB(170, 60, 50))
	-- couronne bleue haute à sommet plat, penchée en arrière
	local crown = hd * CFrame.new(0, 1.3, 0.35) * CFrame.Angles(math.rad(22), 0, 0)
	P(m, Vector3.new(1.6, 1.9, 1.45), crown, LAPIS)
	P(m, Vector3.new(1.65, 0.2, 1.5), crown * CFrame.new(0, -0.7, 0), GOLD)
	for i = -1, 1 do
		P(m, Vector3.new(0.1, 0.12, 0.05), crown * CFrame.new(i * 0.4, -0.7, -0.76), i == 0 and RED or TURQ)
	end
	P(m, Vector3.new(0.18, 0.4, 0.15), crown * CFrame.new(0, -0.45, -0.76), GOLD) -- uræus
end

BUILD.egypt_pschent = function(m, o)
	local y = egyStand(m, o)
	local RC, WC = RGB(200, 44, 44), RGB(250, 246, 236)
	Cy(m, 1.4, 2.6, CFrame.new(o + Vector3.new(0, y + 0.7, 0)), RC) -- couronne rouge
	P(m, Vector3.new(2.0, 2.4, 0.5), CFrame.new(o + Vector3.new(0, y + 2.4, 0.95)), RC) -- dossier haut
	limb(m, o + Vector3.new(0.7, y + 1.4, -0.6), o + Vector3.new(0.3, y + 2.6, -1.3), 0.15, GOLD) -- spirale
	B(m, 0.35, CFrame.new(o + Vector3.new(0.25, y + 2.6, -1.3)), GOLD)
	E(m, Vector3.new(1.6, 2.6, 1.6), CFrame.new(o + Vector3.new(0, y + 2.6, 0)), WC) -- couronne blanche
	B(m, 0.9, CFrame.new(o + Vector3.new(0, y + 4.0, 0)), WC)
	limb(m, o + Vector3.new(0, y + 1.0, -1.3), o + Vector3.new(0, y + 1.9, -1.25), 0.22, GOLD) -- cobra
	B(m, 0.36, CFrame.new(o + Vector3.new(0, y + 2.0, -1.28)), GOLD)
	Cy(m, 0.2, 2.7, CFrame.new(o + Vector3.new(0, y + 1.4, 0)), GOLD) -- bandeau d'or
end

BUILD.egypt_barque = function(m, o)
	local y = egyStand(m, o, 0.4)
	local HULL = RGB(190, 130, 60)
	-- coque en croissant : segments qui remontent aux deux bouts
	for i = -3, 3 do
		local x = i * 0.7
		local lift = (i * i) * 0.09
		P(
			m,
			Vector3.new(0.75, 0.6, 1.4 - math.abs(i) * 0.1),
			CFrame.new(o + Vector3.new(x, y + 1.0 + lift, 0)) * CFrame.Angles(0, 0, math.rad(i * 9)),
			HULL
		)
		P(
			m,
			Vector3.new(0.76, 0.14, 1.42 - math.abs(i) * 0.1),
			CFrame.new(o + Vector3.new(x, y + 1.32 + lift, 0)) * CFrame.Angles(0, 0, math.rad(i * 9)),
			GOLD
		)
	end
	for _, s in { -1, 1 } do
		limb(m, o + Vector3.new(s * 2.2, y + 1.7, 0), o + Vector3.new(s * 2.5, y + 2.6, 0), 0.3, HULL) -- proue et poupe
		E(m, Vector3.new(0.7, 0.5, 0.7), CFrame.new(o + Vector3.new(s * 2.55, y + 2.8, 0)), TURQ) -- fleur de papyrus
	end
	P(m, Vector3.new(1.4, 1.1, 1.0), CFrame.new(o + Vector3.new(0, y + 1.9, 0)), LAPIS) -- naos
	P(m, Vector3.new(1.55, 0.18, 1.1), CFrame.new(o + Vector3.new(0, y + 2.5, 0)), GOLD)
	B(m, 1.1, CFrame.new(o + Vector3.new(0, y + 3.25, 0)), RGB(255, 120, 50), NEON) -- soleil
	Disc(m, 0.08, 1.25, CFrame.new(o + Vector3.new(0, y + 3.25, 0.05)), GOLD)
end

BUILD.egypt_eye_ra = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 2.9, 0))
	Disc(m, 0.4, 3.8, c * CFrame.new(0, 0, 0.1), GOLD)
	Disc(m, 0.42, 3.3, c, RGB(230, 50, 40), NEON)
	E(m, Vector3.new(2.2, 1.0, 0.2), c * CFrame.new(0, 0, -0.25), WHITE)
	B(m, 0.75, c * CFrame.new(0, 0, -0.32), BLACK)
	P(m, Vector3.new(2.4, 0.22, 0.15), c * CFrame.new(0, 0.75, -0.28), BLACK)
	P(m, Vector3.new(0.9, 0.18, 0.15), c * CFrame.new(1.4, -0.05, -0.28), BLACK)
	for _, s in { -1, 1 } do -- deux cobras de chaque côté
		limb(m, (c * CFrame.new(s * 2.0, -1.6, 0)).Position, (c * CFrame.new(s * 2.1, 0.2, -0.1)).Position, 0.35, GOLD)
		E(m, Vector3.new(0.6, 0.8, 0.4), c * CFrame.new(s * 2.1, 0.45, -0.15), GOLD_D)
		B(m, 0.25, c * CFrame.new(s * 2.1, 0.55, -0.38), RED)
	end
end

BUILD.egypt_feather_maat = function(m, o)
	local y = egyStand(m, o)
	Cy(m, 0.4, 1.2, CFrame.new(o + Vector3.new(0, y + 0.2, 0)), GOLD)
	local base = CFrame.new(o + Vector3.new(0, y + 0.4, 0))
	-- plume courbe : pile d'ovales qui se penchent, tige dorée
	for k = 0, 5 do
		local t = k / 5
		E(
			m,
			Vector3.new(1.3 - t * 0.5, 1.2, 0.3),
			base * CFrame.new(t * t * 0.9, 0.8 + t * 4.2, 0) * CFrame.Angles(0, 0, math.rad(-t * 25)),
			k % 2 == 0 and WHITE or RGB(236, 230, 214)
		)
	end
	for k = 0, 4 do
		local t = k / 4
		Cy(
			m,
			1.1,
			0.14,
			base * CFrame.new(t * t * 0.9, 0.9 + t * 4.0, -0.12) * CFrame.Angles(0, 0, math.rad(-t * 25)),
			GOLD
		)
	end
	B(m, 0.3, base * CFrame.new(0.4, 3.0, -0.3), RGB(255, 240, 170), NEON)
	B(m, 0.22, base * CFrame.new(-0.5, 2.0, -0.3), RGB(255, 240, 170), NEON)
end

BUILD.egypt_book_thoth = function(m, o)
	local y = egyStand(m, o)
	local c = CFrame.new(o + Vector3.new(0, y + 1.8, 0)) * CFrame.Angles(math.rad(-40), 0, 0)
	for _, s in { -1, 1 } do
		local half = c * CFrame.new(s * 1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(-s * 12))
		P(m, Vector3.new(2.4, 0.3, 3.2), half * CFrame.new(0, -0.18, 0), LAPIS)
		P(m, Vector3.new(2.42, 0.08, 3.22), half * CFrame.new(0, -0.33, 0), GOLD)
		P(m, Vector3.new(2.2, 0.16, 3.0), half, RGB(160, 250, 255), { mat = NEON })
	end
	-- ibis de Thot en or sur la reliure
	E(m, Vector3.new(0.6, 0.6, 0.6), c * CFrame.new(0, 0.3, 1.7), GOLD)
	limb(m, (c * CFrame.new(0, 0.4, 1.4)).Position, (c * CFrame.new(0, 0.2, 0.6)).Position, 0.14, GOLD)
	-- signes magiques qui flottent
	for i, p in { { -1.2, 3.6 }, { 0.2, 4.2 }, { 1.3, 3.4 }, { -0.4, 4.9 } } do
		P(
			m,
			Vector3.new(0.35, 0.35, 0.06),
			CFrame.new(o + Vector3.new(p[1], y + p[2], -0.3)) * CFrame.Angles(0, 0, math.rad(i * 20)),
			RGB(160, 250, 255),
			{ mat = NEON }
		)
	end
end

-- ======================= CONSTRUCTION =======================

local ORDER = {
	"art_palette",
	"art_easel",
	"art_plaster_bust",
	"art_greek_mask",
	"art_gold_brush",
	"art_charcoal",
	"art_sketchbook",
	"art_amphora",
	"art_milkmaid",
	"art_sunflowers",
	"art_scream",
	"art_gleaners",
	"art_olympia",
	"art_great_wave",
	"art_birth_venus",
	"art_liberty",
	"art_water_lilies",
	"art_medusa_raft",
	"art_pearl_girl",
	"art_kiss",
	"art_starry_night",
	"art_impression",
	"art_thinker",
	"art_venus_milo",
	"art_samothrace",
	"art_discobolus",
	"art_david",
	"art_creation_adam",
	"art_pieta",
	"art_last_supper",
	"art_vitruvian",
	"art_mona_lisa",
	"egypt_scarab",
	"egypt_ankh",
	"egypt_ushabti",
	"egypt_djed",
	"egypt_palette",
	"egypt_oudjat",
	"egypt_canopic",
	"egypt_tyet",
	"egypt_sistrum",
	"egypt_book_dead",
	"egypt_rosetta",
	"egypt_anubis_statue",
	"egypt_cartouche",
	"egypt_was",
	"egypt_crook_flail",
	"egypt_pectoral",
	"egypt_mask_tut",
	"egypt_sarcophagus",
	"egypt_nefertiti",
	"egypt_pschent",
	"egypt_barque",
	"egypt_eye_ra",
	"egypt_feather_maat",
	"egypt_book_thoth",
}

local drafts = workspace:FindFirstChild("MapDrafts") or Instance.new("Folder")
drafts.Name = "MapDrafts"
drafts.Parent = workspace
local old = drafts:FindFirstChild("RelicGallery")
if old then
	old:Destroy()
end
local gallery = Instance.new("Folder")
gallery.Name = "RelicGallery"
local S = Vector3.new(0, 150, -820)
local stage = Instance.new("Model")
stage.Name = "Stage"
stage.Parent = gallery
P(stage, Vector3.new(96, 1, 100), CFrame.new(S + Vector3.new(0, -0.5, -40)), RGB(236, 228, 214))
P(stage, Vector3.new(96, 30, 1), CFrame.new(S + Vector3.new(0, 14, 8)), RGB(28, 52, 86))

local report = {}
for i, id in ORDER do
	local col, row = (i - 1) % 8, (i - 1) // 8
	local base = S + Vector3.new(35 - col * 10, 0, -row * 13)
	local ped = Instance.new("Model")
	ped.Name = "Pedestal_" .. id
	ped.Parent = stage
	P(ped, Vector3.new(4.4, 3, 4.4), CFrame.new(base + Vector3.new(0, 1.5, 0)), RGB(22, 44, 74))
	P(ped, Vector3.new(4.8, 0.4, 4.8), CFrame.new(base + Vector3.new(0, 3.2, 0)), GOLD)
	local m = Instance.new("Model")
	m.Name = id
	m:SetAttribute("ItemId", id)
	m.Parent = gallery
	local o = base + Vector3.new(0, 3.4, 0)
	local ok, err = pcall(function()
		if PAINTINGS[id] then
			painting(m, o, PAINTINGS[id])
		elseif BUILD[id] then
			BUILD[id](m, o)
		else
			error("pas de constructeur")
		end
	end)
	local parts = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	table.insert(report, string.format("%s=%s", id, if ok then tostring(parts) else "ERREUR " .. tostring(err)))
	if i % 8 == 0 then
		task.wait()
	end
end
gallery.Parent = drafts
return table.concat(report, "\n")
