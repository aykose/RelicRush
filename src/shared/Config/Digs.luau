--!strict

-- Les FOUILLES (expéditions) par Aile : données seulement. Une Fouille = une Aile (Config/Wings) + son pool d'arènes préconstruites, ses vagues de combat et son boss.
-- Le niveau de Rebirth requis n'est PAS répété ici : il vient de l'Aile (Wings.requiredRebirth), donc une seule source de vérité (voir DigRules.isUnlocked).
-- Ajouter la Fouille d'une nouvelle Aile = ajouter une ligne ici, construire ses arènes (tools/studio) et ajouter ses ennemis à Config/Combat.Enemies.
-- `enabled = false` : la Fouille est listée mais jamais jouable (contenu pas encore prêt).

local Combat = require(script.Parent.Combat)

export type Wave = { { type: string, count: number } }

-- Relique offerte quand l'équipe a trouvé TOUS les morceaux du tableau (1 par jour et par joueur, versée à la fin validée, jamais perdue : vitrine libre, sinon réserve).
export type DigReward = {
	item: string, -- id d'une relique de Config/Relics (obtainable = false)
	mutationWing: string, -- Aile dont on tire la mutation
	mutationLuck: number, -- multiplicateur de la chance de mutation (au lieu de x1)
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
		reward = { item = "special_painting", mutationWing = "Classic", mutationLuck = 5 }, -- « Le Tableau » : Épique, mutation 5 fois plus fréquente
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
	},
} :: { Dig }

return Digs
