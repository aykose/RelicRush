--!strict

-- Caisses de reliques et récompenses des Fouilles. Données seulement : une caisse = une ligne. Une caisse d'AILE (wing = "Egypt"…) ne contient QUE des reliques de son Aile ;
-- une caisse à wing = Crates.AnyWing contient des reliques de TOUTES les ailes. Les chances (en %, somme 100) sont toutes AFFICHÉES au joueur avant l'ouverture. Valeurs PROVISOIRES, à régler avec
-- l'équilibrage (revenu moyen par relique, cf. CrateRules.expectedIncome). Les Fragments ne se vendent JAMAIS contre des Robux.

export type PityRule = {
	everyN: number, -- au bout de N caisses sans résultat de cette qualité, la suivante est GARANTIE d'en être une
	minRarityOrder: number, -- ordre de rareté minimal garanti (Rare = 3, Divine = 7)
}

export type Crate = {
	id: string,
	wing: string, -- une Aile, ou Crates.AnyWing pour toutes les ailes
	theme: string, -- "egypt" (thème égyptien) ou "base" (thème du musée) : sert à la roulette d'ouverture
	nameKey: string,
	priceFragments: number,
	weights: { [string]: number }, -- rareté -> chance en % (somme 100)
	pity: { PityRule },
}

local Crates = {}

Crates.AnyWing = "*"

Crates.List = {
	-- La caisse BASIQUE (décision de l'utilisateur, 2026-11-02 : une seule caisse pour l'instant, la caisse d'Égypte est retirée) : des reliques de TOUTES les ailes, achetée en
	-- Fragments (jamais contre des Robux), garantie à chaque victoire. Cotes à léger boost par rapport au tapis (revenu moyen ~132 /s contre 101 pour le tapis). Aujourd'hui seule
	-- l'Égypte existe : elle ne contient donc que des reliques égyptiennes tant qu'une 2e Aile n'est pas ajoutée. Une caisse d'Aile (wing = "Egypt"…) ou une caisse payante
	-- viendront plus tard : une ligne de plus dans cette liste.
	{
		id = "basic",
		wing = Crates.AnyWing,
		theme = "base",
		nameKey = "crate.basic",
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
			{ everyN = 10, minRarityOrder = 3 }, -- une Rare ou mieux au plus tard toutes les 10 caisses
			{ everyN = 150, minRarityOrder = 7 }, -- une Divine ou mieux au plus tard toutes les 150 caisses (audit 2026-11-05 : 500 laissait des joueurs bloqués ; à re-mesurer)
		},
	},
} :: { Crate }

-- Pitié CIBLÉE : après `afterCrates` caisses ouvertes sans avoir obtenu une relique exigée par le prochain Rebirth, la caisse suivante donne UNE des reliques exigées manquantes
-- (la ligne de Config/Rebirth). Remède contre le blocage du Rebirth par le hasard (le tapis est partagé et concurrentiel).
Crates.RequiredPity = {
	afterCrates = 12,
}

-- Récompenses d'une expédition (versées UNIQUEMENT à la fin validée, voir ExpeditionLobbyService.finish).
Crates.Rewards = {
	victoryFragments = 40,
	defeatFragments = 10, -- défaite ou temps écoulé : des Fragments, jamais de caisse
	victoryCrate = "basic", -- la caisse garantie d'une victoire
	maxGuaranteedPerDay = 12, -- plafond de caisses garanties par jour (jour UTC) : freine le farm
	maxUnopenedCrates = 500, -- stock maximal de caisses non ouvertes dans le profil
	maxHistory = 20, -- dernières ouvertures gardées pour l'historique
	maxRewardLog = 30, -- derniers identifiants d'expéditions payées (idempotence)
	maxBatchOpen = 10, -- ouvertures d'un coup
}

return Crates
