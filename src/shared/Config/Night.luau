--!strict

-- Gangue de nuit (2026-12-31) : une raison de revenir demain. Le joueur la pose sur son socle, dans son musée ; elle s'ouvre `hours` heures plus tard,
-- même s'il est parti. Gratuite, une à la fois. Règles dans shared/NightRules, serveur NightService, affichage NightView. Valeurs PROVISOIRES.

local Night = {}

Night.hours = 10 -- posée le soir, prête le lendemain matin

Night.firstRarity = "Epic" -- la toute première : promise dans le message de la pose (night.placedFirst), donc garantie

-- Les suivantes : tirage du serveur À L'OUVERTURE, en pourcentage (somme 100).
Night.Odds = {
	{ rarity = "Rare", chance = 70 },
	{ rarity = "Epic", chance = 26 },
	{ rarity = "Legendary", chance = 4 },
} :: { { rarity: string, chance: number } }

-- Place du socle dans le repère du sol du musée (x à droite, z vers le fond) : près de l'entrée, à droite en sortant.
Night.stand = Vector3.new(17, 0, -25)

-- Notification Roblox « ta Gangue est prête », par langue : identifiants des textes créés dans le Creator Hub (Engagement > Notifications).
-- Vide = ni demande au joueur, ni notification.
Night.notifications = {
	en = "00865a2d-5fbc-4c41-bbb6-b71810946d69",
	fr = "6ab384cf-b9b6-1544-ad18-f52c7b834c19",
	ru = "497be454-6f24-9a4e-b0e8-ef20fa923c6c",
	pt = "370c715b-f939-ab43-afe6-ad070a21321c",
} :: { [string]: string }

return Night
