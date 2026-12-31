--!strict

-- Gangue de nuit (2026-12-31) : une raison de revenir demain. Le joueur la pose sur son socle, dans son musée ; elle s'ouvre `hours` heures plus tard,
-- même s'il est parti. Gratuite, une à la fois. Règles dans shared/NightRules, serveur NightService, affichage NightView. Valeurs PROVISOIRES.

local Night = {}

Night.hours = 10 -- posée le soir, prête le lendemain matin

Night.firstRarity = "Epic" -- la toute première : promise sur la carte « À demain », donc garantie

-- Les suivantes : tirage du serveur À L'OUVERTURE, en pourcentage (somme 100).
Night.Odds = {
	{ rarity = "Rare", chance = 70 },
	{ rarity = "Epic", chance = 26 },
	{ rarity = "Legendary", chance = 4 },
} :: { { rarity: string, chance: number } }

-- Place du socle dans le repère du sol du musée (x à droite, z vers le fond) : près de l'entrée, à droite en sortant.
Night.stand = Vector3.new(17, 0, -25)

return Night
