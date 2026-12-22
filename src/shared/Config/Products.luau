--!strict

-- Boutique Robux : DONNÉES seulement. Une ligne = un article ; ajouter un article = ajouter une ligne (la logique ne change pas).
-- Décision (conseil, 2026-11-02) : boutique « du brief » SANS Fragments contre Robux, sans « Fragments +25 % », sans file prioritaire ; jamais d'immunité au vol.
-- Phase 1 : 4 passes permanents et 2 packs de pièces. Les identifiants Roblox (gamePassId / productId) valent 0 tant que l'article n'est pas créé dans le Creator Dashboard :
-- à 0 l'article s'affiche « Bientôt » et ne peut pas être acheté. Les prix en Robux sont les prix de départ du brief (à ajuster après la bêta).
-- Les passes sont lus par ProductRules ; le serveur (MonetizationService) vérifie la possession, jamais le client.
-- `priceRobux` = prix PAR DÉFAUT de référence et REPLI d'affichage : avec la tarification gérée de Roblox (prix régional, tests de prix) le joueur peut payer un autre prix ; l'interface lit le
-- prix réel chez Roblox (client/PriceCache) et n'utilise celui-ci que si la lecture échoue. Garder ce nombre égal au prix par défaut du Creator Hub.

export type Pass = {
	id: string, -- identifiant interne (clé de sauvegarde : ne jamais le changer)
	order: number,
	gamePassId: number, -- identifiant Roblox du game pass (0 = pas encore créé)
	priceRobux: number, -- affichage seulement : le prix réel est celui du game pass chez Roblox
	nameKey: string,
	descKey: string,
	badge: string, -- texte court du médaillon de la carte
	incomeBonus: number?, -- revenu en plus, AJOUTÉ au bonus de Rebirth (0,5 = +50 %) ; les bonus de passes s'additionnent
	extraSlots: number?, -- vitrines en plus
	offlineCapHours: number?, -- plafond du revenu hors ligne (remplace celui de Settings s'il est plus grand)
	speedMultiplier: number?, -- vitesse de marche (appliquée par le serveur, SANS effet pendant le port d'une relique volée)
	extraVaults: number?, -- coffres en plus dans la salle de coffres
}

export type CoinPack = {
	id: string,
	order: number,
	productId: number, -- identifiant Roblox du produit (0 = pas encore créé)
	priceRobux: number,
	nameKey: string,
	minutes: number, -- la valeur du pack = ce nombre de minutes de revenu actuel du joueur...
	minCoins: number, -- ... avec un minimum, pour qu'un débutant (revenu proche de 0) reçoive quand même quelque chose
	oneTime: boolean?, -- offre UNIQUE par compte (pack de départ) : la fenêtre d'achat est refusée une fois possédée (data.starterBought)
}

local Products = {}

Products.Passes = {
	{
		id = "slots6",
		order = 2,
		gamePassId = 2089964499,
		priceRobux = 299,
		nameKey = "shop.pass.slots6",
		descKey = "shop.pass.slots6.desc",
		badge = "+6",
		extraSlots = 6,
	},
	{
		id = "offline8",
		order = 3,
		gamePassId = 2088320511,
		priceRobux = 349,
		nameKey = "shop.pass.offline8",
		descKey = "shop.pass.offline8.desc",
		badge = "8 h",
		offlineCapHours = 8,
	},
	{
		id = "vip",
		order = 4,
		gamePassId = 2089634474,
		priceRobux = 799,
		nameKey = "shop.pass.vip",
		descKey = "shop.pass.vip.desc",
		badge = "VIP",
		incomeBonus = 0.5, -- +50 % de revenu, AJOUTÉ au bonus de Rebirth (pas multiplié : l'avantage s'efface avec la progression). Décision du 2026-11-15 : le passe « Revenus doublés » (x2) est SUPPRIMÉ, le VIP reste seul. Jamais d'avantage de défense.
	},
	{
		id = "speed20",
		order = 5,
		gamePassId = 2089862478,
		priceRobux = 149,
		nameKey = "shop.pass.speed20",
		descKey = "shop.pass.speed20.desc",
		badge = "+20%",
		speedMultiplier = 1.2,
	},
	{
		id = "vaults3",
		order = 6,
		gamePassId = 2089064471,
		priceRobux = 249,
		nameKey = "shop.pass.vaults3",
		descKey = "shop.pass.vaults3.desc",
		badge = "+3",
		extraVaults = 3,
	},
	-- « Fouilles Plus » (brief, 349 R$) SUPPRIMÉ le 2026-12-21 (docs/PLAN_TOMBEAUX.md, Q2) : on n'entre plus que par le Tombeau, sans attente à réduire.
	-- Jamais mis en vente (gamePassId à 0) : personne ne l'a acheté.
	-- Refonte 2026-12-19 (Gouffre). Lus par identifiant (data.passes.bigBackpack, data.passes.restoreSpeed) : PitService et ToolRules/RestoreRules.
	-- Du temps gagné, jamais une victoire sur un autre joueur. À créer dans le Creator Hub quand le Gouffre sera activé.
	{
		id = "bigBackpack",
		order = 8,
		gamePassId = 2129644877,
		priceRobux = 199,
		nameKey = "shop.pass.bigBackpack",
		descKey = "shop.pass.bigBackpack.desc",
		badge = "x1.5",
	},
	{
		id = "restoreSpeed",
		order = 9,
		gamePassId = 2132166838,
		priceRobux = 299,
		nameKey = "shop.pass.restoreSpeed",
		descKey = "shop.pass.restoreSpeed.desc",
		badge = "x2",
	},
} :: { Pass }

Products.CoinPacks = {
	-- Pack de DÉPART (analyse du 2026-11-14 : aucun achat avant 99 R$) : offre unique par compte, à bas prix, déterministe (pièces seulement, jamais de caisse : pas de contenu aléatoire payant).
	-- Il donnait aussi 3 tickets de fouille : tickets supprimés le 2026-12-21 (jamais vendu : productId à 0).
	-- Créé dans le Creator Hub le 2026-12-22, comme les objets, « Sac XL » et « Restauration rapide » (tous sans image à eux).
	{
		id = "starter",
		order = 0,
		productId = 3749967337,
		priceRobux = 49,
		nameKey = "shop.pack.starter",
		minutes = 30,
		minCoins = 15000,
		oneTime = true,
	},
	{
		id = "coinsS",
		order = 1,
		productId = 3730907207,
		priceRobux = 99,
		nameKey = "shop.pack.coinsS",
		minutes = 15,
		minCoins = 5000,
	},
	{
		id = "coinsM",
		order = 2,
		productId = 3730907299,
		priceRobux = 249,
		nameKey = "shop.pack.coinsM",
		minutes = 45,
		minCoins = 20000,
	},
	{
		id = "coinsL",
		order = 3,
		productId = 3730907374,
		priceRobux = 699,
		nameKey = "shop.pack.coinsL",
		minutes = 150, -- audit 2026-11-05 : le pack L à 120 min coûtait plus cher par minute que le M ; 150 min pour 699 R$ = 4,7 R$/min (S 6,6, M 5,5)
		minCoins = 60000,
	},
} :: { CoinPack }

-- Objets répétables « à effet immédiat » (brief) : alarme instantanée, caisses de reliques payantes, fin de restauration. Même règle que les packs : identifiant 0 = « Bientôt ».
-- (Les « 5 tickets de fouille » sont supprimés depuis le 2026-12-21, comme tous les tickets ; jamais vendus : productId à 0.)
--   * alarm : remplace l'ATTENTE de la recharge gratuite de l'alarme (jamais une immunité en plus : le délai de recharge après le bouclier s'applique toujours) ; `maxPerHour` achats par heure ;
--   * crates : `count` caisses basiques (contenu ALÉATOIRE payant : les chances sont affichées avant l'achat et l'article est masqué et refusé si PolicyService restreint les objets aléatoires payants).
export type Item = {
	id: string,
	order: number,
	productId: number, -- identifiant Roblox du produit (0 = pas encore créé)
	priceRobux: number,
	nameKey: string,
	descKey: string,
	kind: string, -- "alarm" | "crates" | "restore" | "dynamite"
	count: number?,
	maxPerHour: number?,
	random: boolean?, -- contenu aléatoire payant (soumis à PolicyService)
}

Products.Items = {
	{
		id = "dynamite", -- 2026-12-22 : 27 blocs du Gouffre d'un coup, pièces ET Gangues (Pit.Dynamite). Prix aligné sur « 3 caisses » : ~4 Gangues.
		order = 1,
		productId = 3749967232,
		priceRobux = 199,
		nameKey = "shop.item.dynamite",
		descKey = "shop.item.dynamite.desc",
		kind = "dynamite",
		count = 1,
		random = true,
	},
	{
		id = "restoreNow", -- refonte : termine la restauration en cours la plus longue (PitService.finishLongestRestore)
		order = 10,
		productId = 3749967338,
		priceRobux = 29,
		nameKey = "shop.item.restoreNow",
		descKey = "shop.item.restoreNow.desc",
		kind = "restore",
	},
	{
		id = "alarmNow",
		order = 2,
		productId = 3749967340,
		priceRobux = 25,
		nameKey = "shop.item.alarmNow",
		descKey = "shop.item.alarmNow.desc",
		kind = "alarm",
		maxPerHour = 3,
	},
	{
		id = "crates1",
		order = 3,
		productId = 3749967343,
		priceRobux = 99,
		nameKey = "shop.item.crates1",
		descKey = "shop.item.crates.desc",
		kind = "crates",
		count = 1,
		random = true,
	},
	{
		id = "crates3",
		order = 4,
		productId = 3749967346,
		priceRobux = 199,
		nameKey = "shop.item.crates3",
		descKey = "shop.item.crates.desc",
		kind = "crates",
		count = 3,
		random = true,
	},
	{
		id = "crates5",
		order = 5,
		productId = 3749967349,
		priceRobux = 299,
		nameKey = "shop.item.crates5",
		descKey = "shop.item.crates.desc",
		kind = "crates",
		count = 5,
		random = true,
	},
} :: { Item }

-- Potions de chance de SERVEUR : produits répétables qui augmentent la chance de rareté du tapis pour TOUS les joueurs du serveur (le geste est social ; l'acheteur n'a aucun avantage de
-- concurrence sur les autres). Elles s'additionnent en temps (jamais en puissance). Les identifiants valent 0 tant que le produit n'est pas créé : « Bientôt ».
export type Potion = {
	id: string,
	order: number,
	productId: number, -- identifiant Roblox du produit (0 = pas encore créé)
	priceRobux: number,
	nameKey: string,
	minutes: number, -- durée de l'effet
	multiplier: number, -- multiplicateur de la chance de rareté (plafonné par Config/Boosts)
}

Products.Potions = {
	{
		id = "luck15",
		order = 1,
		productId = 3730907488,
		priceRobux = 99,
		nameKey = "shop.potion.luck15",
		minutes = 15,
		multiplier = 2,
	},
	{
		id = "luck60",
		order = 2,
		productId = 3730907564,
		priceRobux = 249,
		nameKey = "shop.potion.luck60",
		minutes = 60,
		multiplier = 2,
	},
} :: { Potion }

-- Un pack ne verse jamais plus que cette part du seuil du Rebirth EN COURS : un pack payant ne saute pas un niveau (audit 2026-11-05).
Products.MaxPackShareOfThreshold = 0.25

-- Garde-fous : un pack ne verse jamais plus que ce plafond (revenu aberrant ou configuration erronée).
Products.MaxPackCoins = 1e12

-- Reçus de produits déjà traités, gardés dans la sauvegarde pour ne jamais verser deux fois le même achat.
Products.ReceiptLogSize = 60

return Products
