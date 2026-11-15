--!strict

-- Règles pures des améliorations de sécurité (Config/Defense), partagées : le SERVEUR décide (niveau, prix, effet), le client n'affiche que l'effet et le prix estimé.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Defense = require(ReplicatedStorage.Shared.Config.Defense)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local DefenseRules = {}

-- Niveau valide : entier de 0 à Defense.maxLevel (toute autre valeur compte pour 0).
function DefenseRules.clampLevel(level: any): number
	if type(level) ~= "number" or level ~= level then
		return 0
	end
	return math.clamp(math.floor(level), 0, Defense.maxLevel)
end

function DefenseRules.isTrack(track: any): boolean
	return track == "net" or track == "alarm"
end

-- Portée du filet (studs) au niveau donné.
function DefenseRules.netRange(level: any): number
	local value = DefenseRules.clampLevel(level)
	return if value == 0 then Settings.Net.range else Defense.Net.range[value]
end

-- Durée d'étourdissement du voleur touché par le filet (secondes).
function DefenseRules.netStun(level: any): number
	local value = DefenseRules.clampLevel(level)
	return if value == 0 then Settings.Net.stunSeconds else Defense.Net.stunSeconds[value]
end

-- Recharge de l'alarme gratuite (secondes).
function DefenseRules.alarmRecharge(level: any): number
	local value = DefenseRules.clampLevel(level)
	return if value == 0 then Settings.Alarm.freeRechargeSeconds else Defense.Alarm.freeRechargeSeconds[value]
end

-- Prix du PROCHAIN niveau depuis `level` (nil si le niveau maximum est atteint). Le revenu invalide (NaN, négatif) compte pour 0 : le prix minimum s'applique.
function DefenseRules.upgradeCost(level: any, incomePerSecond: number): number?
	local current = DefenseRules.clampLevel(level)
	if current >= Defense.maxLevel then
		return nil
	end
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	local next = current + 1
	return math.max(Defense.Cost.minPrice[next], math.ceil(income * Defense.Cost.incomeSeconds[next]))
end

return DefenseRules
