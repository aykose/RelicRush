--!strict

-- Données du combat des Fouilles d'Égypte (version MINIMALE). Aucune logique ici : ajouter un ennemi, un pouvoir ou une salle = ajouter des
-- lignes. Toutes les valeurs sont PROVISOIRES, à régler avec le prototype (1 joueur, 1 salle) puis l'équilibrage. Le serveur est seul juge des
-- dégâts, des soins et du butin ; le client n'affiche que ce qu'on lui réplique.

export type EnemyType = {
	id: string,
	nameKey: string,
	health: number, -- points de vie pour UN joueur dans le groupe (voir Scaling)
	speed: number, -- studs par seconde
	damage: number, -- dégâts par coup
	attackRange: number, -- portée du coup, studs
	attackInterval: number, -- secondes entre deux coups
	windup: number, -- secondes d'annonce avant le coup (le joueur peut esquiver)
	size: Vector3, -- forme provisoire avant les modèles Blender
	color: Color3,
	boss: boolean?, -- le boss est piloté par BossAI (ses coups sont ses attaques annoncées), pas par la poursuite des ennemis ordinaires
}

export type Power = {
	id: string,
	nameKey: string,
	cooldown: number, -- secondes
	radius: number, -- zone autour du joueur, studs
	damage: number, -- dégâts aux ennemis dans la zone
	heal: number, -- soins aux joueurs dans la zone (le lanceur compris)
}

export type BossAttack = {
	id: string,
	telegraph: number, -- secondes d'annonce visible avant l'impact
	damage: number,
	radius: number,
	cooldown: number, -- secondes entre deux attaques de ce type
}

local Combat = {}

