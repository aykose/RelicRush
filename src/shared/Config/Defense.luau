--!strict

-- Améliorations de SÉCURITÉ, achetées en pièces (jamais en Robux : « ne jamais vendre d'immunité au vol »). DONNÉES seulement. Deux pistes, trois niveaux chacune ; le niveau 0 est la valeur de
-- base de Config/Settings (Settings.Net, Settings.Alarm). Les effets sont volontairement MODESTES et bornés : le vol est une interaction secondaire qui ne doit jamais devenir impossible
-- (décision du 2026-11-15, après /conseil). Rien ici ne touche la durée du bouclier de l'alarme ni le temps de maintien du vol.
--   net   : filet renforcé = portée plus grande (aide surtout sur téléphone) et étourdissement un peu plus long (4 s au plus).
--   alarm : recharge de l'alarme GRATUITE plus courte (le bouclier dure toujours 60 s, le délai après le bouclier reste).
-- Prix d'un niveau : `incomeSeconds[niveau]` secondes de revenu réel (multiplicateurs compris), au minimum `minPrice` : il suit la progression, un pack de pièces n'y change rien d'essentiel.
-- Les niveaux sont permanents (ils survivent aux Rebirths).

export type Track = "net" | "alarm"

local Defense = {}

Defense.maxLevel = 3

Defense.Net = {
	range = { 11, 12, 13 }, -- studs, niveaux 1 à 3 (base : Settings.Net.range = 10)
	stunSeconds = { 3.5, 3.75, 4 }, -- niveaux 1 à 3 (base : Settings.Net.stunSeconds = 3)
}

Defense.Alarm = {
	freeRechargeSeconds = { 1020, 840, 720 }, -- 17, 14 puis 12 minutes (base : Settings.Alarm.freeRechargeSeconds = 20 minutes)
}

Defense.Cost = {
	incomeSeconds = { 300, 1200, 3600 }, -- 5 minutes, 20 minutes, 1 heure de revenu
	minPrice = { 500, 2000, 6000 },
}

Defense.Tracks = { "net", "alarm" } :: { Track }

return Defense
