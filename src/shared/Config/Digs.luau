--!strict

-- Les FOUILLES (expéditions) par Aile : données seulement. Une Fouille = une Aile (Config/Wings) + son pool d'arènes préconstruites, ses vagues de combat et son boss.
-- Le niveau de Rebirth requis n'est PAS répété ici : il vient de l'Aile (Wings.requiredRebirth), donc une seule source de vérité (voir DigRules.isUnlocked).
-- Ajouter la Fouille d'une nouvelle Aile = ajouter une ligne ici, construire ses arènes (tools/studio) et ajouter ses ennemis à Config/Combat.Enemies.
-- `enabled = false` : la Fouille est listée mais jamais jouable (contenu pas encore prêt).

local Combat = require(script.Parent.Combat)

export type Wave = { { type: string, count: number } }

export type Dig = {
	id: string,
	wing: string, -- id d'une Aile de Config/Wings
	nameKey: string, -- nom affiché (traduit)
	enabled: boolean,
	variant: string, -- clé de Labyrinth.Variants : forme de l'arène de la Fouille réelle
	tutorialVariant: string, -- clé de Labyrinth.Variants pour la Faille d'entraînement de cette Fouille
	arenaPrefix: string, -- les arènes sont les modèles « <arenaPrefix><n> » de Workspace.Labyrinths (n = 1 .. arenas)
	arenas: number, -- taille du pool d'arènes de cette Fouille
	bossId: string, -- id d'un ennemi de Combat.Enemies (celui qui ferme l'expédition)
	waves: { Wave }, -- une vague par salle de combat (Labyrinth.Maze.combatRooms)
	tutorialWaves: { Wave }, -- Faille d'entraînement : version courte (utilisée seulement si `tutorial` est vrai)
	tutorial: boolean, -- cette Fouille sert de Faille d'entraînement du tutoriel
}

local Digs = {}

Digs.List = {
	{
		id = "Classic",
		wing = "Classic",
		nameKey = "dig.classic",
		enabled = true,
		variant = "classic",
		tutorialVariant = "classic", -- provisoire : la Faille d'entraînement Classique n'existe pas encore (tutorial = false ci-dessous)
		arenaPrefix = "LabyrinthClassic_",
		arenas = 3,
		bossId = "curator",
		waves = Combat.ClassicWaves,
		tutorialWaves = Combat.ClassicTutorialWaves,
		tutorial = false, -- passera à true quand la Faille d'entraînement Classique sera construite (étape suivante)
	},
	{
		id = "Egypt",
		wing = "Egypt",
		nameKey = "dig.egypt",
		enabled = true,
		variant = "normal",
		tutorialVariant = "tutorial",
		arenaPrefix = "Labyrinth_",
		arenas = Combat.Expedition.arenas,
		bossId = Combat.Boss.id,
		waves = Combat.Waves,
		tutorialWaves = Combat.TutorialWaves,
		tutorial = true, -- jusqu'à ce que la Classique soit prête
	},
} :: { Dig }

return Digs
