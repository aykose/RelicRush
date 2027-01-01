--!strict

-- Entonnoirs (« funnels ») du tableau de bord Roblox : où les joueurs s'arrêtent. DONNÉES seulement ; mode d'emploi : docs/FUNNELS.md.
-- Limites Roblox : 10 entonnoirs au total (celui d'accueil compris), 100 étapes chacun. Il y en a 9 ici : la limite est atteinte.
-- NE JAMAIS renuméroter une étape déjà publiée (Roblox garde l'historique par numéro) : on ajoute à la fin.

local Funnels = {}

Funnels.Steps = {
	-- Une fois par compte : du premier pas au Rebirth 20. L'accueil (tutoriel) a son propre entonnoir (TutorialService).
	Progression = {
		"Arrived",
		"1 relic restored",
		"3 relics restored",
		"First upgrade",
		"10 relics restored",
		"25% of Rebirth 1 coins",
		"All Rebirth 1 coins",
		"Rebirth 1",
		"Rebirth 2",
		"Rebirth 3",
		"Rebirth 5",
		"Rebirth 10",
		"Rebirth 20",
	},
	-- Un voyage au Gouffre : du premier bloc à la relique révélée.
	DigLoop = { "Block broken", "Gangue found", "Gangue deposited", "Relic revealed" },
	-- Achat en Robux : une session par ouverture d'une fenêtre qui vend.
	RobuxPurchase = { "Window opened", "Item tapped", "Roblox prompt shown", "Purchased" },
	-- Un niveau de Rebirth.
	Rebirth = { "Level started", "Window opened", "Requirements met", "Rebirth done" },
	-- Une ouverture du Tombeau, pour chaque joueur présent.
	Tomb = { "Tomb opened", "Door entered", "Dig started", "Boss reached", "Victory" },
	Crates = { "Window opened", "Has a crate", "Crate opened" },
	-- Les quêtes d'une journée (UTC).
	DailyQuests = { "Quests received", "One finished", "One claimed", "All claimed" },
	-- Event du Nouvel An 2027, une fois par compte : la fenêtre, puis les 5 paliers de la Route de Minuit.
	NewYear = {
		"Joined during event",
		"Road opened",
		"Tier 1 claimed",
		"Tier 2 claimed",
		"Tier 3 claimed",
		"Tier 4 claimed",
		"Clock claimed",
	},
} :: { [string]: { string } }

-- Fenêtres que le client peut annoncer (UiOpened) ; tout autre nom est refusé. Affichage seulement : aucune récompense n'y est attachée.
Funnels.Windows = {
	bag = true,
	catalogue = true,
	club = true,
	codes = true,
	crates = true,
	daily = true,
	dynamite = true,
	market = true,
	newYear = true,
	pitWing = true,
	playgift = true,
	quests = true,
	rebirth = true,
	relics = true,
	reserve = true,
	season = true,
	security = true,
	shop = true,
	upgrades = true,
	workshop = true,
} :: { [string]: boolean }

-- Fenêtres où l'on peut payer en Robux : leur ouverture commence l'entonnoir RobuxPurchase.
Funnels.SellingWindows = { shop = true, season = true, dynamite = true } :: { [string]: boolean }

return Funnels
