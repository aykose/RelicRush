--!strict

-- Règles pures des Ailes, partagées serveur (qui décide) et client (qui affiche le cadenas). Aucune lecture de sauvegarde ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local WingRules = {}

local byId: { [string]: Wings.Wing } = {}
for _, wing in Wings.List do
	byId[wing.id] = wing
end

function WingRules.get(wingId: string): Wings.Wing?
	return byId[wingId]
end

-- Le joueur peut acheter les reliques de cette Aile : elle existe dans le jeu et son niveau de Rebirth est atteint. Une Aile inconnue
-- ou désactivée est refusée.
function WingRules.isUnlocked(wingId: string, rebirths: number): boolean
	local wing = byId[wingId]
	return wing ~= nil and wing.enabled and rebirths >= wing.requiredRebirth
end

return WingRules
