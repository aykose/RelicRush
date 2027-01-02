--!strict

-- LE TEMPLE DU SERPENT (Fouille aztèque, 2027-01-01) : une pyramide à étages qu'on explore par l'EXTÉRIEUR. Données seulement : ses murs (TempleBuilder),
-- ses salles et son parcours (Labyrinth.Variants.aztec), son décor (client/TempleView). Mesures en studs, depuis « Origin » : x est, y haut, z sud.
--   Pied      (y 0)  : la clairière, puis la crypte à fouiller (1er morceau) ;
--   1re terrasse (18) : le couloir piégé, à ciel ouvert (2e morceau ; le rocher part quand on le prend) ;
--   2e terrasse  (36) : la salle des jaguars (3e morceau) ;
--   Sommet       (54) : le serpent, à l'air libre.

local Temple = {}

export type Solid = { p: Vector3, s: Vector3, kind: string? } -- kind : nil = bloc, "ramp" = rampe qui monte vers le nord, "wall" = mur invisible
export type Prop = {
	n: string,
	p: Vector3,
	yaw: number?,
	s: number?,
	flame: boolean?,
	light: number?,
	crush: boolean?,
} -- crush : écrasée par le rocher quand il part

Temple.STEP = 18 -- hauteur d'un étage
Temple.FRONT = { -50, -86, -122 } -- façade de chaque étage (z) : 22 de marches, puis une plateforme de 14
Temple.HALF = { 74, 58, 34 } -- demi-largeur de chaque étage
Temple.BACK = { -198, -196, -192 }