-- Le joueur : santé partagée en « cœurs » à l'affichage (la santé réelle est en points), attaque automatique au contact, esquive à délai fixe.
Combat.Player = {
	maxHealth = 140, -- conseil 2026-11-05 : 100 PV ne tenaient pas face à ~600 de dégâts bruts sur les 3 vagues (victoire solo ~15 %)
	attackDamage = 10,
	attackInterval = 0.8, -- secondes entre deux coups automatiques
	attackRange = 6, -- studs
	attackHalfAngle = 70, -- degrés de part et d'autre du regard : un cône de 140° devant soi
	dodgeDistance = 11, -- studs parcourus par l'esquive (déplacement fait par le SERVEUR)
	dodgeDuration = 0.25, -- secondes
	dodgeCooldown = 1.0, -- 1,5 s ne couvrait qu'un coup sur 3 ou 4
	dodgeInvulnerability = 0.35, -- secondes sans dégâts après le début de l'esquive
	reviveSeconds = 3, -- temps de maintien d'un coéquipier à côté d'un joueur KO
	reviveRange = 7, -- studs
	reviveHealthFraction = 0.5, -- santé rendue à la réanimation
	roomClearHealFraction = 0.4, -- part des PV max rendue à chaque joueur debout quand une salle de combat est vaincue (il n'y a pas de régénération passive)
	downedSeconds = 30, -- au bout de ce temps, un joueur KO non relevé est retiré de l'expédition (sans perte)
}

-- Le pouvoir d'une relique équipée (fixe pour le prototype ; l'équipement d'une relique du musée viendra après). La rareté changera l'EFFET,
-- jamais les dégâts bruts : pas de pay-to-win.
Combat.Powers = {
	{ id = "pulse", nameKey = "combat.power.pulse", cooldown = 8, radius = 12, damage = 25, heal = 0 },
	{ id = "mend", nameKey = "combat.power.mend", cooldown = 12, radius = 14, damage = 0, heal = 30 },
} :: { Power }

Combat.Enemies = {
	{
		id = "scarab",
		nameKey = "combat.enemy.scarab",
		health = 20,
		speed = 14,
		damage = 5,
		attackRange = 3,
		attackInterval = 1.2,
		windup = 0.5, -- 0,3 s était inférieur à un temps de réaction mobile (coup inesquivable)
		size = Vector3.new(1.6, 1, 2),
		color = Color3.fromRGB(40, 110, 90),
	},
	{
		id = "mummy",
		nameKey = "combat.enemy.mummy",
		health = 60,
		speed = 8,
		damage = 12,
		attackRange = 4,
		attackInterval = 1.8,
		windup = 0.6,
		size = Vector3.new(2.4, 5.5, 1.6),
		color = Color3.fromRGB(205, 192, 160),
	},
	{
		id = "heavyMummy",
		nameKey = "combat.enemy.heavyMummy",
		health = 140,
		speed = 6,
		damage = 20,
		attackRange = 5,
		attackInterval = 2.4,
		windup = 0.9,
		size = Vector3.new(3.4, 7, 2.2),
		color = Color3.fromRGB(150, 135, 105),
	},
} :: { EnemyType }

-- Anubis : 3 attaques ANNONCÉES (zone visible pendant le temps d'annonce), à phases.
Combat.Boss = {
	id = "anubis",
	nameKey = "combat.boss.anubis",
	health = 1000, -- pour UN joueur (1 500 : 96 s de frappe sans erreur en solo)
	speed = 7,
	phases = { 1, 0.5 }, -- fractions de vie qui déclenchent la phase suivante (la musique de tension monte)
	attacks = {
		{ id = "slam", telegraph = 1.2, damage = 25, radius = 9, cooldown = 5 },
		{ id = "sweep", telegraph = 1.0, damage = 18, radius = 14, cooldown = 7 },
		{ id = "summon", telegraph = 1.5, damage = 0, radius = 0, cooldown = 14 }, -- fait apparaître des scarabées
	} :: { BossAttack },
}

-- Le boss est AUSSI un ennemi de la liste (même réplication, même détection de coups, mêmes dégâts reçus) : seul son comportement diffère (BossAI).
table.insert(Combat.Enemies, {
	id = Combat.Boss.id,
	nameKey = Combat.Boss.nameKey,
	health = Combat.Boss.health,
	speed = Combat.Boss.speed,
	damage = 0,
	attackRange = 0,
	attackInterval = 0,
	windup = 0,
	size = Vector3.new(6, 12, 4),
	color = Color3.fromRGB(35, 35, 60),
	boss = true,
})

-- Difficulté selon le nombre de joueurs : points de vie multipliés par (1 + hpPerExtraPlayer x (joueurs - 1)), nombre d'ennemis idem.
Combat.Scaling = {
	hpPerExtraPlayer = 0.75, -- 0,6 : une équipe de 4 faisait x4 les dégâts pour x2,8 la vie (trop facile)
	countPerExtraPlayer = 0.5,
	maxEnemiesPerGroup = 8, -- plafond simultané par groupe (performance)
}

-- Vagues de l'expédition (version minimale, avant le boss) : chaque vague est une liste { type, count } pour UN joueur ; le nombre est adapté au groupe
-- (CombatRules.enemyCount) et plafonné en simultané. PROVISOIRE.
Combat.Waves = {
	{ { type = "scarab", count = 4 } },
	{ { type = "scarab", count = 3 }, { type = "mummy", count = 2 } },
	{ { type = "scarab", count = 4 }, { type = "mummy", count = 2 }, { type = "heavyMummy", count = 1 } },
} :: { { { type: string, count: number } } }

-- Faille d'ENTRAÎNEMENT (tutoriel) : une seule salle de combat avec peu d'ennemis, et tous les ennemis (gardien compris) ont une fraction de leur vie normale.
Combat.TutorialWaves = {
	{ { type = "scarab", count = 2 } },
} :: { { { type: string, count: number } } }
Combat.TutorialHealthFactor = 0.3

Combat.Expedition = {
	durationSeconds = 480, -- 8 minutes AU PLUS (décision de l'utilisateur : une expédition dure de 5 à 8 minutes)
	maxPlayers = 4,
	arenas = 3, -- pool d'arènes (un serveur de 11 joueurs = 2 groupes de 4 + 3 joueurs ; 3 arènes suffisent)
	reconnectSeconds = 60, -- une place est gardée si le joueur se reconnecte
	cooldownSeconds = 1800, -- délai entre deux expéditions (30 min) ; un ticket permet de l'ignorer
	leaveCountsAfterSeconds = 60, -- quitter une expédition APRÈS ce délai compte comme terminée pour celui qui part (ni gratuite ni délai évités)
	groupTimeoutMargin = 90, -- marge de sécurité au-delà de la durée : un groupe plus vieux est libéré d'office
	minPlayersToStart = 1, -- l'expédition solo est possible
	queueWaitSeconds = 20, -- attente maximale de la file anonyme avant de partir avec le groupe déjà formé
}

return Combat
