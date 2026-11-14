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
} :: { RoomKind }

Labyrinth.Maze = {
	cols = 4,
	rows = 5,
	minSolutionLength = 8, -- nombre minimal de cellules du chemin le plus court départ -> boss (départ et boss compris)
	combatRooms = 3, -- salles de combat sur ce chemin (une vague de Combat.Waves chacune, dans l'ordre du chemin)
	combatPositions = { 0.3, 0.55, 0.8 } :: { number }, -- où elles tombent sur le chemin (fraction de sa longueur)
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
Labyrinth.Optional = { "treasure", "trap" } :: { string }

-- Une variante de labyrinthe = sa grille + ses salles cachées. "normal" est l'expédition réelle, "tutorial" la Faille d'entraînement.
export type Variant = { maze: typeof(Labyrinth.Maze), optional: { string } }
Labyrinth.Variants = {
	normal = { maze = Labyrinth.Maze, optional = Labyrinth.Optional },
	tutorial = { maze = Labyrinth.TutorialMaze, optional = {} :: { string } },
} :: { [string]: Variant }

-- Coffres des salles cachées : UN par salle cachée, ouvert une seule fois par expédition (maintien de l'invite, vérifié par le serveur). Les Fragments sont un BONUS
-- versé à la fin VALIDÉE de l'expédition avec les autres récompenses (jamais en cours de route) ; jamais une caisse, jamais contre des Robux.
Labyrinth.Chests = {
	treasure = { fragments = 10, holdSeconds = 1.2 },
	trap = { fragments = 5, holdSeconds = 1.2 }, -- petite récompense : la salle piégée est un risque, pas un jackpot (0 pour ne rien donner)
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
