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
	wing: string, -- une Aile, Crates.AnyWing pour toutes les ailes débloquées, ou Crates.ChooseWing : le JOUEUR choisit l'Aile à l'ouverture (parmi celles qu'il a débloquées)
	theme: string, -- "egypt" (thème égyptien) ou "base" (thème du musée) : sert à la roulette d'ouverture
	nameKey: string,
	priceFragments: number,
	buyable: boolean?, -- false = jamais en vente contre des Fragments (récompense seulement) ; absent = en vente
	weights: { [string]: number }, -- rareté -> chance en % (somme 100)
	pity: { PityRule },
}

local Crates = {}

Crates.AnyWing = "*"
Crates.ChooseWing = "?" -- caisse « Aile au choix » : l'Aile est donnée par le joueur à l'ouverture (CrateOpen), validée par le serveur (Aile activée ET débloquée)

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
		priceFragments = 100, -- 120 avant le 2026-12-22 (« un peu moins cher », retour du propriétaire après avoir joué)
		weights = {
			Common = 53.16,
			Uncommon = 25,
			Rare = 12.3,
			Epic = 5.7,
			Legendary = 2.7,
			Mythic = 0.9,
			Divine = 0.2,
			Secret = 0.04,
		},
		pity = {
			{ everyN = 10, minRarityOrder = 3 }, -- une Rare ou mieux au plus tard toutes les 10 caisses
			{ everyN = 150, minRarityOrder = 7 }, -- une Divine ou mieux au plus tard toutes les 150 caisses (audit 2026-11-05 : 500 laissait des joueurs bloqués ; à re-mesurer)
		},
	},
	-- La caisse « AILE AU CHOIX » (2026-11-13, demande de l'utilisateur : le jour 7 de la récompense de connexion donne la caisse de base ET celle-ci) : mêmes chances et même pitié que la
	-- basique, mais le joueur CHOISIT l'Aile ciblée à l'ouverture. Jamais en vente (récompense seulement) ; `priceFragments` ne sert qu'à l'affichage de la valeur.
	{
		id = "choice",
		wing = Crates.ChooseWing,
		theme = "base",
		nameKey = "crate.choice",
		priceFragments = 240,
		buyable = false,
		weights = {
			Common = 53.16,
			Uncommon = 25,
			Rare = 12.3,
			Epic = 5.7,
			Legendary = 2.7,
			Mythic = 0.9,
			Divine = 0.2,
			Secret = 0.04,
		},
		pity = {
			{ everyN = 10, minRarityOrder = 3 },
			{ everyN = 150, minRarityOrder = 7 },
		},
	},
} :: { Crate }

-- Pitié CIBLÉE : après `afterCrates` caisses ouvertes sans avoir obtenu une relique exigée par le prochain Rebirth, la caisse suivante donne UNE des reliques exigées manquantes
-- (la ligne de Config/Rebirth). Remède contre le blocage du Rebirth par le hasard (le tapis est partagé et concurrentiel).
Crates.RequiredPity = {
	afterCrates = 12, -- relique exigée de rareté inférieure à `highOrder`
	highOrder = 7, -- Divine (7) et Secrète (8)
	highAfterCrates = 40, -- relique exigée Divine ou Secrète : 12 caisses la rendaient presque gratuite (125 caisses au hasard, 4 000 pour une Secrète précise)
}

-- Récompenses d'une expédition (versées UNIQUEMENT à la fin validée, voir ExpeditionLobbyService.finish).
Crates.Rewards = {
	victoryFragments = 40, -- au Rebirth 0 ; + fragmentsPerRebirth par niveau (les Fouilles gardent leur intérêt quand le tapis rapporte beaucoup plus)
	fragmentsPerRebirth = 3,
	overCapFragments = 20, -- victoire au-delà du plafond de caisses garanties du jour : plus de caisse, et seulement ceci en Fragments
	minDamageForReward = 30, -- dégâts minimaux infligés pendant l'expédition pour être payé (victoire ou défaite) : pas de récompense sans participation
	defeatFragments = 10, -- défaite ou temps écoulé : des Fragments, jamais de caisse
	victoryCrate = "basic", -- la caisse garantie d'une victoire
	maxGuaranteedPerDay = 12, -- plafond de caisses garanties par jour (jour UTC) : freine le farm
	maxUnopenedCrates = 500, -- stock maximal de caisses non ouvertes dans le profil
	maxHistory = 20, -- dernières ouvertures gardées pour l'historique
	maxRewardLog = 30, -- derniers identifiants d'expéditions payées (idempotence)
	maxBatchOpen = 10, -- ouvertures d'un coup
}

return Crates
