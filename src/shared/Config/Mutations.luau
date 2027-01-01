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
	wing: string?, -- Aile qui la débloque (nil = toutes les Ailes) ; "Reserved" = pas encore attribuée à une Aile
	event: string?, -- nil = permanente ; sinon n'apparaît que pendant cet événement annuel (dates : config des événements)
}

local Mutations = {}

Mutations.List = {
	-- Égypte, par ordre croissant de valeur : Sable, Dorée, Momie, Maudite (ordre voulu par l'utilisateur, valeurs PROVISOIRES).
	{
		id = "Sand",
		order = 1,
		nameKey = "mutation.sand",
		chance = 5,
		multiplier = 2,
		color = Color3.fromRGB(226, 196, 120),
		wing = "Egypt",
	},
	{
		id = "Golden",
		order = 2,
		nameKey = "mutation.golden",
		chance = 2,
		multiplier = 3,
		color = Color3.fromRGB(255, 205, 60),
		wing = "Egypt",
	},
	{
		id = "Mummy",
		order = 3,
		nameKey = "mutation.mummy",
		chance = 0.5,
		multiplier = 6,
		color = Color3.fromRGB(205, 192, 160),
		wing = "Egypt",
	},
	{
		id = "Cursed",
		order = 4,
		nameKey = "mutation.cursed",
		chance = 0.1,
		multiplier = 10,
		color = Color3.fromRGB(120, 40, 160),
		wing = "Egypt",
	},
	{
		id = "Void",
		order = 5,
		nameKey = "mutation.void",
		chance = 0.5,
		multiplier = 6,
		color = Color3.fromRGB(25, 10, 45),
		wing = "Reserved",
	},
	{
		id = "Rainbow",
		order = 6,
		nameKey = "mutation.rainbow",
		chance = 0.1,
		multiplier = 10,
		color = Color3.fromRGB(255, 255, 255),
		wing = "Reserved",
	},
	-- Aile de base (Classique), par ordre croissant de valeur (valeurs PROVISOIRES).
	{
		id = "Gilded",
		order = 11,
		nameKey = "mutation.gilded",
		chance = 5,
		multiplier = 2,
		color = Color3.fromRGB(230, 190, 80),
		wing = "Classic",
	},
	{
		id = "Marble",
		order = 12,
		nameKey = "mutation.marble",
		chance = 2,
		multiplier = 3,
		color = Color3.fromRGB(232, 232, 238),
		wing = "Classic",
	},
	{
		id = "Crackled",
		order = 13,
		nameKey = "mutation.crackled",
		chance = 0.5,
		multiplier = 6,
		color = Color3.fromRGB(150, 108, 78),
		wing = "Classic",
	},
	{
		id = "Masterpiece",
		order = 14,
		nameKey = "mutation.masterpiece",
		chance = 0.1,
		multiplier = 10,
		color = Color3.fromRGB(236, 120, 196),
		wing = "Classic",
	},
	-- Aztèque, par ordre croissant de valeur : mêmes chances et multiplicateurs que les autres Ailes.
	{
		id = "Jade",
		order = 21,
		nameKey = "mutation.jade",
		chance = 5,
		multiplier = 2,
		color = Color3.fromRGB(61, 200, 140),
		wing = "Aztec",
	},
	{
		id = "Obsidian",
		order = 22,
		nameKey = "mutation.obsidian",
		chance = 2,
		multiplier = 3,
		color = Color3.fromRGB(70, 66, 110),
		wing = "Aztec",
	},
	{
		id = "Feathered",
		order = 23,
		nameKey = "mutation.feathered",
		chance = 0.5,
		multiplier = 6,
		color = Color3.fromRGB(232, 62, 62),
		wing = "Aztec",
	},
	{
		id = "Solar",
		order = 24,
		nameKey = "mutation.solar",
		chance = 0.1,
		multiplier = 10,
		color = Color3.fromRGB(255, 176, 32),
		wing = "Aztec",
	},
	{
		id = "Frozen",
		order = 7,
		nameKey = "mutation.frozen",
		chance = 3,
		multiplier = 4,
		color = Color3.fromRGB(150, 220, 255),
		event = "Winter",
	},
	{
		id = "Pumpkin",
		order = 8,
		nameKey = "mutation.pumpkin",
		chance = 3,
		multiplier = 4,
		color = Color3.fromRGB(255, 130, 30),
		event = "Halloween",
	},
} :: { Mutation }

return Mutations
