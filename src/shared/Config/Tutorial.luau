--!strict

-- Tutoriel d'accueil : une suite d'étapes FORCÉES (dans l'ordre) puis des astuces contextuelles non bloquantes. Données seulement :
-- ajouter une étape ou une astuce (et plus tard le tutoriel d'une Aile ou des Fouilles) = ajouter des lignes, la logique ne change pas.
-- Une étape se termine sur un événement validé par le SERVEUR (jamais sur une déclaration du client). Les textes sont des clés de Locale.

export type Step = {
	id: string,
	textKey: string, -- bulle affichée pendant l'étape
	completedBy: string, -- événement serveur qui valide l'étape : "gift", "buy", "steal"
}

export type Hint = {
	id: string,
	textKey: string,
	trigger: string, -- contexte détecté côté client (voir TutorialUI)
}

local Tutorial = {}

Tutorial.Steps = {
	{ id = "gift", textKey = "tutorial.gift", completedBy = "gift" }, -- ta première relique est offerte et déjà posée
	{ id = "buy", textKey = "tutorial.buy", completedBy = "buy" }, -- achète une relique sur le tapis
	{ id = "steal", textKey = "tutorial.steal", completedBy = "steal" }, -- vole le mannequin et ramène la relique à ta base
} :: { Step }

Tutorial.Hints = {
	{ id = "sell", textKey = "hint.sell", trigger = "sellable" },
	{ id = "vault", textKey = "hint.vault", trigger = "secondRelic" },
	{ id = "alarm", textKey = "hint.alarm", trigger = "playerNearby" },
	{ id = "net", textKey = "hint.net", trigger = "beingRobbed" },
	{ id = "rebirth", textKey = "hint.rebirth", trigger = "nearRebirth" },
} :: { Hint }

Tutorial.GiftSeconds = 8 -- secondes pendant lesquelles on montre la relique offerte avant de passer à l'achat
Tutorial.GiftItem = "egypt_scarab" -- la relique offerte à l'arrivée (une seule fois par compte)
Tutorial.StealReward = 500 -- pièces offertes à la fin du vol d'entraînement (une seule fois par compte)

return Tutorial
