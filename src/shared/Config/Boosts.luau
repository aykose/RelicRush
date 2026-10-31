--!strict

-- Règles des boosts de chance. Aucune logique ici : le calcul sera fait par RelicFactory.
-- Trois types : un sur la rareté, un sur les mutations, un global qui compte pour les deux.
-- Les sources (potions, météorites, VIP...) déclarent leur type dans leurs propres configs.

export type BoostType = {
	id: string,
	nameKey: string,
	affectsRarity: boolean,
	affectsMutation: boolean,
}

local Boosts = {}

Boosts.Types = {
	{ id = "RarityLuck", nameKey = "boost.rarity", affectsRarity = true, affectsMutation = false },
	{ id = "MutationLuck", nameKey = "boost.mutation", affectsRarity = false, affectsMutation = true },
	{ id = "GlobalLuck", nameKey = "boost.global", affectsRarity = true, affectsMutation = true },
} :: { BoostType }

Boosts.Rules = {
	-- Les sources s'additionnent : total = 1 + somme des (multiplicateur - 1). Meteorites x2 + potion x2 = x3, pas x4.
	stacking = "additive",
	-- Plafond du multiplicateur total, par catégorie (rareté / mutation). À équilibrer à l'étape 5.
	maxMultiplier = 5,
	-- Le boost de rareté ne multiplie que les raretés à partir de cet ordre (3 = Rare et au-dessus).
	-- Il évite de gonfler Peu commune, qui représente déjà 25 % des tirages.
	rarityMinOrder = 3,
}

return Boosts
