--!strict

-- Données des systèmes sociaux de la refonte (2026-12-19) : Nuit des Voleurs, Échange et marché, parrainage, Clubs.
-- Aucune logique ici (voir HeistRules, TradeRules, ReferralRules, ClubRules). Valeurs PROVISOIRES.

local DailyReward = require(game:GetService("ReplicatedStorage").Shared.Config.DailyReward)

local Social2 = {}

-- Nuit des Voleurs (refonte, section 7) : le vol n'est permis que pendant cette fenêtre. Calée sur l'heure UTC, donc la même sur TOUS les serveurs
-- (on peut l'annoncer : « Nuit des Voleurs à chaque heure pile + 30 min »).
Social2.Heist = {
	periodSeconds = 3600, -- une Nuit par heure
	offsetSeconds = 1800, -- elle commence à hh:30 UTC
	durationSeconds = 240, -- 4 minutes
	warnSeconds = 60, -- annonce 1 minute avant
	bountyIncomeSeconds = 30, -- prime au défenseur qui attrape un voleur au filet : 30 s de son revenu
	bountyMin = 100,
}

-- Échange direct et marché (refonte, section 9).
Social2.Trade = {
	-- Reliques contre reliques, SANS pièces (choix du propriétaire, 2026-12-29 : avec des pièces on contournerait la taxe et les prix du Marché).
	maxRelicsPerSide = 30, -- plusieurs contre une ; plafond technique, jamais atteint en vrai (choix du propriétaire)
	inviteSeconds = 30, -- une invitation sans réponse disparaît
	range = 9, -- studs : le bouton « Échanger » apparaît près de l'autre joueur
	rangeTolerance = 9, -- marge côté serveur (ping, les deux joueurs bougent)
	pitMargin = 8, -- studs autour du Gouffre où le bouton ne se montre pas (il gênerait pour creuser)
	confirmDelaySeconds = 5, -- après un changement de l'offre, les deux doivent attendre avant de confirmer
	minPlayTimeSeconds = 600, -- 10 min de jeu cumulées pour échanger (anti-comptes jetables ; 30 avant le 2027-01-01)
	requestCooldownSeconds = 10,
	historySize = 20,
}

Social2.Market = {
	minPriceFactor = 0.5, -- prix encadré : entre 50 % et 300 % de la valeur de référence (prix de base x mutation)
	maxPriceFactor = 3,
	taxRate = 0.1, -- 10 % de taxe : puits de pièces
	listingSeconds = 86400, -- une annonce expire après 24 h et revient au vendeur
	maxListingsPerPlayer = 5,
	minPlayTimeSeconds = 1800,
}

-- Parrainage (refonte, section 8).
Social2.Referral = {
	minSessionSeconds = 300, -- l'ami invité doit jouer 5 minutes pour que les deux soient récompensés
	maxRewardsPerDay = 5, -- par parrain
	rewardRarity = "Rare", -- Gangue de l'amitié : rareté garantie
	newPlayerMaxPlayTime = 600, -- l'invité doit être nouveau (moins de 10 min de jeu avant cette session)
}

-- Clubs (choix du propriétaire, 2027-01-01 : nom libre, le chef ouvre ou ferme son Club, 2 500 pièces, trois coffres par semaine).
Social2.Clubs = {
	maxMembers = 30,
	nameMin = 3,
	nameMax = 16,
	tagLength = 3, -- tag affiché au-dessus de la tête, ex. [RLC]
	createPrice = 2_500, -- pièces
	-- Coffres de la semaine : blocs cassés ENSEMBLE, du lundi au dimanche (UTC). Petits nombres : deux ou trois joueurs ouvrent le premier.
	Tiers = {
		{ blocks = 300, parts = { { kind = "fragments", count = 25 } } },
		{ blocks = 1_500, parts = { { kind = "crate", count = 1 } } },
		{ blocks = 5_000, parts = { { kind = "crate", count = 2 }, { kind = "fragments", count = 50 } } },
	} :: { { blocks: number, parts: { DailyReward.Part } } },
	minOwnBlocks = 30, -- blocs cassés soi-même dans la semaine pour avoir droit aux coffres
	nearbyLuckBonus = 0.05, -- +5 % de chance si un autre membre creuse dans le même Gouffre
	friendNearbyLuckBonus = 0.1, -- +10 % de chance si un AMI creuse à moins de friendNearbyRadius studs
	friendNearbyRadius = 30,
}

return Social2
