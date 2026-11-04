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
	{ id = "gift", textKey = "tutorial.gift", completedBy = "gift" }, -- ta première relique est offerte et déjà posée
	{ id = "buy", textKey = "tutorial.buy", completedBy = "buy" }, -- achète une relique sur le tapis
	{ id = "steal", textKey = "tutorial.steal", completedBy = "steal" }, -- vole le mannequin et ramène la relique à ta base
	-- Les menus sont sur des plaques au sol (Hub des services du musée) : on le fait découvrir en marchant dessus.
	{ id = "catalogue", textKey = "tutorial.catalogue", completedBy = "ui_catalogue", target = "plate_catalogue" },
	{ id = "wings", textKey = "tutorial.wings", completedBy = "ack_wings", ack = true }, -- explication des Ailes et des sets
	{ id = "rift", textKey = "tutorial.rift", completedBy = "ui_rift", target = "portal" }, -- va jusqu'à la Faille des Fouilles
	{ id = "riftInfo", textKey = "tutorial.riftInfo", completedBy = "ack_rift", ack = true }, -- explication des Fouilles
	{ id = "rebirth", textKey = "tutorial.rebirth", completedBy = "ui_rebirth", target = "plate_rebirth" },
	{ id = "end", textKey = "tutorial.end", completedBy = "ack_end", ack = true },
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
Tutorial.StealReward = 500 -- pièces offertes à la fin du vol d'entraînement (une seule fois par compte)

-- Actions que le CLIENT peut annoncer pour valider une étape d'explication (aucune récompense n'y est attachée : le serveur ne retient que ces noms).
Tutorial.ClientActions = {} :: { [string]: boolean }
for _, step in Tutorial.Steps do
	if string.sub(step.completedBy, 1, 3) == "ui_" or string.sub(step.completedBy, 1, 4) == "ack_" then
		Tutorial.ClientActions[step.completedBy] = true
	end
end

return Tutorial
