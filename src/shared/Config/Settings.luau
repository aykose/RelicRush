--!strict

-- Réglages généraux de l'étape 1. Aucune logique ici.

local Settings = {}

Settings.Conveyor = {
	spawnInterval = 6, -- secondes entre deux reliques
	travelTime = 40, -- secondes pour parcourir le tapis
	buyRange = 14, -- distance max (studs) joueur - relique pour acheter ; le client ne propose que ce qui est dans cette portée
	buyTolerance = 2, -- marge de latence ajoutée côté serveur seulement (ping : la relique et le joueur ont bougé)
	buyCooldown = 0.25, -- secondes minimum entre deux demandes d'achat d'un même joueur
}

Settings.Museum = {
	count = 12, -- musées préconstruits attendus dans Workspace.Museums
	sellRate = 0.5, -- part du prix de base rendue à la vente d'une relique (jamais la valeur d'une mutation)
	unsellableFromOrder = 5, -- les raretés d'ordre >= 5 (Légendaire et plus) ne se vendent pas
	sellCooldown = 1.5, -- secondes entre deux ventes d'un même joueur
	sellHold = 1.5, -- secondes de maintien sur le socle pour vendre (c'est la confirmation)
	homeCooldown = 3, -- secondes entre deux téléportations « Maison » d'un même joueur
	startingSlots = 6,
	maxSlots = 30,
}

Settings.Economy = {
	startingCoins = 500, -- de quoi acheter deux Communes pour démarrer
	tickInterval = 1, -- secondes entre deux versements de revenu
	offlineCapHours = 2, -- plafond du revenu hors ligne (8 avec le pass, plus tard)
}

Settings.Data = {
	schemaVersion = 1,
	storeName = "PlayerData_v1",
	autosaveInterval = 60, -- secondes
}

return Settings
