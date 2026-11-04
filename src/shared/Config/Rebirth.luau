--!strict

-- Exigences de relique du Rebirth : DONNÉES seulement. Une ligne = un Rebirth à gagner : `Levels[n]` est ce qu'il faut posséder pour passer du niveau n-1 au niveau n.
-- Les reliques demandées sont PRÉCISES (identifiants de Config/Relics), jamais consommées et PROTÉGÉES du reset (même sous Légendaire). Elles doivent être dans une vitrine ou un coffre
-- (pas portées par un voleur ni visées). Ajouter un Rebirth ou une Aile = ajouter des lignes ; un niveau SANS ligne n'est pas encore jouable (« bientôt »).
--
-- Rythme (idée de l'utilisateur, 2026-11-04) : par palier de rareté t : [t], [t, t], [t+1], [t, t+1], [t+1, t+1] ; puis on recommence plus haut.
-- Niveaux 20+ : « bien durs » : plusieurs reliques Mythique/Divine/Secrète dont une partie doit porter une MUTATION (`mutated`).
-- Niveau 10 = porte de l'Aile suivante : il faut en plus un SET COMPLET (8 reliques différentes) de l'Aile précédente (`wingSet`).
-- Tout est PROVISOIRE, à régler avec les mesures de la bêta. Seule l'Égypte existe : les niveaux au-delà de la dernière ligne arriveront avec les prochaines Ailes.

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
	bonusRelic: BonusRelic?, -- relique spéciale offerte en gagnant CE Rebirth
	coins: number, -- pièces à posséder pour ce Rebirth (seuil = revenu moyen visé x durée visée ; voir docs/REBIRTHS.md)
	relics: { string }, -- reliques précises à posséder (identifiants d'items, tous différents)
	mutated: number?, -- parmi elles, combien doivent porter une mutation (n'importe laquelle)
	wingSet: WingSet?, -- set d'une Aile à posséder en plus
}

local Rebirth = {}

Rebirth.Levels = {
	-- 1 à 5 : Rare, puis Épique
	{ coins = 1000000, relics = { "egypt_book_dead" } },
	{ coins = 1800000, relics = { "egypt_book_dead", "egypt_rosetta" } },
	{ coins = 3200000, relics = { "egypt_was" } },
	{ coins = 5400000, relics = { "egypt_anubis_statue", "egypt_crook_flail" } },
	{ coins = 9000000, relics = { "egypt_was", "egypt_pectoral" } },
	-- 6 à 9 : Légendaire, puis Mythique
	{ coins = 15000000, relics = { "egypt_mask_tut" } },
	{ coins = 25000000, relics = { "egypt_crook_flail", "egypt_sarcophagus" } },
	{ coins = 40000000, relics = { "egypt_mask_tut", "egypt_sarcophagus" } },
	{ coins = 65000000, relics = { "egypt_pschent" } },
	-- 10 : porte de l'Aile suivante (set complet de l'Égypte)
	{ coins = 100000000, relics = { "egypt_nefertiti", "egypt_pschent" }, wingSet = { wing = "Egypt", count = 8 } },
	-- 11 à 19 : Mythique, Divine, Secrète
	{ coins = 140000000, relics = { "egypt_pschent", "egypt_barque" } },
	{ coins = 190000000, relics = { "egypt_eye_ra" } },
	{ coins = 260000000, relics = { "egypt_barque", "egypt_eye_ra" } },
	{ coins = 350000000, relics = { "egypt_barque", "egypt_feather_maat" } },
	{ coins = 460000000, relics = { "egypt_eye_ra", "egypt_feather_maat" } },
	{ coins = 620000000, relics = { "egypt_book_thoth" } },
	{ coins = 820000000, relics = { "egypt_eye_ra", "egypt_book_thoth" } },
	{ coins = 1100000000, relics = { "egypt_pschent", "egypt_barque", "egypt_book_thoth" } },
	{ coins = 1400000000, relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" } },
	-- 20 à 30 : DUR : reliques rares ET mutations
	{ coins = 1900000000, relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 1 },
	{
		coins = 2300000000,
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 1,
	},
	{
		coins = 2800000000,
		relics = { "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra" },
		mutated = 2,
	},
	{ coins = 3300000000, relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 2 },
	{
		coins = 4000000000,
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 2,
	},
	{
		coins = 4800000000,
		relics = { "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 3,
	},
	{ coins = 5700000000, relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 3 },
	{
		coins = 6900000000,
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 3,
	},
	{
		coins = 8200000000,
		relics = { "egypt_sarcophagus", "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra" },
		mutated = 4,
	},
	{
		coins = 9800000000,
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" },
		mutated = 4,
	},
	{
		coins = 12000000000,
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" },
		mutated = 5,
		bonusRelic = { item = "special_curator", mutationWing = "Egypt", mutationLuck = 8 },
	},
} :: { Level }

return Rebirth
