--!strict

-- Règles de l'alarme, fonctions pures partagées : le serveur décide (prix, recharge), le client n'affiche que le prix
-- estimé. Le prix suit le revenu : plus on a de reliques à protéger, plus l'alarme coûte (le gratuit reste toujours
-- possible toutes les 20 minutes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local AlarmRules = {}

-- Prix d'une activation payante : une minute de revenu, au minimum minPrice. Un revenu invalide compte pour 0.
function AlarmRules.getPrice(incomePerSecond: number): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	return math.max(Settings.Alarm.minPrice, math.ceil(income * Settings.Alarm.priceSeconds))
end

-- L'activation gratuite est de nouveau disponible (alarmFreeAt : os.time() à partir duquel elle l'est).
function AlarmRules.isFreeReady(alarmFreeAt: number, now: number): boolean
	return now >= alarmFreeAt
end

return AlarmRules
