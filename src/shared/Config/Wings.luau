--!strict

-- Les Ailes (mondes à thème) : données seulement. Une Aile = un set de reliques (Config/Relics, champ wing), ses mutations
-- (Config/Mutations, champ wing) et un niveau de Rebirth requis pour acheter ses reliques sur le tapis. Au lancement deux Ailes sont jouables
-- (la Galerie des Maîtres, Aile de base, puis l'Égypte dès le Rebirth 10) ; les autres sont listées mais désactivées. Les niveaux de Rebirth requis des Ailes à venir sont PROVISOIRES ; le Rebirth qui mène à ce niveau exige un set complet de l'Aile précédente (voir Config/Rebirth).

export type Wing = {
	id: string,
	order: number,
	nameKey: string,
	requiredRebirth: number, -- niveau de Rebirth qui débloque l'achat de ses reliques
	enabled: boolean, -- false = pas encore dans le jeu
}

local Wings = {}

Wings.List = {
	{ id = "Masters", order = 1, nameKey = "wing.masters", requiredRebirth = 0, enabled = true },
	{ id = "Egypt", order = 2, nameKey = "wing.egypt", requiredRebirth = 10, enabled = true },
	{ id = "Prehistory", order = 3, nameKey = "wing.prehistory", requiredRebirth = 20, enabled = false },
	{ id = "Renaissance", order = 4, nameKey = "wing.renaissance", requiredRebirth = 30, enabled = false },
	{ id = "Aztec", order = 5, nameKey = "wing.aztec", requiredRebirth = 40, enabled = false },
	{ id = "Viking", order = 6, nameKey = "wing.viking", requiredRebirth = 50, enabled = false },
	{ id = "Modern", order = 7, nameKey = "wing.modern", requiredRebirth = 60, enabled = false },
	{ id = "Alien", order = 8, nameKey = "wing.alien", requiredRebirth = 70, enabled = false },
} :: { Wing }

return Wings
