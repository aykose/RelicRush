--!strict

-- Réglages généraux de l'étape 1. Aucune logique ici.

local Settings = {}

Settings.Conveyor = {
	spawnInterval = 6, -- secondes entre deux reliques
	bazaarSpawnInterval = 20, -- refonte : quand le Gouffre est actif (Features.pit), le tapis devient le Bazar et ne sort plus qu'une offre toutes les 20 s
	travelTime = 45, -- secondes pour parcourir le tapis (40 avec le tapis droit ; 45 avec l'anneau agrandi pour ne pas aller trop vite)
	buyRange = 14, -- distance max (studs) joueur - relique pour acheter ; le client ne propose que ce qui est dans cette portée
	buyTolerance = 2, -- marge de latence ajoutée côté serveur seulement (ping : la relique et le joueur ont bougé)
	buyCooldown = 0.25, -- secondes minimum entre deux demandes d'achat d'un même joueur
	-- Le tapis est un ANNEAU (décision de l'utilisateur, 2026-11-05) : les reliques en font presque le tour (arcDegrees) en travelTime secondes. Le décor (tools/studio/build_conveyor.luau)
	-- et la formule de position (ConveyorPath) lisent les mêmes valeurs. Rayon 55 : arc de ~326 studs (le tapis droit faisait 104) ; la Faille des Fouilles est posée AU CENTRE de l'anneau.
	-- Départ au HASARD (analyse du 2026-11-14, inconvénient n° 7) : chaque relique apparaît à un angle tiré par le SERVEUR. DÉSACTIVÉ le 2026-11-15 (« bug du tapis », signalé par l'utilisateur) : les
	-- reliques surgissaient et disparaissaient en plein milieu de l'anneau, loin du vide du décor (départ et arrivée, avec leurs poteaux), ce qui se lisait comme un défaut. Départ FIXE : elles
	-- apparaissent au vide du nord et disparaissent au même endroit après le tour (arcDegrees). Mettre true pour rétablir le départ au hasard.
	randomStart = false,
	speedPassBeltMargin = 10, -- le pass Vitesse est coupé jusqu'à buyRange + cette marge (studs) autour de l'anneau du tapis : aucun avantage de vitesse pour atteindre les reliques
	newestWingShare = 0.7, -- le tapis tire l'Aile la plus récente à 70 % (les autres se partagent 30 %) : une relique précise de la dernière Aile n'a plus ses chances divisées par deux
	ring = {
		centerX = 0,
		centerZ = 0,
		radius = 55,
		startAngleDeg = -90, -- départ au point (0, -rayon) ; l'angle croît dans le sens trigonométrique (x = cos, z = sin)
		arcDegrees = 340, -- on laisse un trou de 20 degrés entre l'arrivée et le départ
		height = 4.55, -- hauteur du CENTRE de la relique au-dessus du sol (3,5 + 1,05 : reliques du tapis x1,35, RelicModels.beltScale ; le bas reste au même niveau)
	},
}

-- Interface : « plates » = les menus (Boutique, Catalogue, Pass de Saison, Rebirth) s'ouvrent en marchant sur une plaque au sol dans le musée ; « buttons » = anciens boutons du HUD.
Settings.UI = {
	menuMode = "plates",
	-- Écran d'explication de la première Fouille d'une Aile : le bouton « Compris » reste bloqué ce temps (secondes), pour que le joueur lise.
	digIntroLockSeconds = 6,
	-- Recul maximal de la caméra sous la surface du Gouffre (studs) : elle reste dans le puits au lieu de passer dans la roche (PitView).
	pitCameraZoom = 9,
	-- Doigt sur l'écran dans le Gouffre (bug du 2026-12-22 : tourner la caméra tapait un bloc). Un doigt qui glisse de plus de
	-- touchDragPixels est un mouvement de caméra (jamais un coup) ; un doigt immobile creuse en continu après touchHoldSeconds ;
	-- un appui bref et immobile donne un seul coup. Règles : ToolRules.touchDig.
	touchDragPixels = 14,
	touchHoldSeconds = 0.15,
	welcomeBackMinCoins = 1000, -- gain hors ligne à partir duquel l'écran « Bon retour » remplace le simple message
	-- Paliers de revenu (pièces par seconde) fêtés par un message quand on les franchit pour la première fois de la session. Une ligne de plus = un palier de plus.
	incomeMilestones = {
		10,
		25,
		50,
		100,
		250,
		500,
		1000,
		2500,
		5000,
		10000,
		25000,
		50000,
		100000,
		250000,
		500000,
		1000000,
	} :: { number },
	buyPopSeconds = 2.4, -- durée du message de retour d'achat
	coinOfferSeconds = 6, -- durée du bouton « Pack de pièces » proposé après un achat refusé faute de pièces
	coinOfferEvery = 120, -- secondes minimum entre deux propositions
}

-- Réserve du musée (2026-12-22, ReserveRules) : stockage hors vitrine, sans revenu, jamais volé.
Settings.Reserve = {
	maxEntries = 1000, -- plafond TECHNIQUE (la Réserve est « illimitée » pour le joueur) : au-delà, ranger est refusé ; une relique gagnée n'est jamais refusée
	actionCooldown = 0.4, -- secondes entre deux actions de Réserve d'un même joueur
}

Settings.Museum = {
	count = 11, -- musées de JOUEURS préconstruits attendus dans Workspace.Museums (11 joueurs max par serveur) ; le 12e musée (attribut Services = true) est le lieu des Services du musée
	sellRate = 0.5, -- part du prix de base rendue à la vente d'une relique (jamais la valeur d'une mutation)
	sellCooldown = 1.5, -- secondes entre deux ventes d'un même joueur
	sellHold = 1.5, -- secondes de maintien sur le socle pour vendre (c'est la confirmation)
	sellHoldPrecious = 2.5, -- maintien plus long pour vendre une Légendaire ou plus, ou une relique mutée (toutes se vendent depuis 2026-12-22 : pas de vente par mégarde)
	preciousFromOrder = 5, -- ordre de rareté à partir duquel une relique est « précieuse » (Légendaire)
	homeCooldown = 3, -- secondes entre deux téléportations « Maison » d'un même joueur
	startingSlots = 6,
	slotsPerFloor = 6, -- un ÉTAGE = 6 socles ; dès qu'un étage est plein, le suivant est construit (MuseumLayout, MuseumService.ensurePedestals)
	maxFloors = 6, -- 6 étages au maximum
	floorHeight = 21, -- hauteur d'un étage (studs, déjà à l'échelle des musées) : murs de 18,9 + dalle de 1,4 + un peu d'air
	-- Escalier d'un étage à l'autre (MuseumService) : `steps` marches de `tread` studs de profondeur sur `width` de large, qui montent de floorHeight ; `landing` = palier à chaque bout ;
	-- `holeFromStep` = première marche dont la tête toucherait la dalle du dessus (la trouée commence là). 20 marches de 1,05 : franchissables à pied, y compris sur téléphone.
	stairs = { steps = 20, tread = 2, width = 8.5, landing = 5, holeFromStep = 14 },
	maxSlots = 36, -- maximum absolu = 6 étages de 6 : 24 par les Rebirths, +6 du passe Vitrines, +6 réservés à l'abonnement (pas encore en vente) ; les ajouts futurs se feront en longueur
	freeMaxSlots = 24, -- maximum SANS passe : les Rebirths donnent des vitrines jusqu'à ce plafond (R9) ; le passe Vitrines +6 (299 R$) ajoute ses 6 vitrines au-dessus pour toujours (avant, il devenait inutile dès le R9-R12)
	-- Échelle des musées de joueurs (2026-11-13, « adapte la taille du musée et des piliers ») : sol, murs, piliers de façade, socles, coffres et apparition sont agrandis dans la place par
	-- tools/studio/scale_player_museums.luau ; les reliques gardent leur grande taille (RelicModels.beltScale) dans les vitrines. Les distances liées aux socles suivent (Steal.range, Vault.moveRange)
	-- et MuseumLayout multiplie ses positions. 1 = taille d'origine.
	scale = 1.35,
	baseFloorDepth = 38, -- profondeur du sol d'ORIGINE (échelle 1) : MuseumLayout est exprimé dans ce repère ; un sol allongé (tools/studio/extend_player_museums.luau) déplace son centre, le serveur compense
	-- Façade qui suit les étages (FacadeRules, 2026-12-22) : hauteurs dans le repère du sol de la place (dessinée pour 2 niveaux).
	facade = {
		designFloors = 2, -- niveaux pour lesquels la façade de la place est dessinée
		groundTop = 19.6, -- haut des murs du rez-de-chaussée
		designTop = 42.5, -- haut du bandeau du 2e niveau (bas de la corniche)
		upperFrom = 19.5, -- une pièce qui commence ici ou plus haut appartient au bandeau du 2e niveau
		crownFrom = 42.4, -- ... ou à la couronne (corniche, fronton) si elle commence ici ou plus haut
		shaftSlack = 6, -- un fût de colonne finit à moins de ça sous la couronne
		frontScale = 0.77, -- largeur de la façade avant par rapport à la place (75,6 -> 58 studs) : laisse un passage entre deux musées
		vaultDepth = 3, -- au-delà du mur du fond de plus de ça : salle des coffres (ne monte pas)
	},
	-- Toit des musées de joueurs (MuseumService.buildRoof, 2026-12-28) : `rise` = hauteur du faîte au-dessus du plafond.
	roof = {
		rise = 9,
		color = Color3.fromRGB(122, 30, 42), -- bordeaux de l'Aile Classique
		trim = Color3.fromRGB(232, 182, 76), -- or
		ceiling = Color3.fromRGB(242, 230, 208), -- ivoire
	},
}

-- Salle de coffres (tranche 2c). Les coffres sont des socles numérotés vaultBase + 1, + 2... (la vitrine 1..30 n'est jamais confondue
-- avec un coffre). Un coffre n'est jamais volable et rapporte vaultIncomeRate du revenu de la relique.
Settings.Vault = {
	vaultBase = 100, -- numéro de socle du coffre n = vaultBase + n
	startingVaults = 2, -- coffres au départ (le pass Coffres +3 en ajoutera, étape 4)
	maxVaults = 5, -- nombre de socles construits dans la salle (2 + 3 du pass)
	incomeRate = 0.5, -- part du revenu d'une relique en coffre
	moveCooldown = 20, -- secondes entre deux déplacements vitrine <-> coffre d'un même joueur (anti-esquive d'un vol), SEULEMENT pendant la Nuit des Voleurs et sa minute d'alerte (2026-12-22)
	moveRange = 8 * Settings.Museum.scale, -- distance max joueur - socle, vérifiée par le serveur (8 studs à l'échelle 1 ; suit l'échelle des musées)
	moveHold = 1.5, -- secondes de maintien (confirmation côté client)
}

-- Rebirth (étape 3). Les seuils de pièces et les reliques exigées vivent dans Config/Rebirth ; chaque Rebirth : +8 % de revenu permanent, +2 vitrines, un cosmétique.
-- Reset des pièces, des reliques et de la Réserve sous la rareté gardée (keepByLevel), en vitrine comme en coffre, sauf les reliques exigées. Valeurs à régler après un
-- test chronométré (cible : Rebirth 1 en 30 à 40 min).
Settings.Rebirth = {
	incomeBonus = 0.08, -- par Rebirth, additif : revenu x (1 + 0,08 x niveau) = x3,4 au niveau 30 (option C du conseil, 2026-11-04)
	slotsPerRebirth = 2,
	keepFromOrder = 5, -- sans niveau connu : les raretés d'ordre >= 5 (Légendaire et plus) survivent au Rebirth
	-- Ce qui survit selon le Rebirth QU'ON FAIT (retour du propriétaire, 2026-12-22 : « R1 les Épiques et + sont conservées, R5 les Légendaires
	-- et + ») : la dernière ligne dont `fromLevel` <= niveau s'applique. Vaut pour le musée ET la Réserve.
	keepByLevel = {
		{ fromLevel = 1, order = 4 }, -- Rebirth 1 à 4 : Épique et plus
		{ fromLevel = 5, order = 5 }, -- Rebirth 5 et plus : Légendaire et plus
	},
	cooldown = 5, -- secondes entre deux demandes d'un même joueur
	maxLevel = 100, -- plafond du niveau (évite tout dépassement numérique) ; le jouable est limité par les lignes de Config/Rebirth
}

