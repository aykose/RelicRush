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

-- Aile la plus avancée débloquée (ordre de Config/Wings) : celle des reliques du Gouffre par défaut.
function WingRules.best(rebirths: number): string
	local best, bestOrder = "Classic", -math.huge
	for _, wing in Wings.List do
		if wing.enabled and wing.order > bestOrder and WingRules.isUnlocked(wing.id, rebirths) then
			best, bestOrder = wing.id, wing.order
		end
	end
	return best
end

-- Ailes débloquées, dans l'ordre (choix du Gouffre).
function WingRules.unlocked(rebirths: number): { string }
	local list: { Wings.Wing } = {}
	for _, wing in Wings.List do
		if WingRules.isUnlocked(wing.id, rebirths) then
			table.insert(list, wing)
		end
	end
	table.sort(list, function(a: Wings.Wing, b: Wings.Wing): boolean
		return a.order < b.order
	end)
	local ids: { string } = {}
	for _, wing in list do
		table.insert(ids, wing.id)
	end
	return ids
end

-- SÉLECTEUR D'AILE du Gouffre (retour du propriétaire, 2026-12-22 : « il me manque une relique Classique mais j'ai débloqué l'Égypte »).
-- Aile des reliques des Gangues du joueur : son choix s'il est encore débloqué, sinon sa meilleure Aile. Les pièces et les prix suivent
-- TOUJOURS la meilleure Aile (sinon : acheter les améliorations à bas prix dans une Aile basse, puis revenir).
function WingRules.lootWing(chosen: string?, rebirths: number): string
	if chosen ~= nil and WingRules.isUnlocked(chosen, rebirths) then
		return chosen
	end
	return WingRules.best(rebirths)
end

-- Instant où le joueur pourra de nouveau changer (0 = tout de suite). `changedAt` : dernier changement (0 = jamais).
function WingRules.nextChangeAt(changedAt: number, cooldown: number): number
	if changedAt <= 0 then
		return 0
	end
	return changedAt + cooldown
end

-- Le changement vers `wingId` est permis : Aile débloquée, différente de l'actuelle, délai écoulé. Rend (ok, clé d'erreur).
function WingRules.canChoose(
	wingId: string,
	chosen: string?,
	rebirths: number,
	changedAt: number,
	now: number,
	cooldown: number
): (boolean, string?)
	if not WingRules.isUnlocked(wingId, rebirths) then
		return false, "err.wingLocked"
	end
	if WingRules.lootWing(chosen, rebirths) == wingId then
		return false, nil -- déjà celle-là : rien à faire
	end
	if now < WingRules.nextChangeAt(changedAt, cooldown) then
		return false, "err.pit.wingCooldown"
	end
	return true, nil
end

return WingRules
