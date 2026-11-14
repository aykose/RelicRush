--!strict

-- Formule de position du tapis, partagée serveur/client. Fonctions pures, sans état.
-- Le serveur ne garde que {id, spawnTime, relique} ; la position (sur un anneau) est une fonction du temps serveur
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

-- Position monde de la relique sur l'ANNEAU : fonction du seul temps serveur (le serveur valide l'achat avec, le client anime avec). Sans le léger flottement visuel.
-- `phaseDeg` : décalage d'angle du point d'apparition de CETTE relique (tiré par le serveur, 0 = départ fixe).
function ConveyorPath.getPosition(spawnTime: number, now: number, phaseDeg: number?): Vector3
	local ring = Settings.Conveyor.ring
	local angle =
		math.rad(ring.startAngleDeg + (phaseDeg or 0) + ring.arcDegrees * ConveyorPath.getProgress(spawnTime, now))
	return Vector3.new(
		ring.centerX + ring.radius * math.cos(angle),
		ring.height,
		ring.centerZ + ring.radius * math.sin(angle)
	)
end

-- Position de départ ou d'arrivée de l'anneau (progression 0 ou 1).
function ConveyorPath.getEndpoint(arrival: boolean): Vector3
	local ring = Settings.Conveyor.ring
	local angle = math.rad(ring.startAngleDeg + (if arrival then ring.arcDegrees else 0))
	return Vector3.new(
		ring.centerX + ring.radius * math.cos(angle),
		ring.height,
		ring.centerZ + ring.radius * math.sin(angle)
	)
end

return ConveyorPath
