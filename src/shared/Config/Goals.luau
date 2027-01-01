--!strict

-- Objectifs des 10 premières minutes (2026-12-31, statistiques de la pub : un joueur sur dix restait 5 minutes). Après le tutoriel, UN but à la fois
-- en haut de l'écran, chacun donne un cadeau. DONNÉES seulement : règles dans shared/GoalRules, versement dans GoalService, affichage dans GoalUI.
-- La sauvegarde garde le NUMÉRO de l'objectif : on ajoute à la fin. Changer l'ordre = convertir les sauvegardes (GoalRules.sanitize) et décaler
-- les numéros de Config/Guide et GuideRules. Valeurs PROVISOIRES.

export type Reward = {
	kind: string, -- "coins", "dynamite", "crate" (caisse basique) ou "fragments"
	amount: number,
}

export type Goal = {
	id: string, -- nom envoyé aux statistiques
	measure: string, -- ce que l'on compte (GoalRules.progress)
	target: number,
	textKey: string,
	icon: string,
	action: string, -- toucher le bandeau : "home" (aller au musée), "panel:nom" (ouvrir une fenêtre) ou "" (rien)
	reward: Reward,
	skipAt: number?, -- reliques restaurées à partir desquelles on passe au suivant sans cadeau : un but ignoré ne bloque pas les autres
}

local Goals = {}

Goals.List = {
	{
		id = "night",
		measure = "night",
		target = 1,
		textKey = "goal.night",
		icon = "gangue",
		action = "home",
		reward = { kind = "coins", amount = 500 },
		skipAt = 3,
	},
	{
		id = "relics3",
		measure = "restored",
		target = 3, -- la relique du tutoriel compte : on commence à 1 sur 3
		textKey = "goal.relics",
		icon = "amphora",
		action = "",
		reward = { kind = "coins", amount = 500 },
	},
	{
		id = "pickaxe",
		measure = "pickaxe",
		target = 2,
		textKey = "goal.pickaxe",
		icon = "pick",
		action = "panel:upgrades",
		reward = { kind = "dynamite", amount = 1 },
	},
	{
		id = "relics8",
		measure = "restored",
		target = 8,
		textKey = "goal.relics",
		icon = "amphora",
		action = "",
		reward = { kind = "crate", amount = 1 },
	},
	{
		id = "crate",
		measure = "crates",
		target = 1,
		textKey = "goal.crate",
		icon = "chest",
		action = "panel:crates",
		reward = { kind = "fragments", amount = 25 },
	},
} :: { Goal }

Goals.PauseSeconds = 4 -- au moins ce temps entre deux cadeaux : on voit chacun

return Goals
