--!strict

-- Récompense de connexion sur 7 jours : DONNÉES seulement. Décision (conseil, 2026-11-06) : option B. Récompenses variées et DÉTERMINISTES, pause sans perte quand un jour est raté
-- (on reprend au même jour, jamais de retour au jour 1), jour UTC calculé par le serveur, aucun rattrapage payant, aucune immunité au vol. Le jour 7 donne une caisse basique GRATUITE
-- (chances et pity de CrateRules, comme les caisses du Pass de Saison). Le cycle recommence après le jour 7. Les pièces valent des minutes de revenu actuel, avec un minimum pour les
-- débutants et un plafond (part du seuil du Rebirth en cours, comme les packs) : la récompense ne saute jamais un niveau de Rebirth.

export type Reward = {
	kind: string, -- "coins" (minutes de revenu), "tickets", "luck" (potion de chance de serveur), "fragments", "crate" (caisse basique)
	minutes: number?, -- coins : valeur en minutes du revenu actuel ; luck : durée de l'effet
	count: number?, -- tickets, fragments, crate : quantité
	multiplier: number?, -- luck : multiplicateur de la chance de rareté (plafonné par Config/Boosts)
}

local DailyReward = {}

DailyReward.cycleLength = 7

DailyReward.coinsFloor = 500 -- pièces minimum d'une récompense en pièces (débutants)
DailyReward.maxShareOfThreshold = 0.05 -- une récompense en pièces ne dépasse jamais cette part du seuil du Rebirth en cours (le pack Robux le plus petit en vaut bien plus)

DailyReward.maxLuckStackMinutes = 10 -- la potion gratuite n'allonge jamais l'effet au-delà de ce temps restant (11 joueurs qui réclament ne donnent pas une heure de chance gratuite)

DailyReward.Days = {
	{ kind = "coins", minutes = 5 },
	{ kind = "tickets", count = 1 },
	{ kind = "coins", minutes = 10 },
	{ kind = "luck", minutes = 5, multiplier = 2 },
	{ kind = "fragments", count = 20 },
	{ kind = "coins", minutes = 15 },
	{ kind = "crate", count = 1 },
} :: { Reward }

assert(
	#DailyReward.Days == DailyReward.cycleLength,
	"DailyReward: il faut exactement une récompense par jour du cycle"
)

return DailyReward
