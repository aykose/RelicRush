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
	event: string?, -- nil = permanente ; sinon n'apparaît que pendant cet événement annuel (dates : config des événements)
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
	{
		id = "Frozen",
		order = 5,
		nameKey = "mutation.frozen",
		chance = 3,
		multiplier = 4,
		color = Color3.fromRGB(150, 220, 255),
		event = "Winter",
	},
	{
		id = "Pumpkin",
		order = 6,
		nameKey = "mutation.pumpkin",
		chance = 3,
		multiplier = 4,
		color = Color3.fromRGB(255, 130, 30),
		event = "Halloween",
	},
} :: { Mutation }

return Mutations
