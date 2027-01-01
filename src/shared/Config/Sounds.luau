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
	slash = "rbxassetid://15674975792", -- Whoosh_03 aigu : coup automatique dans les Fouilles
	impact = "rbxassetid://15675055424", -- Cute_Pop grave : le coup touche un ennemi
	boom = "rbxassetid://9125484367", -- Pro Sound Effects (fourni par Roblox) : grand coup sourd, minuit du Nouvel An
	cheer = "rbxassetid://9112779173", -- Pro Sound Effects « Festival Of Fools 1 » : foule en fête et cornes de parade, minuit du Nouvel An
	fireworks = "rbxassetid://9112780875", -- Pro Sound Effects « Fireworks Sparse 1 » : vrai feu d'artifice au loin, en boucle (NewYearView), jamais un son par fusée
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
	slash = 0.22,
	impact = 0.4,
	boom = 0.6,
	cheer = 0.8,
	fireworks = 0.4,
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
	slash = 1.45,
	impact = 0.6,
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
	cheer = 3.5,
} :: { [string]: number }

-- Fondu de sortie (secondes) après MaxSeconds ; sans ligne ici, le son est coupé net.
Sounds.FadeSeconds = {
	cheer = 6, -- la foule s'éteint sous la musique du film qui monte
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
	["run.piece.Egypt"] = "piece", -- morceau du Sarcophage d'or (2026-12-21 : le message d'Égypte était muet)
	["run.piece.Aztec"] = "piece",
	["run.treasure"] = "chest",
	["run.puzzle.solved"] = "chest",
} :: { [string]: string }

-- Sons du Gouffre (étape 5c, 2026-12-21), joués avec la nouvelle API audio (AudioPlayer, client/PitAudio). Tous viennent de la banque
-- PRO SOUND EFFECTS publiée sur Roblox (bruitages professionnels, gratuits et autorisés dans toute expérience) : on ne dépend d'aucun son
-- de tiers inconnu. Choisis sur leur description, PAS écoutés un par un : volumes et durées à régler à l'oreille avec la bêta.
-- `seconds` coupe un son long ; `speed` le rend plus aigu ou plus grave ; `loop` le répète (ambiances).
export type PitSound = { id: string, volume: number, speed: number?, seconds: number?, loop: boolean? }

Sounds.Pit = {
	hitSoft = { id = "rbxassetid://9118616114", volume = 0.45, speed = 1.15, seconds = 0.35 }, -- Rock Impact Dirt, Hard Muted Thuds 1 : terre, sable
	hitHard = { id = "rbxassetid://9118608146", volume = 0.4, speed = 1.1, seconds = 0.35 }, -- Rock Hits, Rock on Rock 8 : roche, marbre, or
	breakSoft = { id = "rbxassetid://9118598240", volume = 0.5, seconds = 0.8 }, -- Rock Hit Dirt Impact 12 : bloc tendre cassé
	breakHard = { id = "rbxassetid://9118587493", volume = 0.5, seconds = 0.9 }, -- Rock Drop on Concrete, Drops and Breaks 1 : bloc dur cassé
	rubble = { id = "rbxassetid://9118770616", volume = 0.3, seconds = 1.2 }, -- Sand Silt 1 : éboulis qui retombe
	tombOpen = { id = "rbxassetid://9125874634", volume = 0.7 }, -- Rock Movement, Large Stone Rattling 62 : le Tombeau s'ouvre / s'effondre
	deep = { id = "rbxassetid://9112795463", volume = 0.25, loop = true }, -- Hollow Rumble 1 : grondement sourd dans le Gouffre
	fire = { id = "rbxassetid://9112780438", volume = 0.5, loop = true }, -- Fireplace, Constant Burning Flame 2 : braseros (son 3D)
} :: { [string]: PitSound }

-- Tout message d'erreur du serveur (clé commençant par « err. ») joue ce son s'il n'a pas de son à lui.
Sounds.ErrorSound = "error"

return Sounds