-- Vol (étape 2). Valeurs du brief : maintien 3 s, port 90 s à -20 % de vitesse, 3 vols / 10 min par voleur, 3 min de
-- protection après un vol, aucun vol sur un joueur avec moins de 10 min de jeu, 90 s de protection à l'arrivée.
Settings.Steal = {
	holdSeconds = 3, -- maintien devant la vitrine
	holdTolerance = 0.4, -- marge de latence côté serveur sur la durée du maintien
	range = 8 * Settings.Museum.scale, -- distance max voleur - socle (studs), vérifiée par le serveur (8 à l'échelle 1 ; suit l'échelle des musées : socles plus larges)
	attemptMaxAge = 10, -- un maintien commencé il y a plus longtemps est invalide
	carrySeconds = 90, -- temps pour ramener la relique à son musée
	carrySpeedFactor = 0.8, -- vitesse du voleur pendant le port (-20 %)
	minCarrySeconds = 5, -- temps de port minimum avant une livraison (pas de saisie-livraison instantanée)
	maxBeginsPerMinute = 6, -- maintiens commencés par minute et par voleur (un maintien abandonné consomme aussi)
	maxPerWindow = 3, -- vols maximum par voleur...
	windowSeconds = 600, -- ...par fenêtre de 10 minutes
	protectionAfterTheft = 180, -- secondes de protection de la victime après un vol réussi
	newPlayerMinutes = 10, -- minutes de jeu cumulées avant de pouvoir être volé
	arrivalProtection = 90, -- secondes de protection à l'arrivée sur le serveur
	sweepInterval = 0.25, -- secondes entre deux contrôles des vols en cours
}