-- COULOIR PIÉGÉ. Marcher sur une dalle rouge fait partir les flèches des masques de sa rangée. Prendre le morceau lâche le rocher, qui roule vers la sortie.
Temple.Gauntlet = {
	x = -46, -- axe du couloir
	width = 16,
	floorY = 18,
	rows = { -96, -104, -112, -120, -128, -136, -144 }, -- z des rangées de masques
	plates = { -6, -2, 2, 6 }, -- x des dalles d'une rangée, depuis l'axe
	redPerRow = 2,
	plateSize = 3.8,
	arrowDelay = 0.16, -- s entre le pas et la flèche
	arrowDamage = 18,
	rearm = 1.2, -- s avant qu'une même dalle puisse resservir
	boulderRadius = 6.5,
	boulderFrom = -171, -- z
	boulderTo = -95,
	boulderDelay = 0.6, -- s entre le morceau pris et le départ
	boulderAccel = 11, -- studs/s² (moitié de l'accélération)
	boulderSpeed = 23, -- studs/s ; dans la Fouille un joueur court à 19 et part avec 13 studs d'avance
	boulderDamage = 45, -- fait très mal, ne tue pas un joueur en pleine forme
}

-- Distance parcourue par le rocher `t` secondes après son départ (serveur et clients font le même calcul).
function Temple.boulderTravel(t: number): number
	local g = Temple.Gauntlet
	local ramp = g.boulderSpeed / (2 * g.boulderAccel)
	local distance = if t <= 0
		then 0
		elseif t < ramp then g.boulderAccel * t * t
		else g.boulderAccel * ramp * ramp + g.boulderSpeed * (t - ramp)
	return math.min(distance, g.boulderTo - g.boulderFrom)
end

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- MURS ET SOLS : boîtes données par leurs bornes.
local solids: { Solid } = {}
local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, kind: string?)
	table.insert(
		solids,
		{ p = v((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), s = v(x1 - x0, y1 - y0, math.abs(z1 - z0)), kind = kind }
	)
end
box(-280, 280, -4, 0, -330, 210, "ground")
-- Étage 1 : la crypte (x ±56, z -54 à -96, 16 de haut) est creusée dedans ; deux portes de 10 x 11 à x = ±40.
box(-74, -45, 0, 18, -54, -50)
box(-35, 35, 0, 18, -54, -50)
box(45, 74, 0, 18, -54, -50)
box(-45, -35, 11, 18, -54, -50)
box(35, 45, 11, 18, -54, -50)
box(-74, -56, 0, 18, -198, -54)
box(56, 74, 0, 18, -198, -54)
box(-56, 56, 0, 18, -198, -96)
box(-56, 56, 16, 18, -96, -54)
-- Étage 2 : à gauche le couloir à ciel ouvert (x -54 à -38), à droite la chambre au trésor (x 34 à 54, z -90 à -126) ; leurs portes sont en façade.
box(-58, -54, 18, 36, -196, -86)
box(-38, 34, 18, 36, -196, -86)
box(-54, -38, 18, 36, -196, -180)
box(-54, -51, 18, 36, -90, -86)
box(-41, -38, 18, 36, -90, -86)
box(-51, -41, 29, 36, -90, -86)
box(54, 58, 18, 36, -196, -86)
box(34, 54, 18, 36, -196, -126)
box(34, 54, 34, 36, -126, -90)
box(34, 41, 18, 36, -90, -86)
box(51, 54, 18, 36, -90, -86)
box(41, 51, 29, 36, -90, -86)
-- Étage 3 : la salle des jaguars (x ±30, z -126 à -188, 16 de haut), porte à x = -24.
box(-34, -29, 36, 54, -126, -122)
box(-19, 34, 36, 54, -126, -122)
box(-29, -19, 47, 54, -126, -122)
box(-34, -30, 36, 54, -192, -126)
box(30, 34, 36, 54, -192, -126)
box(-30, 30, 36, 54, -192, -188)
box(-30, 30, 52, 54, -188, -126)
-- Grand escalier : trois volées, un palier à chaque terrasse.
for level, front in Temple.FRONT do
	local y = (level - 1) * Temple.STEP
	table.insert(solids, { p = v(0, y + 9, front + 11), s = v(26.4, 18, 22), kind = "ramp" })
	-- Rampes : mur invisible jusqu'en haut, on ne grimpe pas dessus (sinon on contourne la grille du serpent).
	box(-13.5, -10.9, y, y + 40, front, front + 23, "wall")
	box(10.9, 13.5, y, y + 40, front, front + 23, "wall")
end
-- Garde-fous invisibles : clairière, tranchée du couloir, sommet.
box(-94, -92, 0, 110, -212, 60, "wall")
box(92, 94, 0, 110, -212, 60, "wall")
box(-94, 94, 0, 110, 60, 62, "wall")
box(-94, 94, 0, 110, -214, -212, "wall")
box(-38, -37, 36, 62, -196, -86, "wall")
box(-35, -33, 54, 90, -192, -122, "wall")
box(33, 35, 54, 90, -192, -122, "wall")
box(-34, 34, 54, 90, -193, -191, "wall")
box(-34, -13.6, 54, 90, -123, -121, "wall")
box(13.6, 34, 54, 90, -123, -121, "wall")
Temple.Solids = solids

-- PORTES : une par passage du plan (nom du passage dans LabyrinthRules.corridorName). `arch` : toujours ouverte.
Temple.Doors = {
	Corridor_c0r0_c0r1 = { p = v(40, 5.6, -52), s = v(10, 11, 1), arch = true },
	Corridor_c0r1_c0r2 = { p = v(-46, 23.6, -87.5), s = v(10.2, 11.2, 1.6), arch = false },
	Corridor_c0r2_c1r2 = { p = v(46, 23.6, -88), s = v(10, 11, 1), arch = true }, -- chambre au trésor : toujours ouverte
	Corridor_c0r2_c0r3 = { p = v(-24, 41.6, -123.5), s = v(10.2, 11.2, 1.6), arch = false },
	Corridor_c0r3_c0r4 = { p = v(0, 41.6, -99.4), s = v(21.5, 11.2, 1.6), arch = false },
} :: { [string]: { p: Vector3, s: Vector3, arch: boolean } }

-- DÉCOR : pièces « t_ » de Config/StyleC. yaw en degrés : 180 = tournée vers le sud (le joueur qui arrive), 0 = nord, -90 = est, 90 = ouest.
local function decorate(): { Prop }
	local list: { Prop } = {}
	local rng = Random.new(12)
	local function put(n: string, x: number, y: number, z: number, yaw: number?, s: number?)
		table.insert(list, { n = n, p = v(x, y, z), yaw = yaw, s = s })
	end
	local function fire(x: number, y: number, z: number, s: number?)
		local scale = s or 1
		put("t_brasier", x, y, z, 0, scale)
		table.insert(list, { n = "", p = v(x, y + 4 * scale, z), flame = true, light = 24 })
	end
	local function line(
		n: string,
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		y: number,
		yaw: number,
		width: number,
		alt: string?
	)
		local length = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local count = math.max(1, math.ceil(length / width - 0.15)) -- mieux vaut un chevauchement qu'un trou
		for i = 1, count do
			local k = if count == 1 then 0.5 else (width / 2 + (length - width) * (i - 1) / (count - 1)) / length
			local nudge = (i % 2) * 0.06 -- deux pièces qui se chevauchent ne scintillent pas
			put(
				if alt ~= nil and i % 3 == 2 then alt else n,
				x0 + (x1 - x0) * k + (if x0 == x1 then nudge else 0),
				y,
				z0 + (z1 - z0) * k + (if z0 == z1 then nudge else 0),
				yaw
			)
		end
	end
	local function floor(x0: number, x1: number, z0: number, z1: number, y: number, mossy: number)
		for i = 0, math.floor((x1 - x0) / 12 + 0.5) - 1 do
			for k = 0, math.floor((z1 - z0) / 12 + 0.5) - 1 do
				local r = rng:NextNumber()
				put(
					if r < mossy then "t_sol3" elseif r < 0.6 then "t_sol" else "t_sol2",
					x0 + 6 + 12 * i,
					y,
					z0 + 6 + 12 * k,
					90 * rng:NextInteger(0, 3)
				)
			end
		end
	end

	-- FAÇADES. Devant : portes et murs pleins ; côtés : murs simples.
	for level, front in Temple.FRONT do
		local y, half = (level - 1) * 18, Temple.HALF[level]
		local doorX = ({ 40, 46, 24 })[level]
		for _, side in { -1, 1 } do
			local door = level < 3 or side < 0 -- une porte = une salle où l'on entre
			if door then
				put("t_porte", side * doorX, y, front + 0.6, 180)
			end
			put("t_angle", side * (half - 1.4), y, front - 1.4, 180)
			put("t_angle", side * (half - 1.4), y, Temple.BACK[level] + 1.4, 180)
			local inner, outer = if door then doorX - 8.4 else half - 3, doorX + 8.4
			if inner - 13.5 > 4 then
				line("t_mur", side * 13.5, front - 0.9, side * inner, front - 0.9, y, 180, 14, "t_mur2")
			end
			if half - 3 - outer > 4 then
				line("t_mur", side * outer, front - 0.9, side * (half - 3), front - 0.9, y, 180, 14)
			end
			line(
				"t_murl",
				side * (half - 0.9),
				front - 3,
				side * (half - 0.9),
				Temple.BACK[level] + 3,
				y,
				if side > 0 then -90 else 90,
				14
			)
		end
		put("t_escalier", 0, y, front, 180)
	end
	for _, side in { -1, 1 } do
		put("t_tete", side * 13.3, 0, -25, 180)
		put("t_tete", side * 12.2, 18, -63, 180, 0.72)
		put("t_tete", side * 12.2, 36, -99, 180, 0.72)
	end

	for _, side in { -1, 1 } do
		put("t_arbre", side * 82, -0.5, -42, 20, 1.35)
	end

	-- TERRASSES
	floor(-72, 72, -98, -50, 18.04, 0.05)
	floor(-36, 60, -134, -86, 36.04, 0.05)
	floor(36, 60, -194, -134, 36.04, 0.05) -- côtés des terrasses, jusqu'au fond
	floor(-72, -60, -194, -98, 18.04, 0.08)
	floor(60, 72, -194, -98, 18.04, 0.08)
	for _, side in { -1, 1 } do
		fire(side * 19, 18, -53)
		fire(side * 62, 18, -55)
		fire(side * 19, 36, -90)
		put("t_jaguar", side * 30, 18, -58, 180, 0.9)
		put("t_touffe", side * 69, 18, -80, 40)
		put("t_fougere", side * 66, 18, -75, 10)
		put("t_fleurs", side * 24, 18, -82, 80, 0.9)
		put("t_fleurs", side * 53, 36, -93, 30)
		put("t_touffe", side * 54, 36, -112, 120)
	end
	put("t_stele", 46, 36, -102, 180)
	put("t_rochers", 52, 36, -106, 70)
	-- Lianes qui pendent des corniches
	for _, l in
		{
			{ -62, 18, -49 },
			{ -23, 18, -49 },
			{ 25, 18, -49 },
			{ 60, 18, -49 },
			{ -27, 36, -85 },
			{ 27, 36, -85 },
			{ 55, 36, -85 },
		}
	do
		put("t_liane", l[1], l[2] - 0.3, l[3] + 0.9, 180)
	end

	-- CLAIRIÈRE : allée de dalles, gardiens de pierre, feux, ruines, jungle.
	floor(-18, 18, -28, 56, 0.2, 0.06)
	floor(-54, -18, -44, -32, 0.2, 0.06)
	floor(18, 54, -44, -32, 0.2, 0.06)
	for _, side in { -1, 1 } do
		fire(side * 15.6, 0, -30.5) -- collé à l'escalier : pas de trou où se coincer
		fire(side * 22, 0, 18)
		fire(side * 54, 0, -43)
		put("t_jaguar", side * 24, 0, -6, 180 + side * 20, 1.25)
		put("t_stele", side * 26, 0, 36, 180 + side * 25, 1.1)
		put("t_pilier", side * 46, 0, 4, 180 - side * 20, 0.8)
		put("t_debris", side * 43, 0, 11, 30, 1.2)
		put("t_rochers", side * 62, 0, -24, side * 50, 1.3)
		put("t_rochers", side * 34, 0, 50, side * 110, 1.2)
	end
	put("t_pilier", -60, -6, 26, 200, 0.95)
	put("t_linteau", 60, 0.2, 24, 155, 0.8)
	put("t_debris", 52, 0, 30, 0, 1.3)
	for _, f in
		{
			{ "t_fleurs", 16, 4 },
			{ "t_fleurs", -33, -14 },
			{ "t_touffe", 33, -14 },
			{ "t_touffe", -30, 12 },
			{ "t_fougere", 31, 10 },
			{ "t_fougere", -37, 24 },
			{ "t_fleurs", 38, 22 },
			{ "t_touffe", 36, 38 },
			{ "t_touffe", -40, 42 },
			{ "t_fleurs", -30, 50 },
			{ "t_fougere", 50, -8 },
			{ "t_touffe", -52, -10 },
			{ "t_fleurs", -58, 4 },
			{ "t_fleurs", 62, 6 },
			{ "t_fougere", -66, -34 },
			{ "t_touffe", 68, -36 },
			{ "t_fleurs", 30, -24 },
			{ "t_fleurs", -29, -26 },
			{ "t_touffe", -72, 14 },
			{ "t_touffe", 74, 20 },
			{ "t_fougere", -70, 44 },
			{ "t_fougere", 56, 46 },
		} :: { { any } }
	do
		put(f[1], f[2], 0, f[3], rng:NextInteger(0, 359), 0.9 + rng:NextNumber() * 0.5)
	end
	-- Lisière : buissons serrés, palmiers, grands fromagers.
	for _, side in { -1, 1 } do
		for i = 0, 12 do
			put(
				"t_buisson",
				side * (88 + rng:NextNumber() * 3),
				0,
				52 - 21 * i,
				if side > 0 then 90 else -90,
				1.1 + rng:NextNumber() * 0.4
			)
		end
		for _, t in
			{
				{ 84, 40, 1.1 },
				{ 70, 54, 1.25 },
				{ 80, 2, 1.3 },
				{ 84, -60, 1.5 },
				{ 83, -110, 1.7 },
				{ 82, -160, 1.9 },
				{ 48, 62, 1.0 },
			}
		do
			put("t_arbre", side * t[1], -0.5, t[2], rng:NextInteger(0, 359), t[3])
		end
		for _, t in
			{
				{ 104, 22, 1.25 },
				{ 102, -36, 1.5 },
				{ 108, -92, 1.8 },
				{ 100, -150, 2.0 },
				{ 92, 76, 1.2 },
				{ 44, 82, 1.35 },
			}
		do
			put("t_fromager", side * t[1], -1, t[2], rng:NextInteger(0, 359), t[3])
		end
		put("t_fromager", side * 46, -1, -226, 20, 2.3)
	end
	for i = 0, 7 do
		put("t_buisson", -77 + 22 * i, 0, 64 + rng:NextNumber() * 3, 0, 1.2)
	end

	-- Jungle au loin : ferme l'horizon.
	for i = 0, 21 do
		local a = math.rad(i * 360 / 22 + rng:NextNumber() * 8)
		local r = 168 + rng:NextNumber() * 34
		put(
			if i % 3 == 0 then "t_arbre" else "t_fromager",
			math.cos(a) * r,
			-1,
			-62 + math.sin(a) * r,
			rng:NextInteger(0, 359),
			if i % 3 == 0 then 2.2 else 1.7 + rng:NextNumber() * 0.6
		)
	end
	for i = 0, 17 do
		local a = math.rad(i * 20)
		put("t_buisson", math.cos(a) * 150, -1, -62 + math.sin(a) * 158, 90 - i * 20, 3.2)
	end

	-- CRYPTE (x ±56, z -54 à -96) : trois travées, on fouille derrière les urnes et les pierres.
	floor(-60, 60, -96, -48, 0.2, 0)
	line("t_couloir", -56, -95.2, 56, -95.2, 0, 180, 14)
	for _, side in { -1, 1 } do
		line("t_couloir", side * 55.2, -54, side * 55.2, -96, 0, if side > 0 then 90 else -90, 14)
		line("t_couloir", side * 33, -54.8, 0, -54.8, 0, 0, 14)
		put("t_pilier", side * 19, 0, -67, 0)
		put("t_pilier", side * 19, 0, -83, 0)
		fire(side * 19, 0, -75, 0.8)
		fire(side * 52, 0, -58, 0.8)
		put("t_jaguar", side * 37, 0, -91, 180, 0.9)
		put("t_urne", side * 50, 0, -88, 30, 1.2)
		put("t_urne", side * 46.6, 0, -91.5, 90)
		put("t_urne", side * 27, 0, -92, 10)
		put("t_stele", side * 8, 0, -90, 180, 0.85)
		put("t_debris", side * 48, 0, -66, 60)
		put("t_rochers", side * 27, 0, -59, 200, 0.9)
		put("t_touffe", side * 52, 0, -72, 0, 0.8)
	end
	put("t_autel", 0, 0, -91, 180, 0.8)
	for i = 0, 7 do
		for k = 0, 2 do
			put("t_plafond", -49 + 14 * i, 16, -61 - 14 * k, 0)
		end
	end

	-- COULOIR PIÉGÉ (fidèle à la maquette) : masques des deux côtés, colonnes à pans coupés, lianes, ciel.
	local g = Temple.Gauntlet
	floor(g.x - 8, g.x + 4, -182, -86, 18.08, 0)
	for k = 0, 23 do -- quatrième rangée de dalles : les dalles rouges tombent pile dessus
		put("t_dallette", g.x + 6, 18.08, -88 - 4 * k, 0)
	end
	for _, side in { -1, 1 } do
		line("t_couloir", g.x + side * 8.6, -90, g.x + side * 8.6, -180, 18, if side > 0 then 90 else -90, 14)
		for _, z in g.rows do
			put("t_masque", g.x + side * 7.4, 20.8, z, if side > 0 then 90 else -90)
		end
		for _, z in { -100, -116, -132, -148, -164 } do
			put("t_pilastre", g.x + side * 8.2, 18, z, 0)
			put("t_liane", g.x + side * 7, 33.4, z + 4, if side > 0 then 90 else -90, 0.75)
		end
	end
	put("t_couloir", g.x, 18, -179.4, 180, 1.14)
	table.insert(list, { n = "t_autel", p = v(g.x, 18, -156), yaw = 180, s = 0.9, crush = true })
	put("t_debris", g.x - 4.5, 18, -163, 40, 0.8)
	put("t_debris", g.x + 4.8, 18, -164, 100, 0.7)

	for i, z in { -92, -108, -124, -140, -156, -172 } do -- lueur chaude en haut des murs, comme sur la maquette
		table.insert(list, { n = "", p = v(g.x + (if i % 2 == 0 then 5 else -5), 31, z), light = 11 })
	end

	-- CHAMBRE AU TRÉSOR (x 34 à 54, z -90 à -126) : le coffre est posé par le serveur au milieu.
	floor(32, 56, -126, -90, 18.08, 0)
	line("t_couloir", 34.8, -90, 34.8, -126, 18, -90, 14)
	line("t_couloir", 53.2, -90, 53.2, -126, 18, 90, 14)
	line("t_couloir", 34, -125.2, 54, -125.2, 18, 180, 14)
	for i = 0, 1 do
		for k = 0, 3 do
			put("t_plafond", 39.4 + 9.2 * i, 34 + 0.05 * i, -94.5 - 9 * k, 0, 0.72)
		end
	end
	for _, side in { -1, 1 } do
		put("t_jaguar", 44 + side * 5.4, 18, -119, 180, 0.8)
		fire(44 + side * 7, 18, -111, 0.7)
		put("t_urne", 44 + side * 7, 18, -104, 40 * side, 0.9)
	end
	put("t_masque", 44, 25, -124, 180, 1.2)

	-- SALLE DES JAGUARS (x ±30, z -126 à -188)
	floor(-30, 30, -186, -126, 36.08, 0)
	line("t_couloir", -30, -187.2, 30, -187.2, 36, 180, 14)
	line("t_couloir", -18, -126.8, 30, -126.8, 36, 0, 14)
	for _, side in { -1, 1 } do
		line("t_couloir", side * 29.2, -126, side * 29.2, -188, 36, if side > 0 then 90 else -90, 14)
		put("t_pilier", side * 15, 36, -143, 180)
		put("t_pilier", side * 15, 36, -171, 180)
		fire(side * 26, 36, -157)
		fire(side * 9, 36, -184, 0.8)
		put("t_jaguar", side * 20, 36, -183, 180)
	end
	put("t_autel", 0, 36, -182, 180)
	for i = 0, 3 do
		for k = 0, 4 do
			put("t_plafond", -22.5 + 15 * i, 52, -133 - 13 * k, 0, 1.08)
		end
	end

	-- SOMMET : sanctuaire ouvert, autour du serpent.
	floor(-36, 36, -194, -122, 54.03, 0.03)
	for _, x in { -30, 30 } do
		for _, z in { -126, -157, -188 } do
			put("t_pilier", x, 54, z, 180, 1.15)
		end
		for _, z in { -141.5, -172.5 } do
			put("t_linteau", x, 71, z, 90, 1.19)
		end
		fire(x * 0.8, 54, -185)
		fire(x * 0.72, 54, -126)
	end
	put("t_pilier", 0, 54, -188, 180, 1.15)
	for _, x in { -15, 15 } do
		put("t_linteau", x, 71, -188, 180, 1.16)
		put("t_linteau", x, 71, -126, 180, 1.16)
		put("t_liane", x, 71.4, -125, 180)
		put("t_liane", x * 1.3, 71.4, -187, 180)
	end
	return list
end
Temple.Decor = decorate()

return Temple
