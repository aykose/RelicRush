--!strict

-- Les FOUILLES (expéditions) par Aile : données seulement. Une Fouille = une Aile (Config/Wings) + son pool d'arènes préconstruites, ses vagues de combat et son boss.
-- Le niveau de Rebirth requis n'est PAS répété ici : il vient de l'Aile (Wings.requiredRebirth), donc une seule source de vérité (voir DigRules.isUnlocked).
-- Ajouter la Fouille d'une nouvelle Aile = ajouter une ligne ici, construire ses arènes (tools/studio) et ajouter ses ennemis à Config/Combat.Enemies.
-- `enabled = false` : la Fouille est listée mais jamais jouable (contenu pas encore prêt).

local Combat = require(script.Parent.Combat)
local Wings = require(script.Parent.Wings)

export type Wave = { { type: string, count: number } }

-- Relique offerte quand l'équipe a trouvé TOUS les morceaux de la relique de la Fouille (1 par jour, par joueur ET par Fouille, versée à la fin
-- validée, jamais perdue : vitrine libre, sinon réserve). Les clés de texte nomment la relique de CETTE Fouille (Tableau, Sarcophage d'or...).
export type DigReward = {
	item: string, -- id d'une relique de Config/Relics (obtainable = false)
	mutationWing: string, -- Aile dont on tire la mutation
	mutationLuck: number, -- multiplicateur de la chance de mutation (au lieu de x1)
	pieceKey: string, -- message quand un morceau est trouvé ({0} trouvés sur {1})
	placedKey: string, -- message : relique posée dans une vitrine
	reservedKey: string, -- message : musée plein, relique dans la Réserve
	endKey: string, -- ligne de l'écran de fin
	endReserveKey: string, -- ligne de l'écran de fin (en Réserve)
}

export type Dig = {
	id: string,
	wing: string, -- id d'une Aile de Config/Wings
	nameKey: string, -- nom affiché (traduit)
	tombNameKey: string, -- nom de son Tombeau, au fond du Gouffre de cette Aile (docs/PLAN_TOMBEAUX.md)
	enabled: boolean,
	variant: string, -- clé de Labyrinth.Variants : forme de l'arène de la Fouille réelle
	tutorialVariant: string, -- clé de Labyrinth.Variants pour la Faille d'entraînement de cette Fouille
	arenaPrefix: string, -- les arènes sont les modèles « <arenaPrefix><n> » de Workspace.Labyrinths (n = 1 .. arenas)
	arenas: number, -- taille du pool d'arènes de cette Fouille
	bossId: string, -- id d'un ennemi de Combat.Enemies (celui qui ferme l'expédition)
	waves: { Wave }, -- une vague par salle de combat (Labyrinth.Maze.combatRooms)
	tutorialWaves: { Wave }, -- Faille d'entraînement : version courte (utilisée seulement si `tutorial` est vrai)
	tutorial: boolean, -- cette Fouille sert de Faille d'entraînement du tutoriel
	reward: DigReward?, -- relique de la Fouille (nil = aucune)
}

local Digs = {}

Digs.List = {
	{
		id = "Classic",
		wing = "Classic",
		nameKey = "dig.classic",
		tombNameKey = "tomb.classic",
		enabled = true,
		variant = "classic",
		tutorialVariant = "classicTutorial",
		arenaPrefix = "LabyrinthClassic_",
		arenas = 3,
		bossId = "curator",
		waves = Combat.ClassicWaves,
		tutorialWaves = Combat.ClassicTutorialWaves,
		tutorial = true, -- la Faille d'entraînement du tutoriel est la Faille Classique (1 salle de combat, voir Labyrinth.ClassicTutorialPlan)
		-- « Le Tableau » : Épique, mutation 5 fois plus fréquente
		reward = {
			item = "special_painting",
			mutationWing = "Classic",
			mutationLuck = 5,
			pieceKey = "run.piece",
			placedKey = "ok.painting.placed",
			reservedKey = "ok.painting.reserved",
			endKey = "end.painting",
			endReserveKey = "end.paintingReserve",
		},
	},
	{
		id = "Aztec",
		wing = "Aztec",
		nameKey = "dig.aztec",
		tombNameKey = "tomb.aztec",
		enabled = Wings.aztecOpen,
		variant = "aztec",
		tutorialVariant = "tutorial",
		arenaPrefix = "Labyrinth_", -- les arènes d'Égypte, rhabillées par StyleCView (attribut Look) : une arène prise l'est pour les deux Fouilles
		arenas = Combat.Expedition.arenas,
		bossId = "serpent",
		waves = Combat.AztecWaves,
		tutorialWaves = Combat.TutorialWaves,
		tutorial = false,
		-- « Le Calendrier d'or » (choix du propriétaire, 2027-01-01) : 3 morceaux
		reward = {
			item = "special_calendar",
			mutationWing = "Aztec",
			mutationLuck = 5,
			pieceKey = "run.piece.Aztec",
			placedKey = "ok.digRelic.Aztec.placed",
			reservedKey = "ok.digRelic.Aztec.reserved",
			endKey = "end.digRelic.Aztec",
			endReserveKey = "end.digRelic.Aztec.reserve",
		},
	},
	{
		id = "Egypt",
		wing = "Egypt",
		nameKey = "dig.egypt",
		tombNameKey = "tomb.egypt",
		enabled = true,
		variant = "normal",
		tutorialVariant = "tutorial",
		arenaPrefix = "Labyrinth_",
		arenas = Combat.Expedition.arenas,
		bossId = Combat.Boss.id,
		waves = Combat.Waves,
		tutorialWaves = Combat.TutorialWaves,
		tutorial = false, -- la Faille d'entraînement n'est plus égyptienne (l'Égypte se débloque au Rebirth 10)
		-- « Le Sarcophage d'or » (étape 6, 2026-12-21) : 3 morceaux dorés cachés dans les salles de passage du labyrinthe (Labyrinth.Variants.normal).
		reward = {
			item = "special_sarcophagus",
			mutationWing = "Egypt",
			mutationLuck = 5,
			pieceKey = "run.piece.Egypt",
			placedKey = "ok.digRelic.Egypt.placed",
			reservedKey = "ok.digRelic.Egypt.reserved",
			endKey = "end.digRelic.Egypt",
			endReserveKey = "end.digRelic.Egypt.reserve",
		},
	},
} :: { Dig }

return Digs
