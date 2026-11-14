--!strict

-- Sons du jeu : identifiants des sons PUBLIÉS PAR ROBLOX (bibliothèque « Roblox_UI_* », gratuits) et d'APM Music (fanfare, gratuite sur Roblox). Aucun identifiant en dur dans les écrans :
-- toujours `Sounds.Ids.<nom>`. Pour changer un son : remplacer l'identifiant ici (un seul endroit). Un nom sans identifiant reste silencieux.
-- Les sons n'ont pas été écoutés un par un (choisis par leur nom) : à régler à l'oreille avec la bêta, surtout les volumes.

local Sounds = {}

Sounds.Ids = {
	click = "rbxassetid://15675059323", -- Roblox_UI_Bright_Click
	buy = "rbxassetid://15675055424", -- Roblox_UI_Cute_Pop : achat d'une relique
	rare = "rbxassetid://15675016548", -- Roblox_UI_Piano_Hello : relique Rare ou Épique, ou mutation
	epic = "rbxassetid://15675043410", -- Roblox_UI_Tonal_Stinger : Légendaire et au-delà
	reward = "rbxassetid://15675085146", -- Roblox_UI_Indicator : récompense réclamée (jour, quête, saison)
	sell = "rbxassetid://15675032796", -- Roblox_UI_Small_Click : vente
	whoosh = "rbxassetid://15675046931", -- Roblox_UI_Sweep : relique livrée, victoire, passage
	rebirth = "rbxassetid://9038514384", -- « Halfway to Rio (sting b) », APM Music, fanfare de 4 s
	milestone = "rbxassetid://15675062723", -- Roblox_UI_Whistle_Low : palier de revenu, nouvelle relique au Catalogue
}

Sounds.Volume = {
	click = 0.35,
	buy = 0.5,
	rare = 0.55,
	epic = 0.65,
	reward = 0.5,
	sell = 0.4,
	whoosh = 0.4,
	rebirth = 0.7,
	milestone = 0.45,
}

-- Durée maximale jouée (secondes) : certains sons publiés sont longs (« rare » 4 s, « buy » 2,7 s) et se répèteraient à chaque achat ; ils sont coupés après ce délai.
Sounds.MaxSeconds = {
	buy = 1.1,
	rare = 2,
	reward = 1.6,
	epic = 1.5,
} :: { [string]: number }

-- Son joué quand le serveur envoie ce message (Notify) : une ligne par message, la logique ne change pas.
Sounds.ByNotify = {
	["ok.daily.claimed"] = "reward",
	["ok.quest.claimed"] = "reward",
	["ok.quest.bonus"] = "reward",
	["ok.season.claimed"] = "reward",
	["ok.sold"] = "sell",
	["ok.delivered"] = "whoosh",
	["ok.netted"] = "whoosh",
	["ok.expedition.victory"] = "whoosh",
	["ok.crate.bought"] = "reward",
	["ok.shop.purchased"] = "rebirth",
} :: { [string]: string }

return Sounds
