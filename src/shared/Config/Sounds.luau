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
	-- 2026-11-16 : sons d'ambiance de l'interface. Tous viennent de la bibliothèque Roblox_UI_* (sûrs : publiés par Roblox, jouables dans toute expérience) ; la VARIÉTÉ vient de Sounds.Speed
	-- (même fichier lu plus grave ou plus aigu) : on ne dépend d'aucun son de tiers.
	open = "rbxassetid://15675037413", -- Roblox_UI_Paper_Swipe : ouverture d'une fenêtre
	tab = "rbxassetid://15675059323", -- Bright_Click plus aigu : changement d'onglet
	error = "rbxassetid://15675075163", -- Roblox_UI_Delete : refus (pas assez de pièces, vitrines pleines...)
	victory = "rbxassetid://9040172806", -- « Small Discoveries (sting b) », APM Music : Fouille réussie
	defeat = "rbxassetid://15675081158", -- Roblox_UI_Cute_Goodbye, grave : Fouille perdue
	chest = "rbxassetid://15675085146", -- Indicator aigu : coffre ouvert, salle vaincue
	piece = "rbxassetid://15675016548", -- Piano_Hello aigu : morceau du tableau trouvé
	boss = "rbxassetid://15675043410", -- Tonal_Stinger grave : la salle du boss s'ouvre
	alarm = "rbxassetid://15675062723", -- Whistle_Low grave : alerte de vol, alarme activée
	hit = "rbxassetid://15674975792", -- Whoosh_03 : esquive, coup
	tick = "rbxassetid://15675055424", -- Cute_Pop aigu : tic de la roulette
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
	open = 0.35,
	tab = 0.3,
	error = 0.35,
	victory = 0.6,
	defeat = 0.5,
	chest = 0.5,
	piece = 0.55,
	boss = 0.6,
	alarm = 0.55,
	hit = 0.4,
	tick = 0.3,
}

-- Vitesse de lecture (1 = normal) : un même fichier, plus aigu (> 1) ou plus grave (< 1), donne un son différent sans fichier de plus.
Sounds.Speed = {
	tab = 1.3,
	error = 0.85,
	defeat = 0.75,
	chest = 1.35,
	piece = 1.4,
	boss = 0.7,
	alarm = 0.75,
	hit = 1.1,
	tick = 1.5,
} :: { [string]: number }

-- Durée maximale jouée (secondes) : certains sons publiés sont longs (« rare » 4 s, « buy » 2,7 s) et se répèteraient à chaque achat ; ils sont coupés après ce délai.
Sounds.MaxSeconds = {
	buy = 1.1,
	rare = 2,
	reward = 1.6,
	epic = 1.5,
	victory = 2.6,
	defeat = 1.8,
	chest = 1.2,
	piece = 1.4,
	boss = 1.6,
	alarm = 1.2,
	open = 0.7,
	hit = 0.6,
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
	["ok.defense.upgraded"] = "reward",
	["ok.daily.claimedBoost"] = "reward",
	["ok.painting.placed"] = "epic",
	["ok.tutorialDone"] = "victory",
	["ok.luckPotion"] = "milestone",
	["ok.crate.reserveFlushed"] = "buy",
	["ok.alarmOn"] = "alarm",
	["ok.stealGrabbed"] = "whoosh",
	["warn.stealStarted"] = "alarm",
	["ok.vault.moved"] = "click",
	["ok.expedition.queued"] = "click",
	["run.start"] = "whoosh",
	["run.start.tutorial"] = "whoosh",
	["run.roomCleared"] = "chest",
	["run.bossOpen"] = "boss",
	["run.piece"] = "piece",
	["run.treasure"] = "chest",
}

-- Tout message d'erreur du serveur (clé commençant par « err. ») joue ce son s'il n'a pas de son à lui.
Sounds.ErrorSound = "error" :: { [string]: string }

return Sounds
