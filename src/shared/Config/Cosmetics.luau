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
} :: { Cosmetic }

return Cosmetics
