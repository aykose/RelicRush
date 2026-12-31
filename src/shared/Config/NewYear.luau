--!strict

-- Event du NOUVEL AN 2027 (plan validé le 2026-12-28) : DONNÉES seulement. Règles : NewYearRules ; serveur : NewYearService ; client : NewYearUI
-- (fenêtre, compte à rebours) et NewYearView (coupole de nuit, aurores, neige, feux d'artifice). Tout suit l'heure : rien à publier le jour J.
-- Heures en secondes UTC ; l'hiver, Paris = UTC + 1.

local DailyReward = require(script.Parent.DailyReward)

export type Tier = {
	points: number, -- total de points à atteindre
	parts: { DailyReward.Part }, -- versés par DailyService.grantParts (un seul élément refusable par palier)
	dynamite: number?,
	relic: string?, -- relique unique
	title: string?, -- cosmétique
}

local NewYear = {}

NewYear.id = "ny2027"
-- Tout se débloque à la FIN du film de minuit (Paris), jamais avant (demande du propriétaire, 2026-12-31) : 1er janvier 2027, 0 h 01 min 45 s.
-- Avant : seulement le compte à rebours, le spectacle et le film (NewYearRules.skyOn). Doit rester égal à Shows[1] + bonusDelay (testé).
NewYear.startsAt = 1798758105
NewYear.endsAt = 1799622000 -- lundi 11 janvier 2027, 0 h (Paris) : le dimanche 10 est joué en entier
NewYear.graceSeconds = 3 * 86400 -- après la fin : plus de points ni de boosts, mais les paliers atteints se prennent encore

-- Boosts pendant tout l'event.
NewYear.incomeMultiplier = 1.25 -- revenu versé en ligne
NewYear.luckMultiplier = 1.5 -- chance du tapis (additive avec les potions et les météorites)
NewYear.friendBonusPerFriend = 0.2
NewYear.friendBonusMax = 1

-- Grande soirée : un événement de serveur toutes les 20 min, de la fin du film à 1 h (Paris).
NewYear.eveningStartsAt = NewYear.startsAt
NewYear.eveningEndsAt = 1798761600
NewYear.eveningInterval = 1200

-- Minuit : Paris, Londres, New York. Compte à rebours, feu d'artifice, puis l'événement « midnight » (Config/Events).
NewYear.Shows = { 1798758000, 1798761600, 1798779600 }
NewYear.countdownSeconds = 600
NewYear.filmDelay = 20 -- le 2027 explose, chacun reprend sa partie, puis le film arrive par surprise (Config/Film)
NewYear.bonusDelay = 105 -- le revenu x3 et la chance x3 commencent APRÈS le film : personne n'en perd une seconde
NewYear.showSeconds = 705 -- le film, puis 10 min de bonus
NewYear.finaleSeconds = 165 -- bouquet du début : il dure encore une minute au retour du film
NewYear.tombSealSeconds = 600 -- Tombeaux fermés 10 min avant (une Fouille dure 6 min au plus) : tout le monde est là pour le film

-- La Route de Minuit : points gagnés en jouant (serveur seulement). Environ 600 à 700 points par heure de jeu actif, 10 à 12 h pour tout finir.
NewYear.Points = {
	minute = 4,
	gangue = 3, -- Gangue restaurée
	belt = 5, -- relique achetée au tapis
	crate = 10,
	quest = 60, -- quête du jour réclamée
	victory = 150, -- Fouille gagnée
	defeat = 40,
	rebirth = 150,
} :: { [string]: number }

NewYear.clockBonus = 0.1 -- l'Horloge de Minuit : +10 % de revenu, pour toujours

NewYear.Tiers = {
	{ points = 250, parts = { { kind = "crate", crateId = "basic", count = 1 } } },
	{ points = 1000, parts = { { kind = "fragments", count = 40 } }, dynamite = 1 },
	{ points = 2500, parts = { { kind = "crate", crateId = "basic", count = 2 } }, dynamite = 1 },
	{
		points = 4500,
		parts = { { kind = "crate", crateId = "choice", count = 1 }, { kind = "fragments", count = 60 } },
	},
	{ points = 7000, parts = {}, relic = "event_clock", title = "title_midnight_2027" },
} :: { Tier }

return NewYear
