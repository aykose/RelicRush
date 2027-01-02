--!strict

-- Données du labyrinthe des Fouilles (module 7). Aucune logique ici : le labyrinthe est une GRILLE de cellules (cols x rows) dont une graine serveur tire les
-- passages (voir LabyrinthRules.generate) : un vrai labyrinthe avec des chemins, des culs-de-sac et quelques boucles. Le départ est sur la rangée du bas (sud), le
-- boss dans la cellule la plus lointaine. Les salles de combat sont sur le chemin le plus court vers le boss ; le trésor et la salle piégée sont au fond de
-- culs-de-sac hors de ce chemin (donc cachés : il faut explorer). Ajouter une salle de combat = changer `combatRooms` ET ajouter une vague dans Combat.Waves.
-- Valeurs PROVISOIRES, à régler avec l'équilibrage (durée cible : une expédition dure de 5 à 8 minutes AU PLUS, limite dure 8 minutes ; le chemin le plus court vers le boss se parcourt en moins d'une minute, le reste est le temps des combats, de l'exploration et du boss).

export type RoomKind = {
	id: string,
	nameKey: string, -- nom affiché sur la mini-carte (traduit)
	optional: boolean, -- salle cachée au fond d'un cul-de-sac, hors du chemin vers le boss
}

local Labyrinth = {}

Labyrinth.RoomKinds = {
	{ id = "start", nameKey = "labyrinth.room.start", optional = false },
	{ id = "hall", nameKey = "labyrinth.room.hall", optional = false },
	{ id = "combat", nameKey = "labyrinth.room.combat", optional = false },
	{ id = "boss", nameKey = "labyrinth.room.boss", optional = false },
	{ id = "treasure", nameKey = "labyrinth.room.treasure", optional = true },
	{ id = "trap", nameKey = "labyrinth.room.trap", optional = true },
	{ id = "search", nameKey = "labyrinth.room.search", optional = false }, -- salle SANS ennemis à fouiller (Fouille Classique : morceaux du tableau cachés dedans)
	{ id = "gauntlet", nameKey = "labyrinth.room.gauntlet", optional = false }, -- couloir piégé du Temple du Serpent (Config/Temple.Gauntlet)
	{ id = "puzzle", nameKey = "labyrinth.room.puzzle", optional = true }, -- énigme d'équipe : 2 dalles à allumer en même temps (Labyrinth.Puzzle) ; elle ouvre le boss
} :: { RoomKind }

