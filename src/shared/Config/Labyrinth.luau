--!strict

-- Données du labyrinthe des Fouilles (module 7). Aucune logique ici : le plan est un GRAPHE de salles décrit en données (voir LabyrinthRules).
-- Chemin principal obligatoire (départ, salles de combat, boss) + salles optionnelles en cul-de-sac accrochées à des salles de combat.
-- Ajouter une salle de combat = ajouter "combat" dans MainPath (et une vague dans Combat.Waves) ; ajouter une salle optionnelle = une ligne dans Optional.
-- Valeurs PROVISOIRES, à régler avec l'équilibrage (durée cible : chemin minimal d'environ 5 minutes dans une expédition de 8 à 10 minutes).

export type RoomKind = {
	id: string,
	nameKey: string, -- nom affiché sur la mini-carte (traduit)
	optional: boolean, -- salle hors du chemin principal (cul-de-sac)
}

local Labyrinth = {}

Labyrinth.RoomKinds = {
	{ id = "start", nameKey = "labyrinth.room.start", optional = false },
	{ id = "combat", nameKey = "labyrinth.room.combat", optional = false },
	{ id = "boss", nameKey = "labyrinth.room.boss", optional = false },
	{ id = "treasure", nameKey = "labyrinth.room.treasure", optional = true },
	{ id = "trap", nameKey = "labyrinth.room.trap", optional = true },
} :: { RoomKind }

-- Chemin principal, du départ (sud) au boss (nord). Les salles « combat » prennent les vagues de Combat.Waves dans l'ordre.
Labyrinth.MainPath = { "start", "combat", "combat", "combat", "boss" } :: { string }

-- Salles optionnelles de CHAQUE expédition : une de chaque type listé, accrochées à des salles de combat distinctes (côté gauche ou droit tiré par la graine).
-- Il doit y avoir au plus autant de salles optionnelles que de salles de combat.
Labyrinth.Optional = { "treasure", "trap" } :: { string }

-- Géométrie : toutes les salles sont des rectangles de même taille posés sur une grille ; un couloir court de longueur `gap` relie deux salles voisines.
Labyrinth.Layout = {
	roomSize = Vector3.new(44, 16, 44), -- largeur (X), hauteur (Y), profondeur (Z)
	gap = 16, -- longueur du couloir entre deux salles
	doorWidth = 10,
	pillarSize = 4, -- côté d'un pilier carré (studs)
	-- Piliers des salles de combat et du boss : décalage (X, Z) depuis le centre de la salle. Solides pour les joueurs ; les ennemis (déplacés par le serveur sans
	-- collision) en sont écartés par LabyrinthRules.pushOut sur un cercle de rayon `pillarKeepOut` (demi-diagonale du pilier + rayon d'un ennemi).
	pillars = { { -12, -10 }, { 12, -10 }, { -12, 10 }, { 12, 10 } } :: { { number } },
	pillarKeepOut = 3.8,
}

return Labyrinth
