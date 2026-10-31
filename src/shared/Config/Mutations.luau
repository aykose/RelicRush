--!strict

-- Données des mutations. Indépendantes de la rareté : tirées après la rareté, une seule au maximum.
-- Aucune logique ici. Les mutations d'événement (Gelée, Citrouille) s'ajouteront comme des lignes.

export type Mutation = {
	id: string,
	order: number,
	nameKey: string,
	chance: number, -- en %, avant boosts de chance ; la somme reste sous 100 (le reste = aucune mutation)
	multiplier: number, -- multiplicateur de revenu
	color: Color3,
}

local Mutations = {}

Mutations.List = {
	{
		id = "Golden",
		order = 1,
		nameKey = "mutation.golden",
		chance = 5,
		multiplier = 2,
		color = Color3.fromRGB(255, 205, 60),
	},
	{
		id = "Cursed",
		order = 2,
		nameKey = "mutation.cursed",
		chance = 2,
		multiplier = 3,
		color = Color3.fromRGB(120, 40, 160),
	},
	{
		id = "Void",
		order = 3,
		nameKey = "mutation.void",
		chance = 0.5,
		multiplier = 6,
		color = Color3.fromRGB(25, 10, 45),
	},
	{
		id = "Rainbow",
		order = 4,
		nameKey = "mutation.rainbow",
		chance = 0.1,
		multiplier = 10,
		color = Color3.fromRGB(255, 255, 255),
	},
} :: { Mutation }

return Mutations
