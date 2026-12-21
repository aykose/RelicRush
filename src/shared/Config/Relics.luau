--!strict

-- Données des reliques. Aucune logique ici : ajouter une relique ou une Aile = ajouter des lignes.

export type Rarity = {
	id: string,
	order: number,
	nameKey: string,
	chance: number, -- en %, la somme de toutes les raretés vaut 100
	income: number, -- pièces par seconde
	price: number, -- pièces
	color: Color3,
	announce: boolean, -- annonce serveur à l'apparition sur le tapis
}

export type Item = {
	id: string,
	wing: string,
	rarity: string,
	nameKey: string,
	obtainable: boolean?, -- false : ne tombe jamais sur le tapis ni en caisse (récompense spéciale, ex. Rebirth 30)
}

local Relics = {}

Relics.Rarities = {
	{
		id = "Common",
		order = 1,
		nameKey = "rarity.common",
		chance = 54,
		income = 2,
		price = 250,
		color = Color3.fromRGB(190, 190, 190),
		announce = false,
	},
	{
		id = "Uncommon",
		order = 2,
		nameKey = "rarity.uncommon",
		chance = 25,
		income = 8,
		price = 1_200,
		color = Color3.fromRGB(110, 200, 110),
		announce = false,
	},
	{
		id = "Rare",
		order = 3,
		nameKey = "rarity.rare",
		chance = 12,
		income = 30,
		price = 5_500,
		color = Color3.fromRGB(80, 150, 255),
		announce = false,
	},
	{
		id = "Epic",
		order = 4,
		nameKey = "rarity.epic",
		chance = 5.5,
		income = 120,
		price = 25_000,
		color = Color3.fromRGB(170, 90, 230),
		announce = false,
	},
	{
		id = "Legendary",
		order = 5,
		nameKey = "rarity.legendary",
		chance = 2.5,
		income = 500,
		price = 120_000,
		color = Color3.fromRGB(255, 170, 40),
		announce = false,
	},
	{
		id = "Mythic",
		order = 6,
		nameKey = "rarity.mythic",
		chance = 0.8,
		income = 2_500,
		price = 700_000,
		color = Color3.fromRGB(255, 70, 90),
		announce = false,
	},
	{
		id = "Divine",
		order = 7,
		nameKey = "rarity.divine",
		chance = 0.17,
		income = 15_000,
		price = 5_000_000,
		color = Color3.fromRGB(255, 240, 150),
		announce = true,
	},
	{
		id = "Secret",
		order = 8,
		nameKey = "rarity.secret",
		chance = 0.03,
		income = 100_000,
		price = 40_000_000,
		color = Color3.fromRGB(20, 20, 30),
		announce = true,
	},
} :: { Rarity }

