--!strict

-- Présentation des boutons (2026-12-31, demande du propriétaire : « on ne sait pas à quoi servent les boutons »). Chaque bouton est présenté UNE fois,
-- au moment où il devient utile : l'écran s'assombrit, le bouton reste éclairé, le joueur le touche. Avant, le bouton n'est pas affiché : un téléphone
-- reste lisible. DONNÉES seulement : règles dans shared/GuideRules, dessin dans client/Guide. L'identifiant est gardé avec les astuces vues.

export type Entry = {
	id: string,
	titleKey: string, -- le nom écrit sous le bouton
	textKey: string, -- une phrase courte
}

local Guide = {}

-- Dans l'ordre de priorité.
Guide.List = {
	{ id = "g_bag", titleKey = "hud.bag", textKey = "guide.bag" },
	{ id = "g_home", titleKey = "hud.museum", textKey = "guide.home" },
	{ id = "g_workshop", titleKey = "hud.workshop", textKey = "guide.workshop" },
	{ id = "g_tools", titleKey = "hud.tools", textKey = "guide.tools" },
	{ id = "g_gifts", titleKey = "hud.gift", textKey = "guide.gifts" },
} :: { Entry }

Guide.HomeBag = 2 -- Gangues dans le sac avant de proposer de rentrer : juste ce qu'il faut pour « 3 reliques »
-- Outils : attend que toutes les reliques soient restaurées et leurs cartes fermées (2026-12-31, demande du propriétaire). Un joueur qui remplit
-- l'Atelier sans arrêt l'a quand même après ce délai : son objectif lui demande d'améliorer sa pioche.
Guide.ToolsMaxWait = 60
Guide.GiftGoal = 3 -- numéro de l'objectif (Config/Goals) à partir duquel on présente les cadeaux

-- Boutons sans présentation : ils apparaissent à cet objectif (rien de tout cela n'aide un débutant).
Guide.Later = { friends = 3, dynamite = 3, quests = 4 } :: { [string]: number }

Guide.SettleSeconds = 1.2 -- la situation doit durer un peu : jamais au milieu d'un message
Guide.PauseSeconds = 4 -- entre deux présentations
Guide.LaterAfter = 3 -- s : « Plus tard » apparaît
Guide.TimeoutSeconds = 25 -- sans réponse, le voile s'en va (le bouton reste)

return Guide
