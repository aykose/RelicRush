--!strict

-- Règles PURES des entonnoirs : quelle étape un joueur a atteinte. Aucun accès au jeu, testé par Lune.
-- Roblox valide d'office les étapes sautées ; pour ne jamais inventer une étape, on rend la dernière étape atteinte SANS TROU.

local FunnelRules = {}

export type Progress = {
	restored: number, -- reliques restaurées depuis le début
	upgraded: boolean, -- au moins une amélioration achetée
	coins: number,
	firstThreshold: number, -- pièces du Rebirth 1
	rebirths: number,
}

-- Dernière étape de Config/Funnels.Steps.Progression atteinte. `reached` = dernière étape déjà notée : jamais de retour en arrière.
function FunnelRules.progression(reached: number, p: Progress): number
	local r = p.rebirths
	local done = {
		true,
		r >= 1 or p.restored >= 1,
		r >= 1 or p.restored >= 3,
		r >= 1 or p.upgraded,
		r >= 1 or p.restored >= 10,
		r >= 1 or p.coins >= p.firstThreshold * 0.25,
		r >= 1 or p.coins >= p.firstThreshold,
		r >= 1,
		r >= 2,
		r >= 3,
		r >= 5,
		r >= 10,
		r >= 20,
	}
	local step = reached
	while done[step + 1] do
		step += 1
	end
	return step
end

-- Étape des quêtes du jour ; `state` = profil (QuestRules.State).
function FunnelRules.quests(state: any): number
	if state.bonusClaimed then
		return 4
	end
	local step = 1
	for _, entry in state.entries do
		if entry.claimed then
			step = math.max(step, 3)
		elseif entry.progress >= entry.target then
			step = math.max(step, 2)
		end
	end
	return step
end

return FunnelRules
