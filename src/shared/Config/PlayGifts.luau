--!strict

-- Cadeaux de jeu (décision du propriétaire, 2026-12-21, idée « A ») : une échelle de petits cadeaux selon le temps joué AUJOURD'HUI (jour UTC,
-- comme la récompense de connexion). Toutes les sessions du jour s'additionnent (une déconnexion ne fait rien perdre) ; l'échelle repart à
-- zéro au jour suivant. Une fois les 6 cadeaux pris, plus rien jusqu'au lendemain (pas de cadeau infini : rien à gagner à laisser tourner
-- le jeu toute la journée). But : récompenser vite un nouveau joueur, qui n'aide pas encore au Noyau du Gouffre (pioche 10 vers 25 min).
-- « Pas trop fort » : environ 7 min de revenu, 30 Fragments, 5 min de chance et 1 caisse basique par jour. PROVISOIRE, à régler en bêta.
-- Les éléments ont le même format que la récompense de connexion (Config/DailyReward.Part) et passent par le même versement atomique
-- (DailyService.grantParts) : pièces en minutes de revenu (minimum et plafond de DailyReward), potion gratuite plafonnée.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)

export type Step = {
	minutes: number, -- minutes jouées aujourd'hui pour pouvoir prendre ce cadeau
	parts: { DailyReward.Part },
}

local PlayGifts = {}

-- Un passage de la boucle du serveur n'ajoute jamais plus que ce temps (serveur gelé, pause du débogueur) : on ne gagne pas de temps sans jouer.
PlayGifts.maxTickSeconds = 15

PlayGifts.Steps = {
	{ minutes = 5, parts = { { kind = "coins", minutes = 2 } } },
	{ minutes = 10, parts = { { kind = "fragments", count = 10 } } },
	{ minutes = 20, parts = { { kind = "luck", minutes = 5, multiplier = 2 } } },
	{ minutes = 30, parts = { { kind = "coins", minutes = 5 } } },
	{ minutes = 45, parts = { { kind = "fragments", count = 20 } } },
	{ minutes = 60, parts = { { kind = "crate", crateId = "basic", count = 1 } } },
} :: { Step }

return PlayGifts
