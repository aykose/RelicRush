--!strict

-- Les Ailes (mondes à thème) : données seulement. Une Aile = un set de reliques (Config/Relics, champ wing), ses mutations
-- (Config/Mutations, champ wing) et un niveau de Rebirth requis pour acheter ses reliques sur le tapis. Au lancement deux Ailes sont jouables
-- (la Classique, Aile de base, puis l'Égypte dès le Rebirth 10) ; les autres sont listées mais désactivées. Les niveaux de Rebirth requis des Ailes à venir sont PROVISOIRES ; le Rebirth qui mène à ce niveau exige un set complet de l'Aile précédente (voir Config/Rebirth).

export type Wing = {
	id: string,
	order: number,
	nameKey: string,
	requiredRebirth: number, -- niveau de Rebirth qui débloque l'achat de ses reliques
	enabled: boolean, -- false = pas encore dans le jeu
	sameServers: boolean?, -- true : n'ouvre pas un palier de serveurs à part (MatchmakingRules.bracketFor)
}

local Wings = {}

-- SEUL interrupteur de l'Aile Aztèque (sortie le 16/01/2027) : l'Aile, son Gouffre (Config/Pit) et ses reliques de Rebirth (Config/Rebirth).
Wings.aztecOpen = false

Wings.List = {
	{ id = "Classic", order = 1, nameKey = "wing.classic", requiredRebirth = 0, enabled = true },
	{
		id = "Aztec",
		order = 2, -- AVANT l'Égypte : la meilleure Aile fixe les pièces (x45 en Égypte)
		nameKey = "wing.aztec",
		requiredRebirth = 1,
		enabled = Wings.aztecOpen,
		sameServers = true,
	},
	{ id = "Egypt", order = 3, nameKey = "wing.egypt", requiredRebirth = 10, enabled = true },
	{ id = "Prehistory", order = 4, nameKey = "wing.prehistory", requiredRebirth = 20, enabled = false },
	{ id = "Renaissance", order = 5, nameKey = "wing.renaissance", requiredRebirth = 30, enabled = false },
	{ id = "Viking", order = 6, nameKey = "wing.viking", requiredRebirth = 50, enabled = false },
	{ id = "Modern", order = 7, nameKey = "wing.modern", requiredRebirth = 60, enabled = false },
	{ id = "Alien", order = 8, nameKey = "wing.alien", requiredRebirth = 70, enabled = false },
} :: { Wing }

return Wings
