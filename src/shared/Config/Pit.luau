--!strict

-- Données du Gouffre (refonte 2026-12-19, docs/REFONTE_2026-12-19.md, section 4). Aucune logique ici.
-- Le Gouffre est une fouille PARTAGÉE au centre de la plaza : une grille de gros blocs, découpée en couches de profondeur.
-- Ajouter un Site (une Aile) = ajouter une ligne dans Pit.Sites. Toutes les valeurs sont PROVISOIRES (à régler avec la bêta).

export type Layer = {
	id: string,
	nameKey: string,
	rows: number, -- épaisseur de la couche, en blocs
	health: number, -- points de vie d'un bloc (avant l'échelle du Site)
	coins: number, -- pièces données par bloc cassé (avant l'échelle du Site)
	gangueChance: number, -- en %, chance qu'un bloc cassé libère une Gangue
	fragmentChance: number, -- en %, chance d'un Fragment
	minPickaxe: number, -- niveau de pioche minimal pour abîmer ce bloc (permis de profondeur)
	-- Coups minimum pour casser un bloc de cette couche, QUELLE QUE SOIT la pioche (décision du 2026-12-21 : avec une grosse pioche,
	-- on descendait les 22 rangées en 5 s). Le bloc fêlé (PV ramenés à 1) se casse toujours en un coup.
	minHits: number,
	rarityWeights: { [string]: number }, -- poids des raretés d'une Gangue (identifiants de Config/Relics.Rarities)
	-- Le Noyau (décision du propriétaire, 2026-12-21) : ses blocs ouvrent le Tombeau. Jamais de bloc spécial, et la dynamite ne l'entame
	-- pas : chaque bloc compté a été frappé jusqu'au bout. Une seule couche « core », la dernière (PitRules.validate).
	core: boolean?,
}

export type Special = {
	id: string,
	chance: number, -- en %, par bloc (tiré à partir de la graine : visible par tous, donc jamais un butin caché)
	healthFactor: number, -- multiplicateur des PV du bloc
	coinFactor: number, -- multiplicateur des pièces
	gangueBonus: number, -- points de % ajoutés à la chance de Gangue
	rarityBoost: number, -- raretés gagnées sur la Gangue (0 = aucune)
	fragments: number, -- Fragments garantis
	minHitters: number, -- joueurs DIFFÉRENTS qui doivent avoir frappé le bloc avant qu'il casse (bloc géant : 2)
	blast: number, -- rayon d'explosion en blocs (0 = aucune) : les voisins cassent aussi, chacun pour qui l'a fait sauter
	fromLayer: number, -- première couche où il apparaît
}

-- Habillage d'un Site, lu par le client seulement (docs/PLAN_TOMBEAUX.md section 7, étape 5a du 2026-12-21).
-- Des matières intégrées de Roblox (pas de texture à téléverser) : légères sur mobile, et la couleur de la couche les teinte.
-- Décor du bord (étape 5b, 2026-12-21) : des pièces des kits 3D déjà faits dans Blender pour les Fouilles (Config/ExpeditionDecor = kit
-- « Egypt », Config/ClassicDecor = kit « Classic »), posées par le client (PitDecorView) en cercle autour du Gouffre. Aucune ne collisionne.
-- `radius` en studs depuis le centre : le passage libre va du bord (39) au rail du tapis roulant (46), donc rester vers 43 et étroit ; `angles` en degrés ; `wall` = collée à la paroi du Gouffre,
-- sous la surface, tournée vers le centre (visible quand le bord est creusé) ; sinon posée au sol. `fire` = flamme, lumière et son de feu.
export type DecorPlacement = {
	kit: string,
	piece: string,
	radius: number,
	angles: { number },
	scale: number,
	wall: boolean?,
	y: number?, -- hauteur sous la surface pour une pièce `wall` (négatif)
	fire: boolean?,
	glow: Color3?, -- petite lumière devant la pièce (sans elle, elle est noire la nuit)
}

