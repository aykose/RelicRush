--!strict

-- Récompense de connexion sur 7 jours : DONNÉES seulement. Décision (conseil, 2026-11-06) : option B. Récompenses variées et DÉTERMINISTES, pause sans perte quand un jour est raté
-- (on reprend au même jour, jamais de retour au jour 1), jour UTC calculé par le serveur, aucun rattrapage payant, aucune immunité au vol. Le cycle recommence après le jour 7.
-- Refonte du 2026-11-13 (conseil, choix de l'utilisateur) : le JOUR 2 et le JOUR 7 portent les deux plus grosses récompenses du cycle, et un jour peut contenir PLUSIEURS éléments (`parts`).
--   * J2 = 1 caisse basique + 25 Fragments (le ticket de fouille d'avant est devenu des Fragments le 2026-12-21, tickets supprimés) (« les gens aiment gamble » : la caisse tire au sort, chances et pitié de CrateRules, comme les caisses du Pass de Saison) ;
--   * J7 = 2 caisses : la caisse BASIQUE (toutes les reliques des Ailes débloquées) + la caisse « AILE AU CHOIX » (le joueur choisit l'Aile à cibler à l'ouverture). Une relique précise offerte
--     à date fixe avait été étudiée puis REJETÉE par l'utilisateur (« un système qui atteint facilement sa limite ») : seules des caisses sont données.
-- Les autres jours restent modestes (une seule récompense, jamais de caisse). Les pièces valent des minutes de revenu actuel, avec un minimum pour les débutants et un plafond (part du seuil
-- du Rebirth en cours, comme les packs) : la récompense ne saute jamais un niveau de Rebirth. La réclamation est ATOMIQUE : tout est vérifié avant de verser quoi que ce soit.

export type Part = {
	kind: string, -- "coins" (minutes de revenu), "luck" (potion de chance de serveur), "fragments", "crate" (caisse : `crateId`, "basic" par défaut)
	crateId: string?, -- crate : identifiant dans Config/Crates ("basic" ou "choice")
	minutes: number?, -- coins : valeur en minutes du revenu actuel ; luck : durée de l'effet
	count: number?, -- fragments, crate : quantité
	multiplier: number?, -- luck : multiplicateur de la chance de rareté (plafonné par Config/Boosts)
}

export type Reward = {
	parts: { Part }, -- un ou plusieurs éléments versés ensemble (tout ou rien)
}

local DailyReward = {}

DailyReward.cycleLength = 7

-- BON RETOUR (2026-11-15, demande de l'utilisateur, valeurs par défaut validées) : un joueur absent depuis au moins `minMissedDays` jours entiers voit ses `claims` PROCHAINES récompenses
-- quotidiennes multipliées par `multiplier` (pièces, Fragments, durée de la potion ; les CAISSES restent inchangées : elles tirent au sort et le stock est limité). Les plafonds
-- habituels s'appliquent toujours (part du seuil du Rebirth pour les pièces, empilement de la potion). Le boost ne se redéclenche pas avant `cooldownDays` jours.
-- Rien ne se gagne en s'absentant exprès : les jours ratés ne se rattrapent pas (3 jours ratés puis 3 récompenses x2 valent 6 récompenses normales). Jamais de Robux, jamais de vol.
DailyReward.Comeback = {
	minMissedDays = 3,
	claims = 3,
	multiplier = 2,
	cooldownDays = 14,
}

-- Jours mis en valeur dans la fenêtre (fond à part, pour qu'ils ressortent) : ceux qui donnent une caisse.
DailyReward.highlightDays = { [2] = true, [7] = true } :: { [number]: boolean }

DailyReward.coinsFloor = 500 -- pièces minimum d'une récompense en pièces (débutants)
DailyReward.maxShareOfThreshold = 0.05 -- une récompense en pièces ne dépasse jamais cette part du seuil du Rebirth en cours (le pack Robux le plus petit en vaut bien plus)

DailyReward.maxLuckStackMinutes = 10 -- la potion gratuite n'allonge jamais l'effet au-delà de ce temps restant (11 joueurs qui réclament ne donnent pas une heure de chance gratuite)

DailyReward.Days = {
	{ parts = { { kind = "coins", minutes = 5 } } },
	{ parts = { { kind = "crate", count = 1 }, { kind = "fragments", count = 25 } } },
	{ parts = { { kind = "coins", minutes = 10 } } },
	{ parts = { { kind = "luck", minutes = 5, multiplier = 2 } } },
	{ parts = { { kind = "fragments", count = 30 } } },
	{ parts = { { kind = "coins", minutes = 15 } } },
	{ parts = { { kind = "crate", crateId = "basic", count = 1 }, { kind = "crate", crateId = "choice", count = 1 } } },
} :: { Reward }

assert(
	#DailyReward.Days == DailyReward.cycleLength,
	"DailyReward: il faut exactement une récompense par jour du cycle"
)

-- Au plus UN élément qui peut être refusé (pièces ou Fragments) par jour : la réclamation verse celui-là d'abord, puis le reste (qui a été vérifié avant) ; deux éléments refusables
-- obligeraient à défaire un versement en cas d'échec du second.
for day, reward in DailyReward.Days do
	assert(#reward.parts >= 1, "DailyReward: le jour " .. day .. " est vide")
	local fallible = 0
	for _, part in reward.parts do
		if part.kind == "coins" or part.kind == "fragments" then
			fallible += 1
		end
	end
	assert(fallible <= 1, "DailyReward: le jour " .. day .. " a plus d'un élément refusable (pièces ou Fragments)")
end

return DailyReward
