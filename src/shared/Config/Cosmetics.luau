--!strict

-- Cosmétiques offerts par le Rebirth : un titre par niveau, purement visuel (aucun avantage de jeu, jamais vendu contre
-- des Robux pour contourner le Rebirth). Ajouter un niveau = ajouter une ligne. Le niveau 0 n'a pas de titre.
-- Données provisoires : la liste définitive viendra avec la passe esthétique.

export type Cosmetic = {
	id: string,
	rebirth: number, -- niveau de Rebirth qui l'offre
	nameKey: string,
}

local Cosmetics = {}

Cosmetics.Rewards = {
	{ id = "title_curator_1", rebirth = 1, nameKey = "cosmetic.title.curator1" },
	{ id = "title_curator_2", rebirth = 2, nameKey = "cosmetic.title.curator2" },
	{ id = "title_curator_3", rebirth = 3, nameKey = "cosmetic.title.curator3" },
	{ id = "title_archivist", rebirth = 4, nameKey = "cosmetic.title.archivist" },
	{ id = "title_expert", rebirth = 5, nameKey = "cosmetic.title.expert" },
	{ id = "title_curator_senior", rebirth = 7, nameKey = "cosmetic.title.curator_senior" },
	{ id = "title_director", rebirth = 10, nameKey = "cosmetic.title.director" },
	{ id = "title_collector", rebirth = 13, nameKey = "cosmetic.title.collector" },
	{ id = "title_relic_master", rebirth = 16, nameKey = "cosmetic.title.relic_master" },
	{ id = "title_time_keeper", rebirth = 20, nameKey = "cosmetic.title.time_keeper" },
	{ id = "title_living_legend", rebirth = 25, nameKey = "cosmetic.title.living_legend" },
	{ id = "title_eternal", rebirth = 30, nameKey = "cosmetic.title.eternal" },
} :: { Cosmetic }

return Cosmetics
