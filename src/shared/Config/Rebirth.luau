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

export type Level = {
	relics: { string }, -- reliques précises à posséder (identifiants d'items, tous différents)
	mutated: number?, -- parmi elles, combien doivent porter une mutation (n'importe laquelle)
	wingSet: WingSet?, -- set d'une Aile à posséder en plus
}

local Rebirth = {}

Rebirth.Levels = {
	-- 1 à 5 : Rare, puis Épique
	{ relics = { "egypt_book_dead" } },
	{ relics = { "egypt_book_dead", "egypt_rosetta" } },
	{ relics = { "egypt_was" } },
	{ relics = { "egypt_anubis_statue", "egypt_crook_flail" } },
	{ relics = { "egypt_was", "egypt_pectoral" } },
	-- 6 à 9 : Légendaire, puis Mythique
	{ relics = { "egypt_mask_tut" } },
	{ relics = { "egypt_crook_flail", "egypt_sarcophagus" } },
	{ relics = { "egypt_mask_tut", "egypt_sarcophagus" } },
	{ relics = { "egypt_pschent" } },
	-- 10 : porte de l'Aile suivante (set complet de l'Égypte)
	{ relics = { "egypt_nefertiti", "egypt_pschent" }, wingSet = { wing = "Egypt", count = 8 } },
	-- 11 à 19 : Mythique, Divine, Secrète
	{ relics = { "egypt_pschent", "egypt_barque" } },
	{ relics = { "egypt_eye_ra" } },
	{ relics = { "egypt_barque", "egypt_eye_ra" } },
	{ relics = { "egypt_barque", "egypt_feather_maat" } },
	{ relics = { "egypt_eye_ra", "egypt_feather_maat" } },
	{ relics = { "egypt_book_thoth" } },
	{ relics = { "egypt_eye_ra", "egypt_book_thoth" } },
	{ relics = { "egypt_pschent", "egypt_barque", "egypt_book_thoth" } },
	{ relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" } },
	-- 20 à 30 : DUR : reliques rares ET mutations
	{ relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 1 },
	{ relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" }, mutated = 1 },
	{ relics = { "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra" }, mutated = 2 },
	{ relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 2 },
	{ relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" }, mutated = 2 },
	{
		relics = { "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" },
		mutated = 3,
	},
	{ relics = { "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" }, mutated = 3 },
	{ relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat" }, mutated = 3 },
	{
		relics = { "egypt_sarcophagus", "egypt_nefertiti", "egypt_pschent", "egypt_barque", "egypt_eye_ra" },
		mutated = 4,
	},
	{
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" },
		mutated = 4,
	},
	{
		relics = { "egypt_pschent", "egypt_barque", "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth" },
		mutated = 5,
	},
} :: { Level }

return Rebirth
