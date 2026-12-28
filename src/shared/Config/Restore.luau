--!strict

-- Atelier de restauration du musée (refonte 2026-12-19, section 5). Aucune logique ici. Valeurs PROVISOIRES.
-- La rareté d'une Gangue est tirée À LA DÉCOUVERTE par le serveur : restaurer ne fait que la RÉVÉLER (quitter ne change rien).

local Restore = {}

-- Durée de base selon la taille visible de la Gangue (Config/Pit.GangueSizeByRarity).
Restore.Durations = {
	small = 3,
	medium = 25,
	large = 120,
	huge = 480,
} :: { [string]: number }

-- Tables de restauration : la première est offerte, les suivantes s'achètent (prix en pièces, échelle du Site comprise ailleurs).
Restore.Tables = {
	startCount = 1,
	maxCount = 4,
	prices = { 3_000, 40_000, 400_000 }, -- 2e, 3e et 4e table
}

-- Améliorations de vitesse (multiplicateur de vitesse, prix du niveau).
Restore.SpeedLevels = {
	{ factor = 1, price = 0 },
	{ factor = 1.25, price = 8_000 },
	{ factor = 1.5, price = 100_000 },
	{ factor = 2, price = 800_000 },
} :: { { factor: number, price: number } }

Restore.Rules = {
	passSpeedFactor = 2, -- pass « Restauration ×2 »
	tutorialSeconds = 3, -- la toute première Gangue (tutoriel) se restaure en 3 s quelle que soit sa taille
	-- Produit « Restauration instantanée » : prix en Robux selon le temps RESTANT (paliers), jamais plus cher que le plafond.
	instantTiers = {
		{ upTo = 30, robux = 5 },
		{ upTo = 120, robux = 15 },
		{ upTo = 300, robux = 29 },
		{ upTo = 900, robux = 49 },
	} :: { { upTo: number, robux: number } },
	instantMaxRobux = 99,
}

return Restore
