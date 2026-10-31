--!strict

-- Données des reliques. Aucune logique ici : ajouter une relique ou une Aile = ajouter des lignes.

export type Rarity = {
	id: string,
	order: number,
	nameKey: string,
	chance: number, -- en %, la somme de toutes les raretés vaut 100
	income: number, -- pièces par seconde
	price: number, -- pièces
	color: Color3,
	announce: boolean, -- annonce serveur à l'apparition sur le tapis
}

export type Item = {
	id: string,
	wing: string,
	rarity: string,
	nameKey: string,
}

local Relics = {}

Relics.Rarities = {
	{
		id = "Common",
		order = 1,
		nameKey = "rarity.common",
		chance = 54,
		income = 2,
		price = 250,
		color = Color3.fromRGB(190, 190, 190),
		announce = false,
	},
	{
		id = "Uncommon",
		order = 2,
		nameKey = "rarity.uncommon",
		chance = 25,
		income = 8,
		price = 1_200,
		color = Color3.fromRGB(110, 200, 110),
		announce = false,
	},
	{
		id = "Rare",
		order = 3,
		nameKey = "rarity.rare",
		chance = 12,
		income = 30,
		price = 5_500,
		color = Color3.fromRGB(80, 150, 255),
		announce = false,
	},
	{
		id = "Epic",
		order = 4,
		nameKey = "rarity.epic",
		chance = 5.5,
		income = 120,
		price = 25_000,
		color = Color3.fromRGB(170, 90, 230),
		announce = false,
	},
	{
		id = "Legendary",
		order = 5,
		nameKey = "rarity.legendary",
		chance = 2.5,
		income = 500,
		price = 120_000,
		color = Color3.fromRGB(255, 170, 40),
		announce = false,
	},
	{
		id = "Mythic",
		order = 6,
		nameKey = "rarity.mythic",
		chance = 0.8,
		income = 2_500,
		price = 700_000,
		color = Color3.fromRGB(255, 70, 90),
		announce = false,
	},
	{
		id = "Divine",
		order = 7,
		nameKey = "rarity.divine",
		chance = 0.17,
		income = 15_000,
		price = 5_000_000,
		color = Color3.fromRGB(255, 240, 150),
		announce = true,
	},
	{
		id = "Secret",
		order = 8,
		nameKey = "rarity.secret",
		chance = 0.03,
		income = 100_000,
		price = 40_000_000,
		color = Color3.fromRGB(20, 20, 30),
		announce = true,
	},
} :: { Rarity }

-- Une relique de test par rareté pour l'Aile 1 (8 = un set de Codex). Les vrais noms viendront avec le design.
Relics.Items = {
	{ id = "w1_common", wing = "Wing1", rarity = "Common", nameKey = "relic.w1_common" },
	{ id = "w1_uncommon", wing = "Wing1", rarity = "Uncommon", nameKey = "relic.w1_uncommon" },
	{ id = "w1_rare", wing = "Wing1", rarity = "Rare", nameKey = "relic.w1_rare" },
	{ id = "w1_epic", wing = "Wing1", rarity = "Epic", nameKey = "relic.w1_epic" },
	{ id = "w1_legendary", wing = "Wing1", rarity = "Legendary", nameKey = "relic.w1_legendary" },
	{ id = "w1_mythic", wing = "Wing1", rarity = "Mythic", nameKey = "relic.w1_mythic" },
	{ id = "w1_divine", wing = "Wing1", rarity = "Divine", nameKey = "relic.w1_divine" },
	{ id = "w1_secret", wing = "Wing1", rarity = "Secret", nameKey = "relic.w1_secret" },
} :: { Item }

return Relics
