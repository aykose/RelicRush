--!strict

-- Les Ailes (mondes à thème) : données seulement. Une Aile = un set de reliques (Config/Relics, champ wing), ses mutations
-- (Config/Mutations, champ wing) et un niveau de Rebirth requis pour acheter ses reliques sur le tapis. Au lancement une seule Aile
-- est jouable (l'Égypte) ; les autres sont listées mais désactivées. Les niveaux de Rebirth requis des Ailes à venir sont PROVISOIRES ; le Rebirth qui mène à ce niveau exige un set complet de l'Aile précédente (voir Config/Rebirth).

export type Wing = {
	id: string,
	order: number,
	nameKey: string,
	requiredRebirth: number, -- niveau de Rebirth qui débloque l'achat de ses reliques
	enabled: boolean, -- false = pas encore dans le jeu
}

local Wings = {}

Wings.List = {
	{ id = "Egypt", order = 1, nameKey = "wing.egypt", requiredRebirth = 0, enabled = true },
	{ id = "Antiquity", order = 2, nameKey = "wing.antiquity", requiredRebirth = 10, enabled = false },
	{ id = "Prehistory", order = 3, nameKey = "wing.prehistory", requiredRebirth = 20, enabled = false },
	{ id = "Renaissance", order = 4, nameKey = "wing.renaissance", requiredRebirth = 32, enabled = false },
	{ id = "Aztec", order = 5, nameKey = "wing.aztec", requiredRebirth = 38, enabled = false },
	{ id = "Viking", order = 6, nameKey = "wing.viking", requiredRebirth = 44, enabled = false },
	{ id = "Modern", order = 7, nameKey = "wing.modern", requiredRebirth = 48, enabled = false },
	{ id = "Alien", order = 8, nameKey = "wing.alien", requiredRebirth = 50, enabled = false },
} :: { Wing }

return Wings
