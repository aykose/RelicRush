--!strict

-- Boutique Robux : DONNÉES seulement. Une ligne = un article ; ajouter un article = ajouter une ligne (la logique ne change pas).
-- Décision (conseil, 2026-11-02) : boutique « du brief » SANS Fragments contre Robux, sans « Fragments +25 % », sans file prioritaire ; jamais d'immunité au vol.
-- Phase 1 : 4 passes permanents et 2 packs de pièces. Les identifiants Roblox (gamePassId / productId) valent 0 tant que l'article n'est pas créé dans le Creator Dashboard :
-- à 0 l'article s'affiche « Bientôt » et ne peut pas être acheté. Les prix en Robux sont les prix de départ du brief (à ajuster après la bêta).
-- Les passes sont lus par ProductRules ; le serveur (MonetizationService) vérifie la possession, jamais le client.

export type Pass = {
	id: string, -- identifiant interne (clé de sauvegarde : ne jamais le changer)
	order: number,
	gamePassId: number, -- identifiant Roblox du game pass (0 = pas encore créé)
	priceRobux: number, -- affichage seulement : le prix réel est celui du game pass chez Roblox
	nameKey: string,
	descKey: string,
	badge: string, -- texte court du médaillon de la carte
	incomeMultiplier: number?, -- multiplie le revenu (les passes se multiplient entre eux)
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
}

local Products = {}

Products.Passes = {
	{
		id = "income2",
		order = 1,
		gamePassId = 0,
		priceRobux = 499,
		nameKey = "shop.pass.income2",
		descKey = "shop.pass.income2.desc",
		badge = "x2",
		incomeMultiplier = 2,
	},
	{
		id = "slots6",
		order = 2,
		gamePassId = 0,
		priceRobux = 299,
		nameKey = "shop.pass.slots6",
		descKey = "shop.pass.slots6.desc",
		badge = "+6",
		extraSlots = 6,
	},
	{
		id = "offline8",
		order = 3,
		gamePassId = 0,
		priceRobux = 349,
		nameKey = "shop.pass.offline8",
		descKey = "shop.pass.offline8.desc",
		badge = "8 h",
		offlineCapHours = 8,
	},
	{
		id = "vip",
		order = 4,
		gamePassId = 0,
		priceRobux = 799,
		nameKey = "shop.pass.vip",
		descKey = "shop.pass.vip.desc",
		badge = "VIP",
		incomeMultiplier = 1.25,
	},
	{
		id = "speed20",
		order = 5,
		gamePassId = 0,
		priceRobux = 149,
		nameKey = "shop.pass.speed20",
		descKey = "shop.pass.speed20.desc",
		badge = "+20%",
		speedMultiplier = 1.2,
	},
	{
		id = "vaults3",
		order = 6,
		gamePassId = 0,
		priceRobux = 249,
		nameKey = "shop.pass.vaults3",
		descKey = "shop.pass.vaults3.desc",
		badge = "+3",
		extraVaults = 3,
	},
} :: { Pass }

Products.CoinPacks = {
	{
		id = "coinsS",
		order = 1,
		productId = 0,
		priceRobux = 99,
		nameKey = "shop.pack.coinsS",
		minutes = 15,
		minCoins = 2500,
	},
	{
		id = "coinsM",
		order = 2,
		productId = 0,
		priceRobux = 249,
		nameKey = "shop.pack.coinsM",
		minutes = 45,
		minCoins = 8000,
	},
	{
		id = "coinsL",
		order = 3,
		productId = 0,
		priceRobux = 699,
		nameKey = "shop.pack.coinsL",
		minutes = 120,
		minCoins = 24000,
	},
} :: { CoinPack }

-- Garde-fous : un pack ne verse jamais plus que ce plafond (revenu aberrant ou configuration erronée).
Products.MaxPackCoins = 1e12

-- Reçus de produits déjà traités, gardés dans la sauvegarde pour ne jamais verser deux fois le même achat.
Products.ReceiptLogSize = 60

return Products
