--!strict

-- Pioches et sacs du Gouffre (refonte 2026-12-19, section 5). Aucune logique ici. Valeurs PROVISOIRES.
-- Les prix et la puissance sont donnés pour le Site Classique ; un Site plus profond les multiplie par son échelle (Config/Pit.Sites),
-- donc la difficulté relative ne change pas d'une Aile à l'autre. Les skins de pioche sont des cosmétiques : jamais plus puissants.

export type Pickaxe = {
	level: number,
	nameKey: string,
	power: number, -- dégâts par coup
	speed: number, -- coups par seconde au maximum (contrôlé par le serveur)
	price: number, -- pièces
}

export type Backpack = {
	level: number,
	nameKey: string,
	capacity: number, -- Gangues portées
	price: number,
}

local Tools = {}

Tools.Pickaxes = {
	{ level = 1, nameKey = "tool.pickaxe.1", power = 1, speed = 2.0, price = 0 },
	{ level = 2, nameKey = "tool.pickaxe.2", power = 2, speed = 2.2, price = 250 },
	{ level = 3, nameKey = "tool.pickaxe.3", power = 4, speed = 2.4, price = 1_000 },
	{ level = 4, nameKey = "tool.pickaxe.4", power = 7, speed = 2.6, price = 3_500 },
	{ level = 5, nameKey = "tool.pickaxe.5", power = 12, speed = 2.8, price = 9_000 },
	{ level = 6, nameKey = "tool.pickaxe.6", power = 20, speed = 3.0, price = 22_000 },
	{ level = 7, nameKey = "tool.pickaxe.7", power = 34, speed = 3.2, price = 50_000 },
	{ level = 8, nameKey = "tool.pickaxe.8", power = 58, speed = 3.4, price = 110_000 },
	{ level = 9, nameKey = "tool.pickaxe.9", power = 100, speed = 3.6, price = 240_000 },
	{ level = 10, nameKey = "tool.pickaxe.10", power = 170, speed = 3.8, price = 500_000 },
	{ level = 11, nameKey = "tool.pickaxe.11", power = 290, speed = 4.0, price = 1_000_000 },
	{ level = 12, nameKey = "tool.pickaxe.12", power = 500, speed = 4.2, price = 2_000_000 },
} :: { Pickaxe }

Tools.Backpacks = {
	{ level = 1, nameKey = "tool.backpack.1", capacity = 5, price = 0 },
	{ level = 2, nameKey = "tool.backpack.2", capacity = 8, price = 400 },
	{ level = 3, nameKey = "tool.backpack.3", capacity = 12, price = 2_500 },
	{ level = 4, nameKey = "tool.backpack.4", capacity = 18, price = 10_000 },
	{ level = 5, nameKey = "tool.backpack.5", capacity = 25, price = 40_000 },
	{ level = 6, nameKey = "tool.backpack.6", capacity = 35, price = 130_000 },
	{ level = 7, nameKey = "tool.backpack.7", capacity = 50, price = 400_000 },
} :: { Backpack }

Tools.Rules = {
	renownPowerBonus = 0.15, -- +15 % de puissance de pioche par Renommée (on remonte plus vite à chaque fois, refonte section 10)
	renownPowerMax = 0.5, -- ... plafonné à +50 % (décision du 2026-12-21 : sans plafond, x2,5 à Renommée 10 et tout cassait en un coup)
	bigBackpackPassFactor = 1.5, -- pass « Sac XL »
	hitRateTolerance = 1.25, -- le serveur accepte jusqu'à 25 % de coups en plus que la vitesse (latence, rafales réseau)
}

return Tools
