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

export type BossDef = {
	id: string,
	nameKey: string,
	health: number, -- pour UN joueur
	speed: number,
	phases: { number }, -- fractions de vie qui déclenchent la phase suivante
	attacks: { BossAttack },
	summonType: string, -- ennemi invoqué par l'attaque « summon »
	summonCount: number,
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
	roomClearHealFraction = 0, -- part des PV max rendue quand une salle de combat est vaincue : 0 = AUCUN soin (décision de l'utilisateur, 2026-11-16) ; les PV ne reviennent que par réanimation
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
	summonType = "scarab",
	summonCount = 3,
	-- Mode B (2026-12-20) : gardien COURT (environ 45 s), une seule phase. 600 -> 360.
	health = 360, -- pour UN joueur. 2026-11-15 : 1000 -> 600 (combat trop long et trop facile) ; les coups font plus mal en échange
	speed = 7,
	phases = { 1 }, -- fractions de vie qui déclenchent la phase suivante (la musique de tension monte) ; une seule phase en mode B
	attacks = {
		{ id = "slam", telegraph = 1.2, damage = 40, radius = 9, cooldown = 5 },
		{ id = "sweep", telegraph = 1.0, damage = 28, radius = 14, cooldown = 7 },
		{ id = "summon", telegraph = 1.5, damage = 0, radius = 0, cooldown = 14 }, -- fait apparaître des scarabées
	} :: { BossAttack },
}

-- Le Conservateur Fantôme : boss de la Fouille CLASSIQUE (Réserves du musée). Même mécanique qu'Anubis (3 attaques annoncées, 2 phases), un peu moins de vie : la
-- Classique est la Fouille des Rebirths 0 à 9. Il invoque des bustes animés. Valeurs PROVISOIRES.
local curator: BossDef = {
	id = "curator",
	nameKey = "combat.boss.curator",
	health = 300, -- 2026-11-15 : 800 -> 480 (même raison qu'Anubis) ; mode B (2026-12-20) : gardien court, 480 -> 300
	speed = 7,
	phases = { 1 }, -- une seule phase en mode B
	attacks = {
		{ id = "slam", telegraph = 1.3, damage = 32, radius = 8, cooldown = 5 }, -- coup de canne
		{ id = "sweep", telegraph = 1.1, damage = 24, radius = 13, cooldown = 7 }, -- grand cadre balayé
		{ id = "summon", telegraph = 1.5, damage = 0, radius = 0, cooldown = 14 }, -- réveille des bustes
	},
	summonType = "bust",
	summonCount = 3,
}

-- Tous les boss, par identifiant (BossAI lit celui de l'ennemi qu'il pilote ; Digs.bossId en désigne un).
Combat.Bosses = {
	[Combat.Boss.id] = Combat.Boss,
	[curator.id] = curator,
} :: { [string]: BossDef }

-- Chaque boss est AUSSI un ennemi de la liste (même réplication, même détection de coups, mêmes dégâts reçus) : seul son comportement diffère (BossAI).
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
table.insert(Combat.Enemies, {
	id = curator.id,
	nameKey = curator.nameKey,
	health = curator.health,
	speed = curator.speed,
	damage = 0,
	attackRange = 0,
	attackInterval = 0,
	windup = 0,
	size = Vector3.new(5, 11, 3.5),
	color = Color3.fromRGB(205, 195, 170),
	boss = true,
})

-- Ennemis de la Fouille CLASSIQUE : des pièces du musée qui s'animent. Plus doux que ceux d'Égypte (la Classique est la Fouille des Rebirths 0 à 9). Formes provisoires
-- (couleur + taille) en attendant leurs modèles 3D. PROVISOIRES.
table.insert(Combat.Enemies, {
	id = "bust",
	nameKey = "combat.enemy.bust",
	health = 22,
	speed = 12,
	damage = 5,
	attackRange = 3,
	attackInterval = 1.3,
	windup = 0.55,
	size = Vector3.new(1.8, 2.6, 1.8),
	color = Color3.fromRGB(226, 220, 204),
})
table.insert(Combat.Enemies, {
	id = "armor",
	nameKey = "combat.enemy.armor",
	health = 55,
	speed = 8,
	damage = 11,
	attackRange = 4,
	attackInterval = 1.8,
	windup = 0.6,
	size = Vector3.new(2.6, 5.6, 1.8),
	color = Color3.fromRGB(150, 158, 170),
})
table.insert(Combat.Enemies, {
	id = "statue",
	nameKey = "combat.enemy.statue",
	health = 120,
	speed = 5.5,
	damage = 17,
	attackRange = 5,
	attackInterval = 2.4,
	windup = 0.9,
	size = Vector3.new(3.4, 7, 2.2),
	color = Color3.fromRGB(236, 232, 224),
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
-- Vagues de la Fouille CLASSIQUE (une par salle de combat, dans l'ordre des rangs de combat) : plus douces que celles d'Égypte.
Combat.ClassicWaves = {
	{ { type = "bust", count = 3 } },
	{ { type = "bust", count = 3 }, { type = "armor", count = 1 } },
	{ { type = "bust", count = 3 }, { type = "armor", count = 2 }, { type = "statue", count = 1 } },
} :: { { { type: string, count: number } } }
Combat.ClassicTutorialWaves = {
	{ { type = "bust", count = 2 } },
} :: { { { type: string, count: number } } }

Combat.TutorialWaves = {
	{ { type = "scarab", count = 2 } },
} :: { { { type: string, count: number } } }
Combat.TutorialHealthFactor = 0.3

Combat.Expedition = {
	durationSeconds = 360, -- 6 minutes AU PLUS. Mode B (2026-12-20) : une Fouille dure environ 5 min (avant : 5 à 8 min, limite 8)
	maxPlayers = 4,
	arenas = 3, -- pool d'arènes (un serveur de 11 joueurs = 2 groupes de 4 + 3 joueurs ; 3 arènes suffisent)
	reconnectSeconds = 60, -- une place est gardée si le joueur se reconnecte
	cooldownSeconds = 1800, -- délai entre deux expéditions par la Faille (30 min ; seulement si Settings.Features.riftEntry). Plus de tickets depuis le 2026-12-21
	-- Ménage du 2026-12-21 (docs/PLAN_TOMBEAUX.md, étape 2) : les tickets de fouille sont supprimés. Ceux qui restent dans une sauvegarde sont
	-- convertis en Fragments à la connexion, à ce taux (environ une Fouille : victoire 40, défaite 10).
	legacyTicketFragments = 25,
	leaveCountsAfterSeconds = 60, -- quitter une expédition APRÈS ce délai compte comme terminée pour celui qui part (ni gratuite ni délai évités)
	groupTimeoutMargin = 90, -- marge de sécurité au-delà de la durée : un groupe plus vieux est libéré d'office
	minPlayersToStart = 1, -- l'expédition solo est possible
	queueWaitSeconds = 20, -- attente maximale de la file anonyme avant de partir avec le groupe déjà formé
}

return Combat
