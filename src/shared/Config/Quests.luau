--!strict

-- Quêtes quotidiennes : DONNÉES seulement. Décision (conseil, 2026-11-13) : option A + récompenses croissantes avec le niveau de Rebirth. 3 quêtes tirées par jour dans le pool,
-- tirage stocké dans le profil, jour UTC calculé par le serveur. Aucune quête de vol ni de victime (pas de farm entre amis, pas de grief). La progression ne vient que d'événements
-- validés par le serveur. Les récompenses ne remplacent aucun achat Robux (ni potion de chance, ni alarme). Bonus des 3 quêtes finies : des Fragments (un ticket de fouille
-- avant le 2026-12-21, tickets supprimés).
-- Ajouter une quête = ajouter une ligne dans Pool ; ajouter un palier de Rebirth = ajouter une ligne dans Bands. Valeurs de départ, à équilibrer à la bêta.

export type Quest = {
	id: string, -- clé stable (sauvegardée) ; sert aussi de clé de traduction « quest.<id> »
	event: string, -- événement serveur compté : "relicBought", "rareBought", "coinsEarned", "relicSold", "playMinutes", "pitBlocks", "pitDeepBlocks", "gangueRestored", "expedition" (plus utilisé)
	base: number, -- objectif de départ (avant l'échelle du palier de Rebirth)
	thresholdShare: number?, -- quête de pièces : l'objectif est cette part du seuil de pièces du prochain Rebirth (arrondi à 2 chiffres significatifs) ; `base` et targetMult sont alors ignorés
	minRebirths: number?, -- la quête n'est tirée qu'à partir de ce niveau de Rebirth (ex. Fouilles)
	feature: string?, -- la quête n'est tirée que si cet interrupteur de Settings.Features est vrai (ex. "pit" pour le Gouffre)
	weight: number, -- poids du tirage
}

export type Band = {
	minRebirths: number, -- palier actif dès ce niveau de Rebirth (le plus haut atteint s'applique)
	targetMult: number, -- multiplie l'objectif des quêtes à compteur
	coinMinutes: number, -- récompense en pièces par quête : minutes de revenu actuel
	fragments: number, -- récompense en Fragments par quête
}

local Quests = {}

Quests.perDay = 3
Quests.allDoneFragments = 25 -- bonus quand les 3 sont réclamées (une fois par jour ; même valeur qu'un ancien ticket converti)
Quests.deepLayerMin = 3 -- quête « creuse profond » : seuls comptent les blocs de cette couche ou plus bas (Config/Pit.Layers : 3 = la pierre, sous l'argile)

-- Chaque tirage contient AU MOINS une de ces quêtes (longues et passives : revenu ou temps de jeu), pour qu'il y ait toujours un objectif qui tient le joueur en jeu (rétention).
Quests.guaranteedAnyOf = { "earnCoins", "playTime" } :: { string }

Quests.rareMinOrder = 3 -- « Rare ou mieux » pour la quête buyRare : `order` de la rareté dans Config/Relics (3 = Rare)

Quests.coinsFloor = 500 -- pièces minimum d'une quête (débutants)
Quests.maxShareOfThreshold = 0.03 -- une quête ne rapporte jamais plus de cette part du seuil du Rebirth en cours

Quests.Pool = {
	{ id = "buyRelics", event = "relicBought", base = 3, weight = 40 },
	{ id = "buyRare", event = "rareBought", base = 1, weight = 25 }, -- relique Rare ou mieux
	-- Quête de pièces : objectif ABSOLU qui suit le niveau (1/35 du seuil du prochain Rebirth : 20 000 au Rebirth 0, soit 700 000 / 35). Le seuil vaut déjà « revenu moyen visé x durée visée »,
	-- donc l'objectif suit ce que le joueur doit toucher à ce niveau ; la part est volontairement un peu haute, car le revenu monte pendant qu'il joue (reliques achetées) et il finirait trop vite.
	-- Seuls comptent les pièces gagnées par le revenu (jamais les ventes, récompenses de quêtes, packs ou cadeaux).
	{ id = "earnCoins", event = "coinsEarned", base = 0, thresholdShare = 1 / 35, weight = 25 },
	{ id = "sellRelics", event = "relicSold", base = 2, weight = 15 },
	-- 2026-12-21 : la quête « fais une expédition » est retirée (on n'entre plus que par le Tombeau, qui peut ne pas s'ouvrir pendant la session).
	-- Elle est remplacée par une quête du Gouffre qui aide le serveur à atteindre le fond (donc le Tombeau).
	-- Refonte 2026-12-19 (Gouffre) : tirées seulement si Settings.Features.pit est vrai.
	{ id = "breakBlocks", event = "pitBlocks", base = 60, feature = "pit", weight = 35 },
	{ id = "restoreGangues", event = "gangueRestored", base = 4, feature = "pit", weight = 30 },
	{ id = "deepBlocks", event = "pitDeepBlocks", base = 15, feature = "pit", weight = 25 },
	{ id = "playTime", event = "playMinutes", base = 20, weight = 25 }, -- longue quête passive : 1 minute par minute connectée, MÊME si le joueur est immobile (choix assumé : seule cette quête peut se faire sans jouer)
} :: { Quest }

-- Du plus bas au plus haut Rebirth. Les récompenses montent avec le Rebirth (en minutes de revenu, donc elles suivent le revenu) et les objectifs aussi.
Quests.Bands = {
	{ minRebirths = 0, targetMult = 1, coinMinutes = 3, fragments = 0 },
	{ minRebirths = 3, targetMult = 1.3, coinMinutes = 5, fragments = 5 },
	{ minRebirths = 6, targetMult = 1.6, coinMinutes = 8, fragments = 10 },
	{ minRebirths = 10, targetMult = 2, coinMinutes = 12, fragments = 20 },
	{ minRebirths = 15, targetMult = 2.5, coinMinutes = 18, fragments = 30 },
} :: { Band }

assert(Quests.Bands[1].minRebirths == 0, "Quests: le premier palier doit couvrir le Rebirth 0")
assert(#Quests.Pool >= Quests.perDay, "Quests: le pool doit contenir au moins perDay quêtes")

return Quests
