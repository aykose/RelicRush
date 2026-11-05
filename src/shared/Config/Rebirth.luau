--!strict

-- Exigences du Rebirth, par CHAPITRES d'Aile : DONNÉES seulement (option A du conseil : UN compteur global data.rebirths, les chapitres ne sont qu'une étiquette sur des tranches de niveaux).
-- `Levels[n]` = ce qu'il faut pour gagner le Rebirth n. Les reliques demandées ne sont JAMAIS consommées et sont PROTÉGÉES du reset. Une exigence est soit une relique PRÉCISE (`relics`),
-- soit « une relique de cette rareté ou mieux » (`rarities`, utile pour un chapitre sans Aile propre). Chapitre 1 = Classique (Aile de base), 2 = Égypte, 3 = Préhistoire (à venir).
-- Le dernier niveau d'un chapitre exige le set de 8 reliques de l'Aile (`wingSet`) et offre un titre ; le niveau 10 débloque l'Égypte, le 20 la Préhistoire (Config/Wings, requiredRebirth).
-- Le Rebirth 20 offre aussi la relique spéciale. Un niveau SANS ligne n'est pas encore jouable (« bientôt ») : ajouter une Aile = ajouter un chapitre et ses lignes.
-- Seuil de pièces (`coins`) = revenu moyen visé x durée visée du chapitre : Classique 35 min +6 min par niveau, Égypte 95 min +6 min par niveau. Tout est PROVISOIRE, à régler avec la bêta.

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
	extraMutated: number?, -- en plus : combien de reliques SUPPLÉMENTAIRES (n'importe laquelle de rareté Rare ou mieux, non déjà exigée) doivent porter une mutation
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
	{ id = "Classic", nameKey = "wing.classic", first = 1, last = 10 },
	{ id = "Egypt", nameKey = "wing.egypt", first = 11, last = 20 },
	{ id = "Prehistory", nameKey = "wing.prehistory", first = 21, last = 30 }, -- pas encore de lignes : « bientôt »
} :: { Chapter }

Rebirth.Levels = {
	-- Chapitre 1 : CLASSIQUE (Aile de base, niveaux 1 à 10). Reliques PRÉCISES de l'Aile, de Rare à Mythique ; le niveau 10 exige le set de 8.
	{ coins = 700000, relics = { "art_great_wave" } },
	{ coins = 1700000, relics = { "art_great_wave", "art_birth_venus" } },
	{ coins = 2800000, relics = { "art_pearl_girl" } },
	{ coins = 4400000, relics = { "art_liberty", "art_kiss" } },
	{ coins = 7100000, relics = { "art_pearl_girl", "art_starry_night" } },
	{ coins = 11000000, relics = { "art_thinker" } },
	{ coins = 17000000, relics = { "art_kiss", "art_venus_milo" } },
	{ coins = 27000000, relics = { "art_thinker", "art_samothrace" } },
	{ coins = 42000000, relics = { "art_david" } },
	{ coins = 64000000, relics = { "art_discobolus", "art_creation_adam" }, wingSet = { wing = "Classic", count = 8 } },
	-- Chapitre 2 : ÉGYPTE (niveaux 11 à 20). Reliques PRÉCISES de l'Aile, d'Épique à Secrète ; le dernier niveau exige le set de 8 et offre la relique spéciale.
	{ coins = 91000000, relics = { "egypt_was" } },
	{ coins = 120000000, relics = { "egypt_was", "egypt_pectoral" } },
	{ coins = 170000000, relics = { "egypt_mask_tut" } },
	{ coins = 220000000, relics = { "egypt_crook_flail", "egypt_sarcophagus" } },
	{ coins = 300000000, relics = { "egypt_mask_tut", "egypt_nefertiti" } },
	{ coins = 400000000, relics = { "egypt_pschent" } },
	{ coins = 530000000, relics = { "egypt_sarcophagus", "egypt_barque" } },
	{ coins = 710000000, relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra" }, extraMutated = 1 },
	{ coins = 940000000, relics = { "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" }, extraMutated = 1 },
	{
		coins = 1300000000,
		relics = { "egypt_book_thoth", "egypt_eye_ra", "egypt_feather_maat" },
		extraMutated = 1,
		wingSet = { wing = "Egypt", count = 8 },
		bonusRelic = { item = "special_curator", mutationWing = "Egypt", mutationLuck = 8 },
	},
} :: { Level }

return Rebirth
