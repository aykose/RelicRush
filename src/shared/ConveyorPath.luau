--!strict

-- Formule de position du tapis, partagée serveur/client. Fonctions pures, sans état.
-- Le serveur ne garde que {id, spawnTime, relique} ; la position est une fonction du temps serveur
-- (workspace:GetServerTimeNow()). Le client s'en sert pour animer, le serveur pour valider l'achat.
-- La vitesse est constante : changer le tempo exigerait de versionner cette formule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local ConveyorPath = {}

-- Progression de 0 (début) à 1 (fin du tapis), bornée.
function ConveyorPath.getProgress(spawnTime: number, now: number): number
	return math.clamp((now - spawnTime) / Settings.Conveyor.travelTime, 0, 1)
end

-- La relique est encore sur le tapis (pas encore arrivée au bout).
function ConveyorPath.isOnBelt(spawnTime: number, now: number): boolean
	local elapsed = now - spawnTime
	return elapsed >= 0 and elapsed < Settings.Conveyor.travelTime
end

-- Position monde de la relique. Tapis en ligne droite pour l'étape 1.
function ConveyorPath.getPosition(startPos: Vector3, endPos: Vector3, spawnTime: number, now: number): Vector3
	return startPos:Lerp(endPos, ConveyorPath.getProgress(spawnTime, now))
end

return ConveyorPath
