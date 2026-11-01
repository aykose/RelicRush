--!strict

-- Caisses de reliques et récompenses des Fouilles. Données seulement : une caisse = une ligne (ajouter une Aile = ajouter une caisse). Une caisse ne contient
-- QUE des reliques de son Aile. Les chances (en %, somme 100) sont toutes AFFICHÉES au joueur avant l'ouverture. Valeurs PROVISOIRES, à régler avec
-- l'équilibrage (revenu moyen par relique, cf. CrateRules.expectedIncome). Les Fragments ne se vendent JAMAIS contre des Robux.

export type PityRule = {
	everyN: number, -- au bout de N caisses sans résultat de cette qualité, la suivante est GARANTIE d'en être une
	minRarityOrder: number, -- ordre de rareté minimal garanti (Rare = 3, Divine = 7)
}

export type Crate = {
	id: string,
	wing: string,
	nameKey: string,
	priceFragments: number,
	weights: { [string]: number }, -- rareté -> chance en % (somme 100)
	pity: { PityRule },
}

local Crates = {}

Crates.List = {
	{
		id = "egypt",
		wing = "Egypt",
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