-- Porte du Tombeau (étape 5d) : matières du cadre et du sceau fermé, et une pièce 3D posée à plat sur le sceau (cachée quand il s'ouvre).
export type DoorLook = {
	frameMaterial: Enum.Material,
	frameColor: Color3,
	sealMaterial: Enum.Material,
	sealColor: Color3,
	trimColor: Color3, -- moulure autour du sceau
	art: { kit: string, piece: string, scale: number }?,
}

export type Look = {
	materials: { Enum.Material }, -- une par couche ; éviter Slate (réservé au bloc fissuré, Pit.Specials « cracked »)
	surfaces: { string }, -- une par couche : "soft" (terre, sable) ou "hard" (roche) : le son du coup et de la casse (Config/Sounds.Pit)
	decor: { DecorPlacement },
	hideLanterns: boolean?, -- les lanternes du bord (décor de la place) sont classiques : cachées dans les Sites qui ont leurs propres feux
	door: DoorLook,
	tint: Color3, -- teinte légère de l'image quand on est dans le Gouffre (ColorCorrectionEffect)
	light: Color3, -- lampe portée par le joueur dans le Gouffre : sans elle, le fond est presque noir (vu en Play)
	dust: Color3, -- poussière qui flotte autour du joueur dans le Gouffre
	rimFall: Color3?, -- s'il est donné : filets de sable qui coulent du bord (Égypte)
}

export type Site = {
	id: string,
	wing: string, -- Aile de Config/Wings dont viennent les reliques
	enabled: boolean,
	healthScale: number,
	coinScale: number,
	nameKeys: { string }, -- un nom par couche (dans l'ordre de Pit.Layers)
	colors: { Color3 }, -- une couleur franche par couche : la profondeur se lit d'un coup d'œil (style « Roblox »)
	look: Look,
}

local Wings = require(game:GetService("ReplicatedStorage").Shared.Config.Wings)

local Pit = {}

Pit.Grid = {
	blockSize = 4, -- studs
	-- En blocs : les colonnes (x, z) avec x² + z² <= radius² existent. 2026-12-21 (décision du propriétaire) : 6 -> 9, soit 113 -> 253
	-- colonnes, pour qu'un serveur plein ne vide pas les couches du haut en une minute. Le tapis (Settings.Conveyor.ring, 55 studs) reste
	-- autour : 9 x 4 = 36 studs + le rebord. Après un changement, relancer tools/studio/build_pit.luau en Édition et sauvegarder la place.
	radius = 9,
	reach = 14, -- studs : distance max personnage - centre du bloc (marge de latence ajoutée côté serveur)
	reachTolerance = 3,
}

-- Couches communes à tous les Sites (l'échelle du Site multiplie PV et pièces).
-- 2026-12-21 (demandes du propriétaire) : fond rallongé, 22 -> 28 puis 36 rangées. On passe VITE les couches du haut (minces, 1 coup),
-- puis chaque couche est plus épaisse et plus dure (rangées 2, 3, 5, 7, 9, 10 ; coups minimum 1, 1, 2, 3, 4, 5). Après un changement
-- de rangées, relancer tools/studio/build_pit.luau en Édition (parois et fond suivent la profondeur), puis sauvegarder la place.
Pit.Layers = {
	{
		id = "topsoil",
		nameKey = "pit.layer.1",
		rows = 2,
		health = 3,
		coins = 2,
		gangueChance = 14,
		fragmentChance = 0,
		minPickaxe = 1,
		minHits = 1,
		rarityWeights = { Common = 80, Uncommon = 18, Rare = 2 },
	},
	{
		id = "clay",
		nameKey = "pit.layer.2",
		rows = 3,
		health = 9,
		coins = 7,
		gangueChance = 13,
		fragmentChance = 1,
		minPickaxe = 2,
		minHits = 1,
		rarityWeights = { Common = 55, Uncommon = 33, Rare = 10, Epic = 2 },
	},
	{
		id = "stone",
		nameKey = "pit.layer.3",
		rows = 5,
		health = 28,
		coins = 22,
		gangueChance = 13,
		fragmentChance = 2,
		minPickaxe = 4,
		minHits = 2,
		rarityWeights = { Common = 28, Uncommon = 38, Rare = 25, Epic = 8, Legendary = 1 },
	},
	{
		id = "sandstone",
		nameKey = "pit.layer.4",
		rows = 7,
		health = 80,
		coins = 65,
		gangueChance = 14,
		fragmentChance = 3,
		minPickaxe = 6,
		minHits = 3,
		rarityWeights = { Uncommon = 30, Rare = 38, Epic = 24, Legendary = 7, Mythic = 1 },
	},
	{
		id = "obsidian",
		nameKey = "pit.layer.5",
		rows = 9,
		health = 230,
		coins = 190,
		gangueChance = 15,
		fragmentChance = 4,
		minPickaxe = 8,
		minHits = 4,
		rarityWeights = { Rare = 30, Epic = 40, Legendary = 23, Mythic = 6.5, Divine = 0.5 },
	},
	{
		id = "crystal",
		nameKey = "pit.layer.6",
		rows = 8, -- 10 -> 8 le 2026-12-21 : les 2 rangées du bas deviennent le Noyau (le Gouffre garde ses 36 rangées et sa coque)
		health = 650,
		coins = 560,
		gangueChance = 16,
		fragmentChance = 6,
		minPickaxe = 10,
		minHits = 5,
		rarityWeights = { Epic = 35, Legendary = 40, Mythic = 20, Divine = 4.6, Secret = 0.4 },
	},
	-- Le Noyau (2026-12-21, tools/lune/sim_tomb variante « prop60 ») : 45 coups par bloc QUELLE QUE SOIT la pioche (PV = minHits, donc
	-- 1 dégât utile par coup), environ 11 s (60 au départ, 45 demandé par le propriétaire le 2026-12-22 après avoir joué). Casser ses blocs ouvre le Tombeau (Pit.Tomb.blocksPerPlayer). Butin prévu pour qu'y creuser
	-- rapporte un peu plus, à la minute, que le cristal : moins de Gangues, mais meilleures. PROVISOIRE, à régler avec la bêta.
	{
		id = "core",
		nameKey = "pit.layer.7",
		rows = 2,
		health = 45,
		coins = 6000,
		gangueChance = 60,
		fragmentChance = 40,
		minPickaxe = 10,
		minHits = 45,
		rarityWeights = { Legendary = 55, Mythic = 35, Divine = 9, Secret = 1 },
		core = true,
	},
} :: { Layer }

-- Blocs spéciaux, tirés DANS L'ORDRE (le premier qui sort gagne). Le reste = bloc normal.
Pit.Specials = {
	{
		id = "cracked", -- se casse en un coup : guide les nouveaux, donne du rythme
		chance = 6,
		healthFactor = 0,
		coinFactor = 1,
		gangueBonus = 0,
		rarityBoost = 0,
		fragments = 0,
		minHitters = 1,
		blast = 0,
		fromLayer = 1,
	},
	{
		id = "goldVein",
		chance = 3,
		healthFactor = 2,
		coinFactor = 15,
		gangueBonus = 0,
		rarityBoost = 0,
		fragments = 0,
		minHitters = 1,
		blast = 0,
		fromLayer = 1,
	},
	{
		id = "buriedChest",
		chance = 1,
		healthFactor = 3,
		coinFactor = 3,
		gangueBonus = 10,
		rarityBoost = 0,
		fragments = 10,
		minHitters = 1,
		blast = 0,
		fromLayer = 2,
	},
	{
		id = "giant", -- à casser à plusieurs : le coop sans file d'attente
		chance = 0.8,
		healthFactor = 8,
		coinFactor = 10,
		gangueBonus = 100,
		rarityBoost = 1,
		fragments = 15,
		minHitters = 2,
		blast = 0,
		fromLayer = 2,
	},
	{
		id = "dynamite", -- casse les blocs voisins : chacun récupère le butin des blocs qui sautent près de lui
		chance = 0.5,
		healthFactor = 1,
		coinFactor = 1,
		gangueBonus = 0,
		rarityBoost = 0,
		fragments = 0,
		minHitters = 1,
		blast = 1,
		fromLayer = 1,
	},
} :: { Special }

-- DYNAMITE achetée en Robux (décision du propriétaire, 2026-12-22 : « il doit pouvoir avoir les pièces et les Gangues qui vont avec »). Contenu
-- aléatoire payant : chances affichées avant l'achat (DynamiteUI), refusée si PolicyService l'interdit, reliques marquées « payées ».
Pit.Dynamite = {
	radius = 1, -- cube de 3 x 3 x 3 = 27 blocs au plus
	minPickaxe = 2, -- force minimale : avec la pioche 1, seules 2 rangées (18 blocs) seraient permises et l'achat serait inutilisable
	minBlocks = 20, -- moins de blocs autour du joueur : refus, rien n'est consommé
	minGangues = 2, -- garanties par explosion (un achat ne donne jamais rien)
	maxOwned = 50,
}

Pit.Sites = {
	{
		id = "Classic",
		wing = "Classic",
		enabled = true,
		healthScale = 1,
		coinScale = 1,
		nameKeys = {
			"pit.classic.1",
			"pit.classic.2",
			"pit.classic.3",
			"pit.classic.4",
			"pit.classic.5",
			"pit.classic.6",
			"pit.classic.7",
		},
		colors = {
			Color3.fromRGB(124, 84, 52), -- terre
			Color3.fromRGB(196, 112, 74), -- argile
			Color3.fromRGB(132, 138, 150), -- pierre
			Color3.fromRGB(226, 182, 110), -- grès
			Color3.fromRGB(58, 44, 86), -- obsidienne
			Color3.fromRGB(92, 220, 235), -- cristal
			Color3.fromRGB(240, 90, 200), -- noyau : magenta, il se voit de loin
		},
		look = {
			materials = {
				Enum.Material.Ground,
				Enum.Material.Mud,
				Enum.Material.Rock,
				Enum.Material.Sandstone,
				Enum.Material.Basalt,
				Enum.Material.Ice,
				Enum.Material.Foil, -- le Noyau scintille (2026-12-23 ; avant : Neon, un aplat sans relief)
			},
			surfaces = { "soft", "soft", "hard", "hard", "hard", "hard", "hard" },
			-- Les Réserves du musée : caisses empilées et statues sous leur drap, entre les lanternes.
			decor = {
				{ kit = "Classic", piece = "crate_stack", radius = 43, angles = { 0, 180 }, scale = 1 },
				{ kit = "Classic", piece = "crate", radius = 43, angles = { 8, 188 }, scale = 0.9 },
				{ kit = "Classic", piece = "dust_sheet", radius = 43, angles = { 90, 270 }, scale = 0.9 },
				{ kit = "Classic", piece = "easel", radius = 43, angles = { 99, 279 }, scale = 1 },
			},
			-- Porte de réserve : cadre en bois sombre, battant en bois, moulure dorée et cadre de tableau vide posé dessus.
			door = {
				frameMaterial = Enum.Material.WoodPlanks,
				frameColor = Color3.fromRGB(92, 60, 38),
				sealMaterial = Enum.Material.Wood,
				sealColor = Color3.fromRGB(140, 94, 58),
				trimColor = Color3.fromRGB(214, 170, 72),
				art = { kit = "Classic", piece = "empty_frame", scale = 0.85 },
			},
			tint = Color3.fromRGB(255, 245, 232),
			light = Color3.fromRGB(255, 200, 140), -- chaude
			dust = Color3.fromRGB(190, 180, 165), -- poussière grise
		},
	},
	{
		id = "Egypt",
		wing = "Egypt",
		enabled = true,
		healthScale = 45,
		coinScale = 45,
		nameKeys = {
			"pit.egypt.1",
			"pit.egypt.2",
			"pit.egypt.3",
			"pit.egypt.4",
			"pit.egypt.5",
			"pit.egypt.6",
			"pit.egypt.7",
		},
		colors = {
			Color3.fromRGB(236, 204, 140), -- sable
			Color3.fromRGB(222, 214, 190), -- calcaire
			Color3.fromRGB(205, 140, 80), -- grès rouge
			Color3.fromRGB(150, 70, 70), -- granit rose
			Color3.fromRGB(38, 70, 160), -- lapis-lazuli
			Color3.fromRGB(255, 205, 60), -- or
			Color3.fromRGB(60, 200, 170), -- noyau : turquoise (faïence égyptienne)
		},
		look = {
			materials = {
				Enum.Material.Sand,
				Enum.Material.Limestone,
				Enum.Material.Sandstone,
				Enum.Material.Granite,
				Enum.Material.Marble,
				Enum.Material.Foil,
				Enum.Material.Foil, -- le Noyau scintille (2026-12-23 ; avant : Neon, un aplat sans relief)
			},
			surfaces = { "soft", "hard", "hard", "hard", "hard", "hard", "hard" },
			-- Obélisques aux 4 points cardinaux, braseros à la place des lanternes, frise de hiéroglyphes sur la paroi.
			decor = {
				{ kit = "Egypt", piece = "obelisk", radius = 43, angles = { 0, 90, 180, 270 }, scale = 0.75 },
				{
					kit = "Egypt",
					piece = "brazier",
					radius = 43,
					angles = { 45, 135, 225, 315 },
					scale = 0.9,
					fire = true,
				},
				{
					kit = "Egypt",
					piece = "frieze",
					radius = 38.8,
					angles = { 0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330 },
					scale = 0.75,
					wall = true,
					y = -1.4,
				},
			},
			hideLanterns = true,
			-- Porte de pyramide : cadre de grès, dalle de calcaire, moulure d'or et grand relief (Config/ExpeditionDecor.door_art) à plat.
			door = {
				frameMaterial = Enum.Material.Sandstone,
				frameColor = Color3.fromRGB(196, 150, 96),
				sealMaterial = Enum.Material.Limestone,
				sealColor = Color3.fromRGB(222, 210, 180),
				trimColor = Color3.fromRGB(240, 196, 70),
				art = { kit = "Egypt", piece = "door_art", scale = 0.9 },
			},
			tint = Color3.fromRGB(255, 244, 220),
			light = Color3.fromRGB(255, 215, 120), -- dorée
			dust = Color3.fromRGB(255, 215, 120), -- poussière dorée
			rimFall = Color3.fromRGB(236, 204, 140), -- le sable du bord
		},
	},
	{
		id = "Aztec",
		wing = "Aztec",
		enabled = Wings.aztecOpen,
		healthScale = 1, -- aussi facile que le Classique : un seul joueur avec l'Aile suffit pour l'afficher (PitRules.siteForPlayers)
		coinScale = 1,
		nameKeys = {
			"pit.aztec.1",
			"pit.aztec.2",
			"pit.aztec.3",
			"pit.aztec.4",
			"pit.aztec.5",
			"pit.aztec.6",
			"pit.aztec.7",
		},
		colors = {
			Color3.fromRGB(70, 120, 60), -- jungle
			Color3.fromRGB(150, 100, 70), -- latérite
			Color3.fromRGB(120, 125, 110), -- pierre de temple
			Color3.fromRGB(60, 160, 120), -- jade
			Color3.fromRGB(30, 30, 35), -- basalte
			Color3.fromRGB(255, 190, 40), -- or aztèque
			Color3.fromRGB(200, 40, 50), -- noyau : rouge sang
		},
		look = {
			materials = {
				Enum.Material.LeafyGrass,
				Enum.Material.Mud,
				Enum.Material.Cobblestone,
				Enum.Material.Marble,
				Enum.Material.Basalt,
				Enum.Material.Foil,
				Enum.Material.Foil, -- le Noyau scintille (2026-12-23 ; avant : Neon, un aplat sans relief)
			},
			surfaces = { "soft", "soft", "hard", "hard", "hard", "hard", "hard" },
			-- Temple avalé par la jungle : serpents à plumes et totems face à face, fleurs de chaque côté, lianes qui retombent du bord.
			decor = {
				{
					kit = "Aztec",
					piece = "serpent",
					radius = 43,
					angles = { 90, 270 },
					scale = 1,
					glow = Color3.fromRGB(255, 225, 170),
				},
				{
					kit = "Aztec",
					piece = "totem",
					radius = 43,
					angles = { 0, 180 },
					scale = 0.95,
					glow = Color3.fromRGB(255, 225, 170),
				},
				{
					kit = "Aztec",
					piece = "jungle",
					radius = 43,
					angles = { 8, 82, 98, 172, 188, 262, 278, 352 },
					scale = 1,
				},
				{
					kit = "Aztec",
					piece = "lianes",
					radius = 37.8,
					angles = { 15, 45, 75, 105, 135, 165, 195, 225, 255, 285, 315, 345 },
					scale = 1,
					wall = true,
					y = -1.5,
				},
			},
			door = {
				frameMaterial = Enum.Material.Cobblestone,
				frameColor = Color3.fromRGB(110, 120, 100),
				sealMaterial = Enum.Material.Slate,
				sealColor = Color3.fromRGB(90, 110, 90),
				trimColor = Color3.fromRGB(60, 160, 120),
			},
			tint = Color3.fromRGB(238, 255, 240),
			light = Color3.fromRGB(170, 255, 170), -- verte
			dust = Color3.fromRGB(200, 255, 140), -- lucioles
		},
	},
} :: { Site }

-- Ambiance autour du Gouffre (demande du propriétaire, 2026-12-21) : elle commence dès les abords (jusqu'au tapis), pas seulement
-- sous la surface. Abords : teinte à moitié, poussière, brume de grains qui monte du Gouffre. Dedans : teinte entière et lampe.
-- Passage libre autour du Gouffre (studs depuis le centre) : du bord en laiton au rail du tapis roulant. Le décor au sol y tient (PitRules).
Pit.Decor = {
	walkInner = 39.5,
	walkOuter = 46,
}

Pit.Ambience = {
	nearRadius = 63, -- studs depuis le centre du Gouffre : le tapis (55) et un peu au-delà
	nearHeight = 25, -- studs au-dessus de la surface (sauts, balcon bas)
	nearTintShare = 0.5, -- part de la teinte de l'Aile aux abords
	hazeRate = 30, -- grains par seconde au-dessus du Gouffre (visibles de tout le tour)
}

-- Éboulis (décision du propriétaire, 2026-12-21) : sur un serveur plein, les couches du haut partent en une minute et un nouveau
-- joueur (petite pioche) n'a plus rien à sa portée jusqu'au prochain Gouffre. Les cases vides des `layers` premières couches se
-- remplissent donc peu à peu, par le bas (jamais au-dessus d'un puits plus profond : on ne referme pas un trou sur quelqu'un), et jamais
-- près d'un joueur. Un bloc d'éboulis est un bloc ordinaire de sa couche (pas de bloc spécial). Le compte du Tombeau n'en dépend pas :
-- il garde la rangée la plus profonde jamais atteinte par colonne.
Pit.Rubble = {
	layers = 2, -- couches concernées, depuis le haut (2 = sable et terre : 5 rangées)
	intervalSeconds = 2,
	playersPerCell = 3, -- cases remplies à chaque passage : 1 pour 3 joueurs (arrondi au-dessus), soit 1 à 4 toutes les 2 s
	clearance = 7, -- studs : aucune case remplie à moins de cette distance d'un joueur
	-- Seulement quand les couches d'éboulis sont vraiment entamées (part de cases vides) : vu en Play, sans ce seuil, un joueur seul voyait
	-- la surface repousser aussi vite qu'il creusait, et son trou se reboucher derrière lui.
	minEmptyShare = 0.4,
}

-- Le Tombeau s'ouvre quand le serveur a cassé assez de blocs du Noyau (décision du propriétaire, 2026-12-21 : le creusage fixe le
-- rythme, plus un minuteur). Seuil PROPORTIONNEL aux joueurs présents : chacun apporte en moyenne la même force de creusage, donc le
-- rythme reste le même de 1 à 11 joueurs (tools/lune/sim_tomb : environ 27 min en jeu normal, de 15 à 60 min selon le serveur).
Pit.Tomb = {
	blocksPerPlayer = 30, -- blocs du Noyau à casser par joueur présent
	maxCoreShare = 0.7, -- jamais plus que cette part des blocs du Noyau (11 x 30 = 330 sur 506)
	soonFactor = 0.7, -- annonce « le Tombeau va bientôt s'ouvrir » à 70 % du seuil
	maxWaitSeconds = 3600, -- décision du propriétaire : après 1 h sans ouverture, la terre tremble et le Tombeau s'ouvre quand même (un événement régulier)
	shaftRadius = 1, -- à l'ouverture, le puits (3 x 3 colonnes autour de la porte) s'effondre jusqu'à elle, au fond
	-- 2026-12-21 (demande du propriétaire) : la porte n'est plus toujours au centre ; sa colonne est tirée par la graine (PitRules.doorColumn),
	-- donc elle change à chaque Gouffre et tout le monde la voit au même endroit.
	-- Délai minimum de sécurité : même Noyau creusé, pas d'ouverture moins de 10 min après la graine (un serveur très fort ne l'ouvre pas
	-- en boucle). Historique 2026-12-21 : 15 min, puis 25 min, puis 10 min quand le Noyau est devenu le vrai verrou.
	minWaitSeconds = 600,
	refillSeconds = 12, -- durée de l'Effondrement (cinématique) avant la nouvelle graine
	openSeconds = 240, -- le Tombeau reste ouvert 4 minutes : les Fouilles partent sans délai (ExpeditionLobbyService), puis le Gouffre se rebouche
	-- Gangue du Tombeau (victoire seulement) : Légendaire ou mieux, mise dans le sac.
	rewardWeights = { Legendary = 80, Mythic = 17, Divine = 2.7, Secret = 0.3 } :: { [string]: number },
}

-- Ferveur du Noyau (décision du propriétaire, 2026-12-21, idée « B ») : à 25, 50 et 75 % des blocs du Noyau à casser, TOUT le serveur gagne
-- pendant `seconds` un petit bonus de pièces et de chance de Gangue dans le Gouffre. Les débutants (pas encore la pioche 10) en profitent
-- aussi : la progression du Tombeau devient l'affaire de tous. Temporaire, donc l'économie ne bouge pas durablement. PROVISOIRE.
-- Sélecteur d'Aile personnel (2026-12-22) : un changement par heure.
Pit.WingChoice = {
	cooldown = 3600, -- secondes entre deux changements d'Aile d'un même joueur
}

-- Autel des Ailes (client/PitAltarView) : au bord du Gouffre, du côté du musée des Services (-30°), entre les décors des Sites (0, 45, 90...).
-- `emblems` : la relique qui flotte au-dessus selon l'Aile choisie (modèle de Config/RelicModels). Une nouvelle Aile = une ligne de plus.
Pit.WingAltar = {
	radius = 43, -- studs : milieu du passage entre le bord (39) et le rail du tapis (46)
	angle = -30, -- degrés
	hover = 1.7, -- hauteur du centre de l'emblème au-dessus du socle
	emblemStuds = 2.8, -- plus grande dimension de l'emblème
	emblems = {
		Classic = { relic = "art_plaster_bust", light = Color3.fromRGB(255, 200, 140) },
		Aztec = { relic = "aztec_sun_stone", light = Color3.fromRGB(92, 242, 172) },
		Egypt = { relic = "egypt_mask_tut", light = Color3.fromRGB(255, 205, 80) },
	} :: { [string]: { relic: string, light: Color3 } },
}

Pit.Fervor = {
	steps = { 0.25, 0.5, 0.75 }, -- parts du seuil du Tombeau (PitRules.tombNeeded), croissantes
	seconds = 120,
	coinBonus = 0.15, -- +15 % de pièces par bloc
	gangueBonus = 0.15, -- chance de Gangue x1,15 (14 % -> 16,1 % en surface)
}

-- Taille visible d'une Gangue selon sa rareté (un indice, pas la réponse) et durée de restauration associée (Config/Restore).
Pit.GangueSizeByRarity = {
	Common = "small",
	Uncommon = "small",
	Rare = "medium",
	Epic = "medium",
	Legendary = "large",
	Mythic = "large",
	Divine = "huge",
	Secret = "huge",
} :: { [string]: string }

-- DÉBUT D'UN NOUVEAU JOUEUR (2026-12-31, statistiques de la pub : la moitié partait avant une minute) : il arrive au bord du Gouffre, pas dans son
-- musée, et sa toute première Gangue s'ouvre SUR PLACE, avec une relique de cette rareté au moins.
Pit.Start = {
	radius = 37.5, -- studs du centre : sur le rebord, les blocs à portée de pioche
	view = 9, -- studs : des blocs intacts à cette distance, sinon on cherche une autre place sur le bord
	minBlocks = 4,
	-- Décor posé juste derrière le bord (degrés autour du centre : caisses, chevalets, lanternes, autel) : à moins de decorGap, il cacherait la caméra.
	decor = { 0, 8, 45, 90, 98, 135, 180, 188, 225, 260, 270, 280, 315 },
	decorGap = 13,
	firstRarity = "Rare",
}

return Pit