-- Deux Ailes : la CLASSIQUE (Aile de base, 32 reliques) et l'ÉGYPTE (24 reliques en pyramide 5 / 4 / 4 / 3 / 3 / 2 / 2 / 1). La rareté fixe le revenu et le prix ; les chances de rareté
-- sont réparties à parts égales entre les reliques d'une même rareté. Ajouter une relique ou une Aile = ajouter des lignes.
Relics.Items = {
	-- Aile de base : « Classique » (art classique), 32 reliques en pyramide (7 / 6 / 5 / 4 / 4 / 3 / 2 / 1). Œuvres libres de droits (auteurs morts depuis plus de 70 ans).
	{ id = "art_palette", wing = "Classic", rarity = "Common", nameKey = "relic.art_palette" },
	{ id = "art_easel", wing = "Classic", rarity = "Common", nameKey = "relic.art_easel" },
	{ id = "art_plaster_bust", wing = "Classic", rarity = "Common", nameKey = "relic.art_plaster_bust" },
	{ id = "art_greek_mask", wing = "Classic", rarity = "Common", nameKey = "relic.art_greek_mask" },
	{ id = "art_gold_brush", wing = "Classic", rarity = "Common", nameKey = "relic.art_gold_brush" },
	{ id = "art_charcoal", wing = "Classic", rarity = "Common", nameKey = "relic.art_charcoal" },
	{ id = "art_sketchbook", wing = "Classic", rarity = "Common", nameKey = "relic.art_sketchbook" },
	{ id = "art_amphora", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_amphora" },
	{ id = "art_milkmaid", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_milkmaid" },
	{ id = "art_sunflowers", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_sunflowers" },
	{ id = "art_scream", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_scream" },
	{ id = "art_gleaners", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_gleaners" },
	{ id = "art_olympia", wing = "Classic", rarity = "Uncommon", nameKey = "relic.art_olympia" },
	{ id = "art_great_wave", wing = "Classic", rarity = "Rare", nameKey = "relic.art_great_wave" },
	{ id = "art_birth_venus", wing = "Classic", rarity = "Rare", nameKey = "relic.art_birth_venus" },
	{ id = "art_liberty", wing = "Classic", rarity = "Rare", nameKey = "relic.art_liberty" },
	{ id = "art_water_lilies", wing = "Classic", rarity = "Rare", nameKey = "relic.art_water_lilies" },
	{ id = "art_medusa_raft", wing = "Classic", rarity = "Rare", nameKey = "relic.art_medusa_raft" },
	{ id = "art_pearl_girl", wing = "Classic", rarity = "Epic", nameKey = "relic.art_pearl_girl" },
	{ id = "art_kiss", wing = "Classic", rarity = "Epic", nameKey = "relic.art_kiss" },
	{ id = "art_starry_night", wing = "Classic", rarity = "Epic", nameKey = "relic.art_starry_night" },
	{ id = "art_impression", wing = "Classic", rarity = "Epic", nameKey = "relic.art_impression" },
	{ id = "art_thinker", wing = "Classic", rarity = "Legendary", nameKey = "relic.art_thinker" },
	{ id = "art_venus_milo", wing = "Classic", rarity = "Legendary", nameKey = "relic.art_venus_milo" },
	{ id = "art_samothrace", wing = "Classic", rarity = "Legendary", nameKey = "relic.art_samothrace" },
	{ id = "art_discobolus", wing = "Classic", rarity = "Legendary", nameKey = "relic.art_discobolus" },
	{ id = "art_david", wing = "Classic", rarity = "Mythic", nameKey = "relic.art_david" },
	{ id = "art_creation_adam", wing = "Classic", rarity = "Mythic", nameKey = "relic.art_creation_adam" },
	{ id = "art_pieta", wing = "Classic", rarity = "Mythic", nameKey = "relic.art_pieta" },
	{ id = "art_last_supper", wing = "Classic", rarity = "Divine", nameKey = "relic.art_last_supper" },
	{ id = "art_vitruvian", wing = "Classic", rarity = "Divine", nameKey = "relic.art_vitruvian" },
	{ id = "art_mona_lisa", wing = "Classic", rarity = "Secret", nameKey = "relic.art_mona_lisa" },
	-- Aile 1 : l'ÉGYPTE.
	{ id = "egypt_scarab", wing = "Egypt", rarity = "Common", nameKey = "relic.egypt_scarab" },
	{ id = "egypt_ankh", wing = "Egypt", rarity = "Common", nameKey = "relic.egypt_ankh" },
	{ id = "egypt_ushabti", wing = "Egypt", rarity = "Common", nameKey = "relic.egypt_ushabti" },
	{ id = "egypt_djed", wing = "Egypt", rarity = "Common", nameKey = "relic.egypt_djed" },
	{ id = "egypt_palette", wing = "Egypt", rarity = "Common", nameKey = "relic.egypt_palette" },
	{ id = "egypt_oudjat", wing = "Egypt", rarity = "Uncommon", nameKey = "relic.egypt_oudjat" },
	{ id = "egypt_canopic", wing = "Egypt", rarity = "Uncommon", nameKey = "relic.egypt_canopic" },
	{ id = "egypt_tyet", wing = "Egypt", rarity = "Uncommon", nameKey = "relic.egypt_tyet" },
	{ id = "egypt_sistrum", wing = "Egypt", rarity = "Uncommon", nameKey = "relic.egypt_sistrum" },
	{ id = "egypt_book_dead", wing = "Egypt", rarity = "Rare", nameKey = "relic.egypt_book_dead" },
	{ id = "egypt_rosetta", wing = "Egypt", rarity = "Rare", nameKey = "relic.egypt_rosetta" },
	{ id = "egypt_anubis_statue", wing = "Egypt", rarity = "Rare", nameKey = "relic.egypt_anubis_statue" },
	{ id = "egypt_cartouche", wing = "Egypt", rarity = "Rare", nameKey = "relic.egypt_cartouche" },
	{ id = "egypt_was", wing = "Egypt", rarity = "Epic", nameKey = "relic.egypt_was" },
	{ id = "egypt_crook_flail", wing = "Egypt", rarity = "Epic", nameKey = "relic.egypt_crook_flail" },
	{ id = "egypt_pectoral", wing = "Egypt", rarity = "Epic", nameKey = "relic.egypt_pectoral" },
	{ id = "egypt_mask_tut", wing = "Egypt", rarity = "Legendary", nameKey = "relic.egypt_mask_tut" },
	{ id = "egypt_sarcophagus", wing = "Egypt", rarity = "Legendary", nameKey = "relic.egypt_sarcophagus" },
	{ id = "egypt_nefertiti", wing = "Egypt", rarity = "Legendary", nameKey = "relic.egypt_nefertiti" },
	{ id = "egypt_pschent", wing = "Egypt", rarity = "Mythic", nameKey = "relic.egypt_pschent" },
	{ id = "egypt_barque", wing = "Egypt", rarity = "Mythic", nameKey = "relic.egypt_barque" },
	{ id = "egypt_eye_ra", wing = "Egypt", rarity = "Divine", nameKey = "relic.egypt_eye_ra" },
	{ id = "egypt_feather_maat", wing = "Egypt", rarity = "Divine", nameKey = "relic.egypt_feather_maat" },
	{ id = "egypt_book_thoth", wing = "Egypt", rarity = "Secret", nameKey = "relic.egypt_book_thoth" },
	-- Récompense du Rebirth 30 (Config/Rebirth, bonusRelic) : Secrète spéciale, jamais sur le tapis ni en caisse.
	{
		id = "special_curator",
		wing = "Special",
		rarity = "Secret",
		nameKey = "relic.special_curator",
		obtainable = false,
	},
	-- Récompense de la Fouille CLASSIQUE (Digs.reward) : Épique spéciale, donnée quand l'équipe a trouvé les 3 morceaux du tableau (1 par jour et par joueur), jamais sur le tapis ni en caisse.
	{
		id = "special_painting",
		wing = "Special",
		rarity = "Epic",
		nameKey = "relic.special_painting",
		obtainable = false,
	},
	-- Récompense de la Fouille d'ÉGYPTE (Digs.reward, étape 6 de docs/PLAN_TOMBEAUX.md, choix du propriétaire le 2026-12-21) : « Le Sarcophage d'or »,
	-- Épique spéciale comme « Le Tableau ». À ne pas confondre avec egypt_sarcophagus (Légendaire du tapis et des caisses).
	{
		id = "special_sarcophagus",
		wing = "Special",
		rarity = "Epic",
		nameKey = "relic.special_sarcophagus",
		obtainable = false,
	},
} :: { Item }

return Relics