-- Garde de mouvement (étape 2d). La position d'un personnage vient du client : le serveur mesure donc lui-même la vitesse
-- HORIZONTALE réelle, uniquement pour les joueurs concernés par un vol (voleurs en maintien ou en port, victimes pendant un
-- port, joueurs étourdis). Une violation ramène le joueur à sa dernière position valide et annule le vol.
Settings.Guard = {
	stepInterval = 0.25, -- secondes entre deux échantillons
	windowSeconds = 1, -- durée d'une fenêtre de mesure (lisse la gigue du réseau)
	speedTolerance = 1.6, -- distance permise = vitesse attendue x durée x ce facteur...
	slack = 6, -- ...+ cette marge en studs (rafales de paquets, pentes, chutes de plateforme)
	stunDrift = 2, -- un joueur étourdi qui s'éloigne de plus de cette distance est ramené
	suspiciousSeconds = 3, -- après une violation : ni vol, ni filet, ni achat pendant ce délai
	severeFactor = 2, -- distance >= ce facteur x la limite : saut net (téléport), jamais un simple retard réseau
	longWindowSeconds = 5, -- fenêtre longue : détecte une vitesse truquée maintenue juste sous la limite courte
	longTolerance = 1.25, -- tolérance de la fenêtre longue (plus serrée : la gigue s'y moyenne)
	strikeSeconds = 10, -- deux dépassements « modérés » dans ce délai valent une violation
	teleportGrace = 1, -- après une téléportation du serveur : paquets clients en retard rejetés, la référence reste la destination SERVEUR
}

-- Défense (étape 2b). Filet : toucher le voleur rend la relique et l'étourdit. Alarme : bouclier contre le vol, gratuit
-- toutes les 20 min, sinon payé en pièces (une minute de revenu, minimum 100). Jamais une immunité vendue en Robux.
Settings.Net = {
	range = 10, -- distance max victime - voleur (studs), vérifiée par le serveur (généreuse : latence)
	cooldown = 1.5, -- secondes entre deux coups de filet d'un même joueur
	stunSeconds = 3, -- durée de l'étourdissement du voleur touché
}

Settings.Alarm = {
	durationSeconds = 60, -- durée du bouclier
	freeRechargeSeconds = 1200, -- une activation gratuite toutes les 20 minutes
	priceSeconds = 60, -- prix payant = revenu par seconde x cette durée...
	minPrice = 100, -- ...avec ce minimum
	cooldownAfterSeconds = 180, -- après la fin du bouclier, aucune réactivation (gratuite ou payante) pendant ce délai
	cooldown = 1, -- secondes entre deux demandes d'un même joueur
}

Settings.Economy = {
	startingCoins = 500, -- de quoi acheter deux Communes pour démarrer
	tickInterval = 1, -- secondes entre deux versements de revenu
	offlineCapHours = 2, -- plafond du revenu hors ligne au maximum (8 avec le pass)
	offlineBaseHours = 1.5, -- plafond hors ligne au Rebirth 0 (0,5 avant l'analyse du 2026-11-14 : un joueur qui revient le lendemain doit sentir que son musée a travaillé)
	offlineHoursPerRebirth = 0.05, -- + cette part par niveau de Rebirth, jusqu'à offlineCapHours (atteint au Rebirth 10)
}

-- Bonus d'amis (brief) : +10 % de revenu par ami présent dans le même serveur, plafonné à +50 % (5 amis). Appliqué par FriendService, affiché dans le HUD.
Settings.Social = {
	friendBonusPerFriend = 0.1,
	friendBonusMax = 0.5,
}

-- Interrupteurs : désactiver une fonctionnalité sans toucher au reste du jeu (ex. si les Fouilles posent problème après un lancement).
Settings.Features = {
	expeditions = true, -- Fouilles de combat
	-- Entrée des Fouilles par la Faille de la plaza (docs/PLAN_TOMBEAUX.md, décision du 2026-12-20) : false = on n'entre QUE par le Tombeau, au fond
	-- du Gouffre ; le portail est retiré de la plaza et la Faille d'entraînement sort du tutoriel. true = ancien comportement.
	riftEntry = false,
	-- Refonte 2026-12-19 (docs/REFONTE_2026-12-19.md) : le vol n'est permis que pendant la Nuit des Voleurs (4 min par heure, Config/Social2.Heist).
	-- false = ancien comportement (vol permis tout le temps, avec les protections habituelles).
	heistNight = true,
	-- Le Gouffre (R1 de la refonte) : services et décor encore à construire en Studio. Laisser false tant que PitService n'est pas branché.
	pit = true,
	-- Parrainage (refonte, section 8) : bouton « Inviter » et relique Rare pour le parrain et l'invité après 5 min de jeu ensemble (ReferralService).
	referral = true,
	-- Échange direct entre deux joueurs du serveur (refonte, section 9 ; TradeService + TradeUI). Refait et testé à deux clients le 2026-12-29 (tools/studio/duo_server.luau). COUPÉ jusqu'au 3 janvier : ni bouton, ni fenêtre, ni demande acceptée. Mettre true ce jour-là, puis publier.
	trade = false,
	-- Marché du serveur (MarketService + MarketUI). Activé le 2026-12-22 après le test à deux clients (tools/studio/duo_server.luau).
	-- 2026-12-22 : branché à la Réserve (vente depuis la Réserve, acheteur au musée plein -> sa Réserve) ; achat en deux touchers.
	market = true,
	secretWing = true, -- Aile Secrète : cachettes et récompenses d'Aile finie (SecretService, Config/SecretWing)
	clubs = false, -- Clubs (ClubService, ClubUI) : finis, à allumer le 10 janvier (date annoncée)
	codes = true, -- codes cadeaux en nombre limité (CodeService, docs/CODES.md)
}

-- Outils de TEST, actifs uniquement dans Studio (RunService:IsStudio) : jamais dans le vrai jeu.
Settings.Dev = {
	freshStudioProfile = true, -- Studio SEULEMENT : chaque Play repart d'un profil vierge (avancée remise à zéro pour tester) ; mettre false pour garder la progression entre deux Play. Sans effet en production.
	studioFragments = 0, -- Fragments garantis au chargement du profil de test (Studio seulement ; mettre par exemple 2000 pour tester les caisses et la pitié sans jouer des expéditions)
	studioTombAfterTutorial = false, -- Studio SEULEMENT : le Tombeau s'ouvre dès que le joueur finit le tutoriel (pour le tester sans creuser tout le fond)
	studioPickaxe = 1, -- Studio SEULEMENT : niveau de pioche garanti au chargement du profil de test (1 = vrai début ; 12 = pioche max, Config/Tools)
	studioRebirths = 0, -- niveau de Rebirth garanti au chargement du profil de test (Studio seulement) : 0 = vrai début de partie ; mettre 10 pour débloquer l'Aile Égypte et la voir en jeu
	studioAbsentDays = 0, -- Studio SEULEMENT : simule une absence de N jours au chargement du profil (dernière récompense quotidienne réclamée il y a N + 1 jours), pour tester le « Bon retour » ; 0 = aucune
	startEvent = "", -- Studio SEULEMENT : id d'un événement de serveur à lancer dès le démarrage (« meteorShower », « goldenHour »), pour le voir sans attendre ; "" = aucun
	startEventSeconds = 900, -- durée de cet événement de test (secondes)
	startEventDelay = 0, -- attente avant son démarrage (secondes) : le temps de voir la scène AVANT le début
	studioPlayTime = 0, -- Studio SEULEMENT : temps de jeu cumulé garanti au chargement (secondes), pour tester l'Échange et le Marché (30 min minimum) ; 0 = vrai début
}

-- Matchmaking par niveau de Rebirth (MatchmakingService) : un serveur = un palier (nombre d'Ailes débloquées).
Settings.Matchmaking = {
	enabled = true,
	roomSize = 11, -- joueurs maximum par serveur (11 musées de joueurs + 1 musée de services)
	heartbeatSeconds = 30, -- l'annonce d'un serveur est rafraîchie à ce rythme
	roomTtlSeconds = 90, -- une annonce plus vieille est ignorée (serveur disparu)
}

Settings.Data = {
	schemaVersion = 1,
	storeName = "PlayerData_v5", -- v5 = REMISE À ZÉRO de tous les comptes (2026-12-28, demande du propriétaire avant les pubs ; v4 le 2026-12-24, v3 le 2026-12-21, v2 le 2026-11-04) ; les anciennes données restent sous leur nom (rien n'est effacé : revenir à l'ancien nom les rend)
	autosaveInterval = 60, -- secondes
}

return Settings
