--!strict

-- Exigences du Rebirth, par CHAPITRES d'Aile : DONNÉES seulement (décision de l'utilisateur + conseil, 2026-11-04 : option A = UN compteur global data.rebirths, les chapitres ne sont
-- qu'une étiquette sur des tranches de niveaux). `Levels[n]` = ce qu'il faut pour gagner le Rebirth n. Les reliques demandées ne sont JAMAIS consommées et sont PROTÉGÉES du reset.
-- Une exigence est soit une relique PRÉCISE (`relics`), soit « une relique de cette rareté ou mieux » (`rarities`, pour le chapitre Musée tant que l'Aile de base n'existe pas).
-- Le dernier niveau d'un chapitre exige le set de 8 reliques de l'Aile (`wingSet`) et offre un titre ; le Rebirth 20 offre aussi la relique spéciale. Un niveau SANS ligne n'est pas
-- encore jouable (« bientôt ») : ajouter une Aile = ajouter un chapitre et ses lignes. Seuil de pièces (`coins`) = revenu moyen visé x durée visée du chapitre :
-- Musée 35 min +6 min par niveau, Égypte 70 min +8 min par niveau (les durées repartent plus bas à chaque chapitre). Tout est PROVISOIRE, à régler avec la bêta.

export type WingSet = {
	wing: string, -- Aile dont il faut posséder le set
	count: number, -- nombre de reliques DIFFÉRENTES de cette Aile
}

export type BonusRelic = {
	item: string, -- relique offerte (identifiant d'item)
	mutationWing: string, -- Aile dont on tire la mutation
	mutationLuck: number, -- multiplicateur de la chance de mutation (au lieu de x1)
}

export type Level = {
	coins: number, -- pièces à posséder pour ce Rebirth
	relics: { string }?, -- reliques précises à posséder (identifiants d'items, tous différents)
	rarities: { string }?, -- une relique par entrée, de cette rareté OU MIEUX (identifiants de rareté)
	mutated: number?, -- parmi les reliques exigées, combien doivent porter une mutation (n'importe laquelle)
	wingSet: WingSet?, -- set d'une Aile à posséder en plus
	bonusRelic: BonusRelic?, -- relique spéciale offerte en gagnant CE Rebirth
}

export type Chapter = {
	id: string,
	nameKey: string,
	first: number, -- premier niveau de Rebirth du chapitre
	last: number, -- dernier niveau (fin de chapitre)
}

local Rebirth = {}

Rebirth.Chapters = {
	{ id = "Museum", nameKey = "chapter.museum", first = 1, last = 10 },
	{ id = "Egypt", nameKey = "wing.egypt", first = 11, last = 20 },
	{ id = "Antiquity", nameKey = "wing.antiquity", first = 21, last = 30 }, -- pas encore de lignes : « bientôt »
} :: { Chapter }

Rebirth.Levels = {
	-- Chapitre 1 : MUSÉE (niveaux 1 à 10). Exigences par RARETÉ (« une relique de cette rareté ou mieux »), en attendant l'Aile de base.
	{ coins = 1000000, rarities = { "Rare" } },
	{ coins = 1700000, rarities = { "Rare", "Rare" } },
	{ coins = 2800000, rarities = { "Epic" } },
	{ coins = 4400000, rarities = { "Rare", "Epic" } },
	{ coins = 7100000, rarities = { "Epic", "Epic" } },
	{ coins = 11000000, rarities = { "Legendary" } },
	{ coins = 17000000, rarities = { "Epic", "Legendary" } },
	{ coins = 27000000, rarities = { "Legendary", "Legendary" } },
	{ coins = 42000000, rarities = { "Mythic" } },
	{ coins = 64000000, rarities = { "Legendary", "Mythic" }, wingSet = { wing = "Egypt", count = 8 } },
	-- Chapitre 2 : ÉGYPTE (niveaux 11 à 20). Reliques PRÉCISES de l'Aile, d'Épique à Secrète ; le dernier niveau exige le set de 8 et offre la relique spéciale.
	{ coins = 67000000, relics = { "egypt_was" } },
	{ coins = 95000000, relics = { "egypt_was", "egypt_pectoral" } },
	{ coins = 130000000, relics = { "egypt_mask_tut" } },
	{ coins = 190000000, relics = { "egypt_crook_flail", "egypt_sarcophagus" } },
	{ coins = 260000000, relics = { "egypt_mask_tut", "egypt_nefertiti" } },
	{ coins = 350000000, relics = { "egypt_pschent" } },
	{ coins = 480000000, relics = { "egypt_sarcophagus", "egypt_barque" } },
	{ coins = 650000000, relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra" }, mutated = 1 },
	{ coins = 880000000, relics = { "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" }, mutated = 1 },
	{
		coins = 1200000000,
		relics = { "egypt_book_thoth", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 2,
		wingSet = { wing = "Egypt", count = 8 },
		bonusRelic = { item = "special_curator", mutationWing = "Egypt", mutationLuck = 8 },
	},
} :: { Level }

return Rebirth
