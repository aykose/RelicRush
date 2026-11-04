--!strict

-- Tutoriel d'accueil : une suite d'étapes FORCÉES (dans l'ordre) puis des astuces contextuelles non bloquantes. Données seulement :
-- ajouter une étape ou une astuce (et plus tard le tutoriel d'une Aile ou des Fouilles) = ajouter des lignes, la logique ne change pas.
-- Une étape se termine sur un événement validé par le SERVEUR (jamais sur une déclaration du client). Les textes sont des clés de Locale.

export type Step = {
	id: string,
	textKey: string, -- bulle affichée pendant l'étape
	completedBy: string, -- événement qui valide l'étape : "gift", "buy", "steal" (serveur) ou une action de l'interface (« ui_... » : le joueur a ouvert l'écran ; « ack_... » : il a lu et touché « Compris »)
	target: string?, -- où pointe la flèche : "plate_catalogue", "plate_rebirth", "portal" (sinon la cible dépend de l'étape)
	ack: boolean?, -- true : un bouton « Compris » termine l'étape (écrans d'explication)
	doneKey: string?, -- message « Bien joué ! » affiché un moment APRÈS cette étape (avec une petite explication)
	card: boolean?, -- true : l'étape s'affiche en CARTE centrale (message de bienvenue) au lieu de la bulle du haut
}

export type Hint = {
	id: string,
	textKey: string,
	trigger: string, -- contexte détecté côté client (voir TutorialUI)
}

local Tutorial = {}

Tutorial.Steps = {
	{ id = "welcome", textKey = "tutorial.welcome.goal", completedBy = "ack_welcome", ack = true, card = true }, -- bienvenue : le nom du jeu et le but
	{ id = "gift", textKey = "tutorial.gift", completedBy = "gift", doneKey = "tutorial.done.gift" }, -- ta première relique est offerte et déjà posée
	{ id = "buy", textKey = "tutorial.buy", completedBy = "buy", doneKey = "tutorial.done.buy" }, -- achète une relique sur le tapis
	{ id = "steal", textKey = "tutorial.steal", completedBy = "steal", doneKey = "tutorial.done.steal" }, -- vole la relique du socle d'entraînement et ramène-la chez toi
	-- Présentation d'AFFILÉE du Catalogue (plaque puis explication) et du Rebirth (plaque puis explication), puis les Fouilles.
	{
		id = "catalogue",
		textKey = "tutorial.catalogue",
		completedBy = "ui_catalogue",
		target = "plate_catalogue",
		doneKey = "tutorial.done.catalogue",
	},
	{
		id = "wings",
		textKey = "tutorial.wings",
		completedBy = "ack_wings",
		ack = true,
		doneKey = "tutorial.done.wings",
	},
	{
		id = "rebirth",
		textKey = "tutorial.rebirth",
		completedBy = "ui_rebirth",
		target = "plate_rebirth",
		doneKey = "tutorial.done.rebirth",
	},
	{
		id = "rebirthInfo",
		textKey = "tutorial.rebirthInfo",
		completedBy = "ack_rebirth",
		ack = true,
		doneKey = "tutorial.done.rebirthInfo",
	},
	{
		id = "rift",
		textKey = "tutorial.rift",
		completedBy = "ui_rift",
		target = "portal",
		doneKey = "tutorial.done.rift",
	}, -- va jusqu'à la Faille des Fouilles
	{
		id = "riftInfo",
		textKey = "tutorial.riftInfo",
		completedBy = "ack_rift",
		ack = true,
		doneKey = "tutorial.done.riftInfo",
	},
	{ id = "end", textKey = "tutorial.end", completedBy = "ack_end", ack = true, doneKey = "tutorial.done.end" },
} :: { Step }

Tutorial.Hints = {
	{ id = "sell", textKey = "hint.sell", trigger = "sellable" },
	{ id = "vault", textKey = "hint.vault", trigger = "secondRelic" },
	{ id = "alarm", textKey = "hint.alarm", trigger = "playerNearby" },
	{ id = "net", textKey = "hint.net", trigger = "beingRobbed" },
	{ id = "rebirth", textKey = "hint.rebirth", trigger = "nearRebirth" },
} :: { Hint }

Tutorial.GiftSeconds = 8 -- secondes pendant lesquelles on montre la relique offerte avant de passer à l'achat
Tutorial.GiftItem = "art_palette" -- la relique offerte à l'arrivée (une seule fois par compte)
Tutorial.PedestalItem = "art_easel" -- relique commune posée sur le socle d'entraînement (celle qu'on vole)
Tutorial.StealReward = 500 -- pièces offertes à la fin du vol d'entraînement (une seule fois par compte)

-- Actions que le CLIENT peut annoncer pour valider une étape d'explication (aucune récompense n'y est attachée : le serveur ne retient que ces noms).
Tutorial.ClientActions = {} :: { [string]: boolean }
for _, step in Tutorial.Steps do
	if string.sub(step.completedBy, 1, 3) == "ui_" or string.sub(step.completedBy, 1, 4) == "ack_" then
		Tutorial.ClientActions[step.completedBy] = true
	end
end

return Tutorial
