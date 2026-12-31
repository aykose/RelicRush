--!strict

-- Événements de serveur (brief : « toutes les 30 min », passé à UNE HEURE le 2026-11-15) : DONNÉES seulement. Un événement s'applique à TOUS les joueurs du serveur (aucun avantage de concurrence), dure quelques minutes et
-- est annoncé par une bannière (client/EventUI). Ajouter un événement = ajouter une ligne ; la logique (server/EventService) ne change pas.
--   * Heure Dorée : revenu x2 (versé au tick de revenu, jamais au revenu hors ligne ni dans la valeur des packs/récompenses) ; habillage client : client/GoldenHourView ;
--   * Pluie de météorites : chance de rareté du tapis x3 (additive avec les potions : x3 + x2 = x4, plafond de Config/Boosts) ; habillage client : client/MeteorView ;
--   * Cambriolage général (vols sans délai de protection) : PAS activé, il change les règles anti-grief du vol : décision à prendre avant (enabled = false).

export type EventDef = {
	id: string,
	nameKey: string, -- bannière
	descKey: string, -- sous-titre de la bannière
	durationSeconds: number,
	incomeMultiplier: number?, -- multiplie le revenu versé
	luckMultiplier: number?, -- multiplie la chance de rareté du tapis
	weight: number, -- poids du tirage
	enabled: boolean,
	color: Color3, -- couleur de la bannière
}

local Events = {}

Events.intervalSeconds = 3600 -- un événement par HEURE, en alternance (Heure Dorée, pluie de météorites, Heure Dorée...) : le serveur ne répète jamais le même d'affilée (décision du 2026-11-15)
Events.firstDelaySeconds = 600 -- le premier arrive 10 min après le démarrage du serveur

Events.List = {
	{
		id = "goldenHour",
		nameKey = "event.goldenHour",
		descKey = "event.goldenHour.desc",
		durationSeconds = 300,
		incomeMultiplier = 2,
		weight = 50,
		enabled = true,
		color = Color3.fromRGB(240, 176, 48),
	},
	{
		id = "meteorShower",
		nameKey = "event.meteorShower",
		descKey = "event.meteorShower.desc",
		durationSeconds = 300,
		luckMultiplier = 3, -- x2 sur les poids ne faisait passer Rare+ que de 21 % à 35 % (décision du 2026-11-15 : x3, environ 45 %)
		weight = 50,
		enabled = true,
		color = Color3.fromRGB(120, 150, 255),
	},
	{
		id = "heist",
		nameKey = "event.heist",
		descKey = "event.heist.desc",
		durationSeconds = 300,
		weight = 0,
		enabled = false, -- demande une décision sur le vol sans protection (anti-grief)
		color = Color3.fromRGB(220, 70, 70),
	},
	{
		id = "midnight", -- Nouvel An 2027 : lancé à minuit par EventService (Config/NewYear.Shows), jamais tiré au hasard
		nameKey = "event.midnight",
		descKey = "event.midnight.desc",
		durationSeconds = 600,
		incomeMultiplier = 3,
		luckMultiplier = 3,
		weight = 0,
		enabled = true,
		color = Color3.fromRGB(150, 90, 230),
	},
} :: { EventDef }

return Events
