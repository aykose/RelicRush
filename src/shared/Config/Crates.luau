--!strict

-- Caisses de reliques et récompenses des Fouilles. Données seulement : une caisse = une ligne. Une caisse d'AILE (ex. l'Égypte) ne contient QUE des reliques de son
-- Aile ; la caisse UNIVERSELLE (wing = Crates.AnyWing) contient des reliques de TOUTES les ailes. Les chances (en %, somme 100) sont toutes AFFICHÉES au joueur avant l'ouverture. Valeurs PROVISOIRES, à régler avec
-- l'équilibrage (revenu moyen par relique, cf. CrateRules.expectedIncome). Les Fragments ne se vendent JAMAIS contre des Robux.

export type PityRule = {
	everyN: number, -- au bout de N caisses sans résultat de cette qualité, la suivante est GARANTIE d'en être une
	minRarityOrder: number, -- ordre de rareté minimal garanti (Rare = 3, Divine = 7)
}

export type Crate = {
	id: string,
	wing: string, -- une Aile, ou Crates.AnyWing pour toutes les ailes
	theme: string, -- "egypt" (écrans du thème égyptien) ou "base" (thème de base) : sert à la roulette d'ouverture
	nameKey: string,
	priceFragments: number,
	weights: { [string]: number }, -- rareté -> chance en % (somme 100)
	pity: { PityRule },
}

local Crates = {}

Crates.AnyWing = "*"

Crates.List = {
	{
		id = "egypt",
		wing = "Egypt",
		theme = "egypt",
		nameKey = "crate.egypt",
		priceFragments = 120,
		weights = {
			Common = 52,
			Uncommon = 25,
			Rare = 12.5,
			Epic = 6,
			Legendary = 3,
			Mythic = 1.2,
			Divine = 0.25,
			Secret = 0.05,
		},
		pity = {
			{ everyN = 10, minRarityOrder = 3 }, -- une Rare ou mieux au plus tard toutes les 10 caisses
			{ everyN = 500, minRarityOrder = 7 }, -- une Divine ou mieux au plus tard toutes les 500 caisses (mesuré : à 100 ou 200 la pitié multipliait les Divines)
		},
	},
	-- Caisse UNIVERSELLE (décision de l'utilisateur, conseil du 2026-11-02 : option C) : des reliques de TOUTES les ailes, cotes INTERMÉDIAIRES entre le tapis et l'Égypte (revenu moyen
	-- ~132 /s contre 101 pour le tapis et 147 pour l'Égypte), même prix que l'Égypte : à prix égal elle rapporte un peu moins, mais elle donne accès à toutes les ailes (collection) et gagnera
	-- en valeur à mesure que les ailes arrivent. Aujourd'hui seule l'Égypte existe : elle ne contient donc que des reliques égyptiennes tant qu'une 2e Aile n'est pas ajoutée.
	{
		id = "universal",
		wing = Crates.AnyWing,
		theme = "base",
		nameKey = "crate.universal",
		priceFragments = 120,
		weights = {
			Common = 53.05,
			Uncommon = 25,
			Rare = 12.3,
			Epic = 5.7,
			Legendary = 2.7,
			Mythic = 1,
			Divine = 0.2,
			Secret = 0.05,
		},
		pity = {
			{ everyN = 10, minRarityOrder = 3 },
			{ everyN = 500, minRarityOrder = 7 },
		},
	},
} :: { Crate }

-- Récompenses d'une expédition (versées UNIQUEMENT à la fin validée, voir ExpeditionLobbyService.finish).
Crates.Rewards = {
	victoryFragments = 40,
	defeatFragments = 10, -- défaite ou temps écoulé : des Fragments, jamais de caisse
	victoryCrate = "egypt", -- la caisse garantie d'une victoire
	maxGuaranteedPerDay = 8, -- plafond de caisses garanties par jour (jour UTC) : freine le farm
	maxUnopenedCrates = 500, -- stock maximal de caisses non ouvertes dans le profil
	maxHistory = 20, -- dernières ouvertures gardées pour l'historique
	maxRewardLog = 30, -- derniers identifiants d'expéditions payées (idempotence)
	maxBatchOpen = 10, -- ouvertures d'un coup
}

return Crates