Labyrinth.Maze = {
	cols = 4,
	rows = 5,
	minSolutionLength = 8, -- nombre minimal de cellules du chemin le plus court départ -> boss (départ et boss compris)
	-- Mode B (docs/PLAN_TOMBEAUX.md, décision du 2026-12-20) : UNE salle de combat (avant : 3), au milieu du chemin. Le reste est exploration et énigme.
	combatRooms = 1, -- salles de combat sur ce chemin (une vague de Combat.Waves chacune, dans l'ordre du chemin)
	combatPositions = { 0.55 } :: { number }, -- où elles tombent sur le chemin (fraction de sa longueur)
	extraLoops = 2, -- passages supplémentaires ouverts après le labyrinthe parfait (créent des boucles et des raccourcis)
	maxAttempts = 200, -- essais de la graine pour obtenir un plan qui respecte tout ce qui précède
}

-- Variante d'ENTRAÎNEMENT (Faille du tutoriel) : même grille et même décor, mais UNE seule salle de combat, aucune salle cachée (ni coffre ni dalles piégées) et un
-- chemin plus court. Mêmes champs que Labyrinth.Maze ; la grille (cols, rows) doit rester identique, c'est celle du décor préconstruit.
Labyrinth.TutorialMaze = {
	cols = Labyrinth.Maze.cols,
	rows = Labyrinth.Maze.rows,
	minSolutionLength = 5,
	combatRooms = 1,
	combatPositions = { 0.5 } :: { number },
	extraLoops = 3,
	maxAttempts = 200,
}

-- Salles cachées : une de chaque type listé, chacune au fond d'un cul-de-sac distinct hors du chemin vers le boss.
Labyrinth.Optional = { "treasure", "trap", "puzzle" } :: { string }

-- Fouille CLASSIQUE (Réserves du musée) : PLAN FIXE (dessiné à la main, pas tiré d'une graine), peu de salles mais GRANDES et OUVERTES : aucune porte scellée, aucune
-- salle ne se referme pendant un combat ; seul le grand tableau du fond bloque l'entrée du boss jusqu'à ce que tous les ennemis soient vaincus. Grille 3 x 2 :
--   rangée 1 (nord) :  [chercher] [combat 3] [boss]      le tableau est le passage « combat 3 -> boss »
--   rangée 0 (sud)  :  [départ]   [combat 1] [combat 2]
-- Le départ et la salle du nord-ouest sont à fouiller (2 salles « search », sans ennemis) : 3 salles de combat + 2 à fouiller = 5 salles, puis la salle du boss.
Labyrinth.ClassicMaze = {
	cols = 3,
	rows = 2,
	minSolutionLength = 4,
	combatRooms = 1,
	combatPositions = {} :: { number },
	extraLoops = 0,
	maxAttempts = 1,
}

export type PlanRoom = {
	col: number,
	row: number,
	kind: string,
	combatIndex: number?,
	-- Salle à sa propre place (Temple du Serpent : des étages). Sans ces champs, la salle est à sa case de la grille.
	center: Vector3?, -- depuis l'origine de l'arène ; y = son sol
	size: Vector3?,
	entry: Vector3?, -- où mène la flèche tant que la salle n'est pas finie
	pieceSpots: { Vector3 }?, -- cachettes de SON morceau (depuis son centre), une tirée au hasard
	pillars: { { number } }?,
}
export type Plan = {
	rooms: { PlanRoom },
	doors: { { { number } } }, -- paires { { col, rangée }, { col, rangée } } de cellules voisines
	start: { number },
	boss: { number },
	bossDoor: { { number } }, -- le passage fermé par le tableau (une paire de cellules)
	pieceGates: boolean?, -- une salle ne s'ouvre qu'avec le morceau de la salle d'avant (Temple du Serpent)
}
export type Geometry = { roomSize: Vector3, gap: number, pillars: { { number } } }

Labyrinth.ClassicPlan = {
	rooms = {
		-- Mode B (2026-12-20) : 1 salle de combat (l'antichambre du tableau, sur tous les chemins), l'énigme au fond du cul-de-sac est,
		-- les morceaux du tableau dans les 2 salles de l'ouest (les seules qui ont des « PieceSpots » dans le décor).
		{ col = 0, row = 0, kind = "start" },
		{ col = 1, row = 0, kind = "hall" },
		{ col = 2, row = 0, kind = "puzzle" },
		{ col = 0, row = 1, kind = "search" },
		{ col = 1, row = 1, kind = "combat", combatIndex = 1 },
		{ col = 2, row = 1, kind = "boss" },
	},
	doors = {
		{ { 0, 0 }, { 1, 0 } },
		{ { 1, 0 }, { 2, 0 } },
		{ { 0, 0 }, { 0, 1 } },
		{ { 1, 0 }, { 1, 1 } },
		{ { 0, 1 }, { 1, 1 } },
		{ { 1, 1 }, { 2, 1 } }, -- le tableau
	},
	start = { 0, 0 },
	boss = { 2, 1 },
	bossDoor = { { 1, 1 }, { 2, 1 } },
} :: Plan

-- Faille d'ENTRAÎNEMENT Classique : les MÊMES arènes et les mêmes passages (donc le même décor préconstruit), mais UNE seule salle de combat, aucune salle à fouiller ni
-- morceau du tableau : départ -> combat -> salle vide -> tableau -> boss. Les cellules inutilisées sont de simples salles de passage (« hall »).
Labyrinth.ClassicTutorialMaze = {
	cols = Labyrinth.ClassicMaze.cols,
	rows = Labyrinth.ClassicMaze.rows,
	minSolutionLength = 4,
	combatRooms = 1,
	combatPositions = {} :: { number },
	extraLoops = 0,
	maxAttempts = 1,
}

Labyrinth.ClassicTutorialPlan = {
	rooms = {
		{ col = 0, row = 0, kind = "start" },
		{ col = 1, row = 0, kind = "combat", combatIndex = 1 },
		{ col = 2, row = 0, kind = "hall" },
		{ col = 0, row = 1, kind = "hall" },
		{ col = 1, row = 1, kind = "hall" },
		{ col = 2, row = 1, kind = "boss" },
	},
	doors = Labyrinth.ClassicPlan.doors,
	start = Labyrinth.ClassicPlan.start,
	boss = Labyrinth.ClassicPlan.boss,
	bossDoor = Labyrinth.ClassicPlan.bossDoor,
} :: Plan

-- TEMPLE DU SERPENT (2027-01-01) : une pyramide, une salle par étage, dans l'ordre. Aucune énigme. Murs, pièges et décor : Config/Temple.
Labyrinth.TempleMaze = {
	cols = 2,
	rows = 5,
	minSolutionLength = 5,
	combatRooms = 1,
	combatPositions = {} :: { number },
	extraLoops = 0,
	maxAttempts = 1,
}

Labyrinth.TemplePlan = {
	rooms = {
		{ col = 0, row = 0, kind = "start", center = Vector3.new(0, 0, 7), size = Vector3.new(180, 16, 106) },
		{
			col = 0,
			row = 1,
			kind = "search",
			center = Vector3.new(0, 0, -75),
			size = Vector3.new(112, 15, 42),
			entry = Vector3.new(40, 3, -46),
			pieceSpots = {
				Vector3.new(50, 0, -17.5),
				Vector3.new(-50, 0, -17.5),
				Vector3.new(27, 0, -18.8),
				Vector3.new(-27, 0, -18.8),
				Vector3.new(8, 0, -17.6),
				Vector3.new(-53, 0, 3),
				Vector3.new(53, 0, 3),
			},
		},
		{
			col = 0,
			row = 2,
			kind = "gauntlet",
			center = Vector3.new(-46, 18, -135),
			size = Vector3.new(16, 16, 90),
			entry = Vector3.new(-46, 21, -78),
			pieceSpots = { Vector3.new(0, 2.4, -21) },
		},
		{ col = 1, row = 2, kind = "treasure", center = Vector3.new(44, 18, -108), size = Vector3.new(20, 15, 36) }, -- facultative
		{
			col = 0,
			row = 3,
			kind = "combat",
			combatIndex = 1,
			center = Vector3.new(0, 36, -157),
			size = Vector3.new(60, 15, 62),
			entry = Vector3.new(-24, 39, -116),
			pieceSpots = { Vector3.new(0, 2.7, -25) },
			pillars = { { -15, -14 }, { 15, -14 }, { -15, 14 }, { 15, 14 } },
		},
		{
			col = 0,
			row = 4,
			kind = "boss",
			center = Vector3.new(0, 54, -157),
			size = Vector3.new(62, 40, 64),
			entry = Vector3.new(0, 39, -94),
		},
	},
	doors = {
		{ { 0, 0 }, { 0, 1 } },
		{ { 0, 1 }, { 0, 2 } },
		{ { 0, 2 }, { 1, 2 } },
		{ { 0, 2 }, { 0, 3 } },
		{ { 0, 3 }, { 0, 4 } },
	},
	start = { 0, 0 },
	boss = { 0, 4 },
	bossDoor = { { 0, 3 }, { 0, 4 } },
	pieceGates = true,
} :: Plan

-- Salles plus grandes que celles d'Égypte et passages très larges ; aucun pilier (les obstacles viennent du décor, pas de la logique).
Labyrinth.ClassicGeometry = {
	roomSize = Vector3.new(80, 18, 70),
	gap = 10,
	pillars = {} :: { { number } },
} :: Geometry

-- Une variante de labyrinthe = sa grille + ses salles cachées. "normal" est l'expédition réelle d'Égypte, "tutorial" la Faille d'entraînement, "classic" la Fouille Classique.
-- `plan` (facultatif) : plan FIXE au lieu d'un labyrinthe tiré d'une graine ; `geometry` (facultatif) : tailles propres à la variante ; `openRooms` : les salles ne
-- se referment pas pendant un combat (seules les portes du boss restent fermées).
export type Variant = {
	maze: typeof(Labyrinth.Maze),
	optional: { string },
	plan: Plan?,
	geometry: Geometry?,
	openRooms: boolean?,
	pieces: number?, -- morceaux de la relique de la Fouille cachés par expédition ; nil = aucun
	-- Où les cacher : derrière un meuble (HidingProps), dans les salles à fouiller en Classique ; en Égypte (labyrinthe tiré d'une graine), un morceau par
	-- salle de passage, d'abord hors du chemin du boss (LabyrinthRules.pieceRoomIds). `pieceStyle` : l'allure du morceau ("painting", "sarcophagus" ou "calendar").
	pieceStyle: string?,
}
Labyrinth.Variants = {
	normal = { maze = Labyrinth.Maze, optional = Labyrinth.Optional, pieces = 3, pieceStyle = "sarcophagus" },
	aztec = {
		maze = Labyrinth.TempleMaze,
		optional = {} :: { string },
		plan = Labyrinth.TemplePlan,
		geometry = { roomSize = Vector3.new(60, 16, 62), gap = 10, pillars = {} :: { { number } } },
		pieces = 3,
		pieceStyle = "calendar",
	},
	tutorial = { maze = Labyrinth.TutorialMaze, optional = {} :: { string } },
	classic = {
		maze = Labyrinth.ClassicMaze,
		optional = {} :: { string },
		plan = Labyrinth.ClassicPlan,
		geometry = Labyrinth.ClassicGeometry,
		openRooms = true,
		pieces = 3,
		pieceStyle = "painting",
	},
	classicTutorial = {
		maze = Labyrinth.ClassicTutorialMaze,
		optional = {} :: { string },
		plan = Labyrinth.ClassicTutorialPlan,
		geometry = Labyrinth.ClassicGeometry,
		openRooms = true,
	},
} :: { [string]: Variant }

-- Coffres des salles cachées : UN par salle cachée, ouvert une seule fois par expédition (maintien de l'invite, vérifié par le serveur). Les Fragments sont un BONUS
-- versé à la fin VALIDÉE de l'expédition avec les autres récompenses (jamais en cours de route) ; jamais une caisse, jamais contre des Robux.
Labyrinth.Chests = {
	treasure = { fragments = 10, holdSeconds = 1.2 },
	trap = { fragments = 5, holdSeconds = 1.2 }, -- petite récompense : la salle piégée est un risque, pas un jackpot (0 pour ne rien donner)
	-- Morceau de la relique de la Fouille (Tableau, Sarcophage d'or) : même mécanique qu'un coffre (invite maintenue, vérifié par le serveur, Fragments versés à la fin VALIDÉE seulement).
	piece = { fragments = 5, holdSeconds = 1.2 },
}

-- Meubles du décor derrière lesquels un morceau peut être caché (LabyrinthRules.hideSpot), et réglages de la cachette (studs).
Labyrinth.HidingProps = {
	urn = true,
	rubble = true,
	crate = true,
	crate_stack = true,
	pedestal = true,
	dust_sheet = true,
} :: { [string]: boolean }
Labyrinth.HideGap = 0.9 -- entre le bord du meuble et le morceau
Labyrinth.HideMinDistance = 14 -- un meuble plus près du centre ne cache rien
Labyrinth.HideWallMargin = 1.8

-- Fin d'une Fouille : le joueur reste sur place pour retourner ses cartes ; au bout de ce temps (absent, client planté), le serveur le ramène au musée.
Labyrinth.EndStaySeconds = 45

-- Énigme d'équipe (mode B) : 2 dalles dorées de part et d'autre de la salle. Une dalle s'allume quand un joueur marche dessus et RESTE allumée
-- `litSeconds` après son départ : à deux, chacun se tient sur une dalle ; seul, on court de l'une à l'autre. Les 2 allumées ensemble = résolue,
-- et le passage du boss peut s'ouvrir (avec la salle de combat vaincue). Une petite récompense en Fragments, versée à la fin validée.
Labyrinth.Puzzle = {
	plateOffset = 15, -- distance (studs) du centre de la salle à chaque dalle, sur l'axe X
	plateSize = 7,
	litSeconds = 4,
	fragments = 10,
}

-- Salle piégée : une grille de dalles autour du coffre central. Toutes les `intervalSeconds`, `tilesPerWave` dalles clignotent (avertissement `warnSeconds`), puis
-- frappent `activeSeconds` : un joueur dessus perd `damage` points (une fois par frappe). Simulée seulement tant qu'un joueur est dans la salle.
Labyrinth.Trap = {
	grid = 5, -- 5 x 5 dalles, la case centrale est le coffre
	tileSize = 6, -- côté d'une dalle (studs)
	tileSpacing = 9, -- distance entre deux centres de dalles
	-- DURCIE le 2026-11-10 (demande de l'utilisateur : « rends la salle des pièges plus dure ») : vagues plus rapprochées (1,6 s au lieu de 2,2), 9 dalles par vague au lieu de 5 (sur 24),
	-- coups plus forts (22 au lieu de 15), annonce raccourcie à 1 s (elle reste supérieure à un temps de réaction sur mobile). Récompense du coffre inchangée (Labyrinth.Chests.trap).
	intervalSeconds = 1.6,
	warnSeconds = 1.0,
	activeSeconds = 0.6,
	tilesPerWave = 9,
	damage = 22,
}

-- Géométrie : toutes les cellules sont des carrés de même taille ; un couloir court de longueur `gap` relie deux cellules voisines ouvertes.
Labyrinth.Layout = {
	roomSize = Vector3.new(50, 16, 50), -- largeur (X), hauteur (Y), profondeur (Z)
	gap = 12, -- longueur du couloir entre deux cellules
	doorWidth = 10, -- assez large pour passer au pouce sur mobile
	pillarSize = 4, -- côté d'un pilier carré (studs)
	-- Piliers : décalage (X, Z) depuis le centre de la cellule. Présents dans TOUTES les cellules du décor, mais seulement visibles et solides dans les salles de
	-- combat et du boss (le serveur masque les autres, voir LabyrinthService.prepare). Solides pour les joueurs ; les ennemis (déplacés par le serveur sans
	-- collision) en sont écartés par LabyrinthRules.pushOut sur un cercle de rayon `pillarKeepOut` (demi-diagonale du pilier + rayon d'un ennemi).
	pillars = { { -12, -10 }, { 12, -10 }, { -12, 10 }, { 12, 10 } } :: { { number } },
	pillarKeepOut = 3.8,
}

return Labyrinth
