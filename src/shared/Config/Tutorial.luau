--!strict

-- Tutoriel d'accueil : une suite d'étapes FORCÉES (dans l'ordre) puis des astuces contextuelles non bloquantes. Données seulement :
-- ajouter une étape ou une astuce (et plus tard le tutoriel d'une Aile ou des Fouilles) = ajouter des lignes, la logique ne change pas.
-- Une étape se termine sur un événement validé par le SERVEUR (jamais sur une déclaration du client). Les textes sont des clés de Locale.

export type Step = {
	id: string,
	textKey: string, -- bulle affichée pendant l'étape
	completedBy: string, -- événement qui valide l'étape : "gift", "buy", "steal", "rift_done" (serveur) ou une action de l'interface (« ui_... » : le joueur a ouvert l'écran ; « ack_... » : il a lu et touché « Compris »)
	target: string?, -- où pointe la flèche : "plate_catalogue", "plate_rebirth", "portal" (sinon la cible dépend de l'étape)
	ack: boolean?, -- true : un bouton « Compris » termine l'étape (écrans d'explication)
	doneKey: string?, -- message « Bien joué ! » affiché un moment APRÈS cette étape (avec une petite explication)
	card: boolean?, -- true : l'étape s'affiche en CARTE centrale (message de bienvenue) au lieu de la bulle du haut
}

export type Hint = {
	id: string,
	textKey: string,
	trigger: string, -- contexte détecté côté client (voir TutorialUI)
	calm: boolean?, -- attend la fin des premiers objectifs (Config/Goals)
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local Tutorial = {}

Tutorial.Steps = {
	{ id = "welcome", textKey = "tutorial.welcome.goal", completedBy = "ack_welcome", ack = true, card = true }, -- bienvenue : le nom du jeu et le but
	{ id = "gift", textKey = "tutorial.gift", completedBy = "gift", doneKey = "tutorial.done.gift" }, -- ta première relique est offerte et déjà posée
	{ id = "buy", textKey = "tutorial.buy", completedBy = "buy", doneKey = "tutorial.done.buy" }, -- achète une relique sur le tapis
	{ id = "steal", textKey = "tutorial.steal", completedBy = "steal", doneKey = "tutorial.done.steal" }, -- vole la relique du socle d'entraînement et ramène-la chez toi
	-- Les menus (Catalogue, Rebirth, Ailes) n'ont plus d'étape forcée : ce sont des plaques au sol que le joueur découvre seul. Reste la Faille : aller au portail, puis FINIR une
	-- expédition d'entraînement simplifiée (une salle, un gardien affaibli, des messages d'aide pendant la partie).
	{
		id = "rift",
		textKey = "tutorial.rift",
		completedBy = "ui_rift",
		target = "portal",
		doneKey = "tutorial.done.rift",
	}, -- va jusqu'à la Faille des Fouilles
	{
		id = "riftRun",
		textKey = "tutorial.riftRun",
		completedBy = "rift_done", -- validé par le SERVEUR : victoire de l'expédition d'entraînement (jamais une action du client)
		target = "portal",
		doneKey = "tutorial.done.riftRun",
	},
	{ id = "end", textKey = "tutorial.end", completedBy = "ack_end", ack = true, doneKey = "tutorial.done.end" },
} :: { Step }

-- Refonte 2026-12-19 (docs/REFONTE_2026-12-19.md, section 12) : avec le Gouffre, les 90 premières secondes deviennent « creuse, trouve, dépose, découvre ».
-- Les étapes du tapis (achat) et du vol (la Nuit des Voleurs ne dure que 4 min par heure) disparaissent ; la Faille d'entraînement reste (c'est le Tombeau).
-- Validées par le SERVEUR (PitService) : première Gangue dans le sac, dépôt au musée, première révélation.
-- 2026-12-31 (statistiques : 75 arrivés, 46 Gangues trouvées, 23 déposées) : une seule consigne à la fois et aucun message entre deux étapes. L'étape « gift »
-- passe toute seule (GiftSeconds) mais RESTE dans la liste : les profils et l'entonnoir comptent par numéro.
Tutorial.PitSteps = {
	{ id = "welcome", textKey = "tutorial.welcome.goal", completedBy = "ack_welcome", ack = true, card = true },
	{ id = "gift", textKey = "tutorial.gift", completedBy = "gift" },
	{ id = "dig", textKey = "tutorial.dig", completedBy = "pit_gangue", target = "pit" },
	{ id = "deposit", textKey = "tutorial.deposit", completedBy = "pit_deposit", target = "home" },
	{ id = "reveal", textKey = "tutorial.reveal", completedBy = "pit_reveal", doneKey = "tutorial.done.reveal" },
	{
		id = "rift",
		textKey = "tutorial.rift",
		completedBy = "ui_rift",
		target = "portal",
		doneKey = "tutorial.done.rift",
	},
	{
		id = "riftRun",
		textKey = "tutorial.riftRun",
		completedBy = "rift_done",
		target = "portal",
		doneKey = "tutorial.done.riftRun",
	},
	{ id = "end", textKey = "tutorial.end", completedBy = "ack_end", ack = true, doneKey = "tutorial.done.end" },
} :: { Step }
if Settings.Features.pit then
	Tutorial.Steps = Tutorial.PitSteps
	-- Sans entrée par la Faille (on n'entre en Fouille que par le Tombeau), le tutoriel finit sur creuser, déposer, découvrir.
	if not Settings.Features.riftEntry then
		local kept = {}
		for _, step in Tutorial.PitSteps do
			if step.id ~= "rift" and step.id ~= "riftRun" then
				table.insert(kept, step)
			end
		end
		Tutorial.Steps = kept
	end
end

Tutorial.Hints = {
	{ id = "sell", textKey = "hint.sell", trigger = "sellable", calm = true },
	{ id = "vault", textKey = "hint.vault", trigger = "secondRelic", calm = true },
	{ id = "alarm", textKey = "hint.alarm", trigger = "playerNearby" },
	{ id = "net", textKey = "hint.net", trigger = "beingRobbed" },
	{ id = "rebirth", textKey = "hint.rebirth", trigger = "nearRebirth" },
} :: { Hint }

Tutorial.favoriteId = "favorite" -- « ajouter aux favoris » proposé, une seule fois par compte (client/FavoritePrompt)
Tutorial.tradeNewsId = "news_trade" -- « l'échange est là », une seule fois par compte (client/NewsUI)
Tutorial.GiftSeconds = 0 -- la flèche du Gouffre apparaît dès la fin de la carte de bienvenue (8 s avant le 2026-12-31 : des joueurs partaient)
Tutorial.SkipAfterSeconds = 20 -- « Passer » n'apparaît que si le joueur reste bloqué sur une étape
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
