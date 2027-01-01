# Journal des décisions

> **Décisions en vigueur (2026-12-24)** : lire ce tableau d'abord ; le reste est le journal chronologique (certaines entrées anciennes sont REMPLACÉES, voir la colonne de droite).
>
> | Sujet | En vigueur | Remplace |
> | --- | --- | --- |
> | Joueurs / musées | 11 joueurs ; 11 musées de joueurs + 1 musée de Services | 12 joueurs / 12 musées |
> | Cœur du jeu | Le Gouffre au centre : creuser, restaurer, exposer (2026-12-19) | acheter sur le tapis |
> | Fouilles | Entrée par le Tombeau seulement ; ni tickets ni attente (2026-12-21) | portail de la Faille, 1 gratuite par jour |
> | Vol | Nuit des Voleurs, 4 min par heure | vol permis tout le temps |
> | Musée plein | Réserve sans revenu, jamais volée ; musée de 1 à 6 étages | achat refusé, 30 vitrines |
> | Marché / échange | Marché actif depuis le 2026-12-22 ; échange direct coupé | prévus en MAJ 3 |
> | Tapis | « Bazar » : anneau, rayon 55, 45 s, une offre toutes les 20 s | une relique toutes les 6 s, Faille au centre |
> | Menus | 8 guichets sur 2 niveaux dans le musée Services | boutons du HUD, Hub provisoire sur la plaza |
> | Rebirth | 20 niveaux, chapitres Classique / Égypte, R1 = 700 000, reliques exigées gardées ; on garde Épique+ de R1 à R4, Légendaire+ ensuite | seuil 1 M x2,5, 30 niveaux, mutations dès le 20 |
> | Aile de base | « Classique » (32 reliques) | « Galerie des Maîtres », Antiquité |
> | Bonus de set | +5 % par set, SEULEMENT sur les reliques de l'Aile | bonus global plafonné à 25 % |
> | Boutique | Pack L 150 min, packs plafonnés à 25 % du seuil, VIP x1,5, potions de chance de serveur | Pack L 120 min, VIP x1,25 |
> | Matchmaking | Palier calculé côté serveur, aucune donnée client crue | palier lu dans le TeleportData |
> | Tests | `tools/studio/run_tests.luau` en session Play (plus de 800 vérifications) + tests Lune hors Studio (103) | ≈105 |
> | Interface du musée | Direction D « Déco costaud » (2026-11-08) : fond bleu nuit, double filet d'or, boutons épais or / turquoise / cornaline, titres Bodoni centrés, texte GothamBold, icônes images, très peu de texte ; `BaseUI.window` | style cartoon crème du 2026-11-06 (lui-même remplaçant le parchemin) |
> | Récompense de connexion | 7 jours, pause sans perte, jour UTC serveur, potion gratuite plafonnée à 10 min | – |

Décisions structurantes prises pendant le développement. Chaque entrée : le choix, pourquoi, et ce qui
ferait changer d'avis. Les décisions marquées « solo » ont été prises par Claude pendant une session
autonome (2026-10-31) après un /conseil, et sont à relire par le propriétaire du projet.

## Validées par le propriétaire

- **Sauvegarde** : ProfileStore (copie non modifiée, `THIRD_PARTY.md`). Format versionné, items et mutations
  par identifiant (rareté et revenu recalculés depuis la config).
- **Architecture du tapis : option B.** Le serveur ne garde que `{id, relique, spawnTime}` ; la position est une
  fonction du temps serveur (`ConveyorPath`), chaque client anime ses modèles. Achat vérifié par la même formule.
  Garde-fous : horloge `GetServerTimeNow`, achat atomique, tolérance bornée, vitesse constante à l'étape 1.
- **Contrat client/serveur** : `BuyRelic` (client vers serveur) ; `ConveyorSnapshot`, `RelicSpawned`, `RelicTaken`,
  `Notify` (serveur vers client) ; pièces et revenu en attributs du joueur. Ajout de `RequestSnapshot` (le
  snapshot poussé à l'arrivée se perdrait).
- **Boosts de chance** : trois types (rareté, mutation, global), additifs, plafond ×5, la rareté ne multiplie que
  Rare et au-dessus. Mutations d'événement Gelée et Citrouille : 3 %, ×4.
- Refus d'achat si musée plein, 500 pièces de départ, revenu hors ligne dès l'étape 1.

## Solo (à relire)

### Interaction d'achat : bouton fixe « Acheter » + carte de la relique visée (option B)

- **Conseil** : les 5 avis (optimiste, pessimiste, pragmatique, performance, rentabilité) recommandent B à l'unanimité.
  A (ProximityPrompt par relique) : prompts qui se chevauchent à ~7 reliques, mauvais pour un pouce. C (toucher le
  modèle) : cibles petites et mobiles, ratés fréquents.
- **Choix** : un bouton en bas au centre (loin du bouton de saut mobile), au-dessus une carte avec nom, rareté, prix,
  revenu de la relique visée. Touche E sur PC. Le client vise la relique la plus proche dans `buyRange` (14 studs).
- **Garde-fous retenus du conseil** : le client envoie l'identifiant de la relique AFFICHÉE (pas « la plus proche » au
  moment du tap) ; hystérésis de 0,3 s pour que la carte ne saute pas ; debounce client 0,25 s ; le serveur revalide
  tout avec une marge de latence de +2 studs (`buyTolerance`) ; refus localisés (déjà prise, trop loin, fonds).
- **Ce qui ferait changer d'avis** : en bêta, si le taux de refus « déjà prise » dépasse ~2 % ou si les joueurs
  se plaignent de la visée entre deux reliques proches, ajouter un sélecteur de cible ou un ProximityPrompt de repli.

### Relecture anti-triche de ConveyorService : ce qui est corrigé, accepté ou reporté

- **Corrigé** : boucle de génération protégée par `pcall` et garde `started` ; refus par défaut si la distance est `NaN` ;
  remboursement journalisé ; `Remotes.create` sans doublon et `Remotes.get` avec délai maximal.
- **Accepté (choix solo)** : `Coins` et `IncomePerSecond` restent des attributs du joueur, donc visibles de tous. Les pièces
  ne sont pas volables, et les reliques en vitrine (donc le revenu) sont de toute façon visibles. Si ça change (vol de pièces),
  passer par un message privé.
- **Reporté à l'étape 2 (vol et anti-exploit)** : le serveur ne contrôle pas la téléportation ni la vitesse du personnage, la
  position vient du client. À ajouter avec les vols : échantillonnage de la position côté serveur et plafond de déplacement.

### Affichage des reliques dans les musées : option C (attributs sur socles préconstruits, modèle créé côté client)

- **Conseil** : optimiste, pessimiste, performance, rentabilité recommandent C ; le pragmatique préfère A (vrais Parts serveur,
  plus simple) en jugeant C prématuré. B (tout côté client) écartée par tous : le vol deviendrait fragile.
- **Choix** : 12 musées préconstruits dans `Workspace.Museums` (sol, murs, 6 socles `Slot_N`, `Spawn`, panneau). Le serveur assigne
  le premier musée libre à l'arrivée (avant l'apparition du personnage, `RespawnLocation`) et écrit sur chaque socle les attributs
  `OwnerUserId`, `ItemId`, `MutationId`. Le client crée un modèle léger par socle à partir de ces attributs.
- **Garde-fous retenus** : les attributs sont la seule vérité (le client ne fait que lire) ; un seul module client réagit au
  changement d'attribut ET à l'état initial ; l'ancien modèle est détruit/recyclé avant d'en poser un autre ; aucune information
  de paiement dans les attributs (publics) ; le vol de l'étape 2 sera porté par le socle côté serveur, pas par le modèle client.
- **Ce qui ferait changer d'avis** : si, en bêta, des vitrines apparaissent vides au rejoint ou après un vol (désynchronisation),
  ou si le coût de rendu client des 72 modèles pose problème, revoir (A pour les socles du joueur seulement, ou LOD).

### Bouton « Maison » (décision légère, sans conseil complet)

- Le brief le demande explicitement. Nouveau message client vers serveur `GoHome` (sans argument), cadence de 3 s côté serveur
  (`Settings.Museum.homeCooldown`), téléportation vers le `Spawn` de son musée si le personnage est vivant. Bouton au milieu à
  droite de l'écran, loin du joystick et du saut.

### Relecture anti-triche de MuseumService et MuseumView : corrigé, accepté, reporté

- **Corrigé** : un joueur sans musée ne peut plus acheter (`hasMuseum`) ; un joueur qui part pendant le chargement ne garde plus
  de musée ; le musée est aussi libéré à la fin de session (session volée, arrêt) via `DataService.onRemoving` ; la libération est
  protégée par `pcall` ; les reliques ne sont jamais posées au-delà des socles réellement présents ; deux reliques sur le même
  socle (sauvegarde corrompue) sont dédoublonnées au chargement sans supprimer de relique ; `refreshDisplay` n'écrit que sur les
  socles du joueur ; `MuseumView` n'observe plus deux fois un socle re-parenté et regroupe les changements d'attributs.
- **Règle pour l'étape 2** : le vol lit `data.relics` côté serveur, JAMAIS les attributs des socles (`ItemId`, `Locked`,
  `OwnerUserId`) pour décider.
- **Reporté** : visuel distinct des vitrines verrouillées (`Locked` n'est pas encore utilisé côté client), 30 socles quand le
  Rebirth débloquera des vitrines (aujourd'hui 6 socles, donc 6 vitrines utilisables).
- **À régler dans Studio (pas dans le code)** : mettre le nombre maximum de joueurs du serveur à 12 (Game Settings, Places),
  conformément au brief. Il y a 12 musées.

### Retirer une relique d'une vitrine : vente depuis le socle à 50 % (option B, solo, à relire)

- **Constat** : aucune relique ne pouvait quitter une vitrine. Avec 6 vitrines, un joueur qui les remplit de Communes est
  bloqué (~23 h avant le Rebirth à 1 000 000). Le brief n'a ni vente ni remplacement.
- **Conseil** : les 5 avis recommandent B à l'unanimité. A bloque les joueurs, C détruit une relique à l'insu du joueur, D est
  trop punitif et redondant avec B.
- **Choix** : vendre depuis son socle, **50 % du prix de base de la rareté** (`Settings.Museum.sellRate`), jamais de valeur de
  mutation : acheter puis revendre perd toujours 50 %, donc aucun arbitrage. Maintien de 1,5 s sur le socle (ProximityPrompt
  local, touche F) avec le montant affiché ; c'est la confirmation.
- **Garde-fous retenus** : refus des reliques **mutées** (trésors, éviter de les brader) et de **Légendaire et plus**
  (`Settings.Museum.unsellableFromOrder = 5`) ; le serveur lit uniquement `data.relics` (jamais les attributs du socle) ;
  crédit et retrait dans une seule section sans `yield` sur la même table de sauvegarde (aucun risque de duplication ni de
  perte, même en cas de plantage) ; cadence de 1,5 s par joueur ; règle de prix dans un seul module partagé (`RelicInfo`).
- **Pour l'étape 2** : une relique volée ou en transit ne devra jamais être vendable ; aujourd'hui rien n'est volable.
- **Ce qui ferait changer d'avis** : si la bêta montre des ventes massives qui court-circuitent la tension des vitrines, baisser
  `sellRate` ou imposer un délai ; en test A/B : rétention J1/J7 et temps jusqu'au Rebirth 1.

### Relecture anti-triche de SellService : corrigé et obligations pour l'étape 2

- **Corrigé** : `MuseumService.removeRelic` est la seule voie de retrait d'une relique (la vente l'utilise, le vol et l'échange
  devront l'utiliser) ; la vente refuse une vitrine inutilisable ; le client envoie aussi l'item vu dans la vitrine et le
  serveur le recompare (une demande en retard ne vend pas une autre relique) ; `EconomyService.add` refuse un crédit qui
  dépasserait le plafond de pièces (jamais de relique retirée sans être payée en entier).
- **Obligations pour l'étape 2 (vol)** : persister l'état de chaque relique dans `RelicRecord` (en vitrine, portée, volée) et
  refuser la vente tant qu'elle n'est pas « en vitrine, libre » (côté victime comme côté voleur, sans table mémoire seule) ;
  le vol travaille par identifiant de relique et relit `data.relics[relicId]` à la fin des 3 s ; retrait chez la victime et
  ajout chez le voleur dans une seule section sans `yield` ; un butin rapporté ne doit pas pouvoir être « blanchi » en le
  vendant tout de suite (délai ou invendable).
- **Règle d'économie à garder** : `sellRate` doit rester strictement inférieur à `1 - remise maximale` à l'achat (événements,
  quêtes, caisses). Les reliques gratuites (tutoriel, caisses, récompenses) se vendent aussi 50 % du prix de rareté : à
  arbitrer avec les règles PolicyService pour les caisses payantes (convertir des Robux en pièces par revente).

## Étape 2 : vol (validé par le propriétaire le 2026-10-31)

### État d'une relique volée : option A, verrou en mémoire, revenu maintenu

- **Conseil** : les 5 avis recommandent A à l'unanimité. B (écriture croisée sur deux profils) risque la perte ou la duplication ;
  C (port en mémoire avec retrait immédiat) perd la relique à chaque plantage, ce qui viole la règle non négociable.
- **Choix** : la relique reste dans la sauvegarde de la victime pendant tout le vol. Un verrou `{voleur, expiration}` vit **en mémoire
  serveur** (pas dans la sauvegarde) : après un plantage, la relique est simplement libre chez la victime, rien à nettoyer ni migrer.
  Le transfert victime vers voleur se fait en **une seule section sans `yield`**, uniquement à la livraison, via une fonction unique
  de `MuseumService`. Si le voleur échoue (90 s, filet, départ, mort, plantage), seul le verrou saute.
- **Revenu de la victime** : il continue jusqu'à la livraison (la relique est encore officiellement à elle). Moins de code, plus juste.
  Une relique volée reste marquée « volée » sur son socle. Le voleur ne gagne rien pendant le port.
- **Précision par rapport à l'obligation notée plus haut** : le verrou n'a pas besoin d'être persisté. Un seul point d'interrogation,
  `isLocked(relicId)`, sera consulté par la vente, le retrait, et plus tard le Rebirth (bloqué pendant un vol, 90 s au plus) et l'échange.
- **Cas limites retenus** : victime partie pendant le port, la livraison échoue, la relique reste chez elle, le voleur n'a rien ;
  voleur parti ou mort, le verrou saute ; relique vendue ou retirée pendant les 3 s, le vol est annulé à la revalidation finale ;
  relique d'une caisse payante : le transfert devra respecter `IsPaidItemTradingAllowed` (étape 4).
- **Ce qui ferait changer d'avis** : si le vol ne fait pas assez peur parce que le revenu continue, l'arrêter pendant le port (le passage
  reste facile avec A). A/B test en bêta : rétention J1/J7, achat d'Alarme, plaintes de vol.

### Tranche 2a (vol) : relecture anti-triche, corrigé / accepté / reporté

- **Corrigé** :
  - temps de jeu de la victime compté deux fois (la protection « 10 min » tombait à 5 min) : `DataService.getPlayTime` est la seule source ;
  - la protection de 3 min démarre à la **saisie** (pas seulement à la livraison), sinon plusieurs voleurs pouvaient vider une même victime en parallèle ;
  - livraison forcée **voleur d'abord, puis victime** (`DataService.saveNow`) : un plantage entre les deux écritures donne au pire un doublon rare, jamais une relique perdue ;
  - temps de port minimum de 5 s avant toute livraison (pas de saisie-livraison instantanée) ;
  - maintiens commencés limités à 6 par minute et par voleur (un verrou maintenu sans jamais aboutir bloquait la vente de la victime) ;
  - la protection d'arrivée n'est accordée qu'une fois par joueur et par serveur (quitter et revenir ne la renouvelle pas) ;
  - quota rendu au voleur si le propriétaire part pendant le port ;
  - nouveau `MovementService` : la vitesse est toujours recalculée depuis la base et les effets actifs (port, futur étourdissement, pass), jamais mémorisée ;
  - arguments bornés, chaque entrée du balayage isolée par `pcall`, tables par UserId élaguées au départ du joueur.
- **Accepté (choix solo)** : si la victime quitte pendant le port, le vol échoue et la relique reste chez elle (cohérent avec l'option A). Deux joueurs qui se volent mutuellement avec deux musées pleins attendent l'échéance de 90 s : cas rare, on l'accepte.
- **Reporté** : alarme, alerte continue et filet (tranche 2b) ; coffres (tranche 2c, `slotOpen` est encore à `true`) ; contrôle serveur de la vitesse réelle et de la téléportation du personnage (tranche 2d : aujourd'hui la position du voleur vient du client, donc un téléport peut saisir puis livrer ; le temps de port minimum réduit seulement l'effet).

### Tranche 2b (défense) : implémentée

- **Alerte** : pendant un port, la victime reçoit des attributs `StealerUserId`, `StealerName`, `StealUntil` (affichage seul, jamais relus) ;
  le client montre un bandeau avec le nom du voleur et le décompte, et un gros bouton FILET à gauche au milieu de l'écran. Un seul port actif
  par victime (la protection démarre à la saisie), donc un seul jeu d'attributs suffit.
- **Filet** : intention `UseNet` sans argument. Le serveur cherche lui-même le port dirigé contre ce joueur, contrôle les deux personnages, la
  distance réelle (10 studs, généreux pour la latence) et la cadence (1,5 s). Succès : le port se termine (la relique n'avait jamais quitté la
  victime), le voleur est étourdi 3 s (vitesse et saut à zéro). Un client ne choisit pas sa cible et ne force pas un succès.
- **Alarme** : 60 s de bouclier. Gratuite toutes les 20 min (`data.alarmFreeAt`, persisté), sinon payée en pièces : une minute de revenu, minimum 100
  (`AlarmRules`, règle partagée ; le serveur décide). Elle annule les **maintiens** en cours contre le joueur ; un port déjà commencé continue
  (choix solo : l'alarme ne doit pas devenir un moyen de reprendre la relique, c'est le rôle du filet). Rien n'est vendu en Robux ici : la règle
  « ne jamais vendre d'immunité au vol » reste à respecter à l'étape 4 (un futur produit « alarme instantanée » ne fera que remplacer l'attente de
  la recharge gratuite, sans immunité permanente).
- **Étourdissement** : porté par `MovementService` (facteur « stun » à 0 et saut coupé) ; un voleur étourdi ne peut pas commencer un vol.
- **Ce qui ferait changer d'avis** : si le filet se révèle trop facile ou trop dur à toucher sur téléphone, ajuster `Settings.Net.range` ; si l'alarme
  gratuite rend le vol trop rare, allonger la recharge ou raccourcir le bouclier.

### Tranche 2b : relecture anti-triche, corrigé / accepté / reporté

- **Corrigé** :
  - la protection de 3 min n'est plus accordée à la saisie mais **à la livraison** : si le filet rend la relique, la victime n'a rien perdu, donc aucune protection (sinon deux complices se rendaient quasi inviolables). Le vol parallèle est empêché autrement : **un seul port à la fois par victime** (`victimBeingRobbed`) ;
  - **délai de recharge de l'alarme** (3 min après la fin du bouclier, gratuite ou payante) : on ne reste plus inviolable en rejouant l'alarme à l'instant où elle expire ; le bouton affiche le compte à rebours ;
  - le **prix de l'alarme suit le revenu réel** (multiplicateurs compris, `EconomyService.getEffectiveIncome`) ;
  - un joueur **sous alarme ne peut pas voler** (on ne vole pas à l'abri) ;
  - l'activation gratuite est sauvegardée tout de suite (un plantage de serveur ne la rend pas gratuitement) ;
  - un étourdissement plus court ne remplace plus un plus long ; les tables d'alarme et de protection sont purgées des entrées expirées.
- **Accepté / noté** : une alarme activée par un voleur pendant son port ne change rien pour lui (il porte, il ne protège que son musée) ; l'événement « Cambriolage général » (sans protection) devra gérer plusieurs ports par victime (alerte à compter) ; `computeSpeed` n'a pas de plafond haut, les futures sources (pass, potion) plafonneront côté appelant ; l'alarme instantanée en Robux (étape 4) devra respecter le délai de recharge et ne jamais donner d'immunité permanente ; le Rebirth ne doit pas réinitialiser `alarmFreeAt`.
- **Reporté** : le filet et l'étourdissement dépendent encore de positions que fournit le client (tranche 2d, en cours) ; coffres (tranche 2c).

### Tranche 2d : anti-exploit de mouvement (garde serveur)

- **Problème** : le personnage appartient au réseau de son client, donc sa position et son `WalkSpeed` sont des données client. Sans contrôle,
  un téléport permet de saisir puis livrer, et un voleur étourdi ou filé peut s'enfuir.
- **Choix (conforme au plan validé)** : un garde serveur (`MovementGuard`) qui ne mesure QUE les joueurs concernés par un vol (voleurs en maintien
  ou en port, victimes pendant un port, joueurs étourdis) : aucun faux positif en jeu normal et un coût négligeable. Il mesure la vitesse
  horizontale réellement parcourue par fenêtres d'une seconde (le vertical est ignoré), la compare à la vitesse que LE SERVEUR attend
  (`MovementService`, tolérance x1,6 + 4 studs), et réimpose `WalkSpeed` et saut à chaque contrôle.
- **Violation** : retour à la dernière position valide, **vol annulé** (la relique n'avait jamais quitté la victime), et plus de vol ni de filet
  pendant 3 s. Un joueur étourdi qui dérive de plus de 2 studs est ramené à son point d'impact.
- **Trou de conception trouvé en route et corrigé** : le bouton « Maison » téléporte dans son musée ; un voleur aurait pu s'en servir pour se
  livrer instantanément. « Maison » est maintenant refusé pendant un maintien ou un port (`MuseumService.addHomeBlocker`).
- **Limites assumées** : le garde ne protège que ce qui concerne le vol. Un anti-triche général de mouvement (vitesse, vol, traversée de murs
  pour tous) est un chantier à part. Un voleur très rapide mais sous le seuil (1,6x) ne sera pas détecté ; la tolérance se règle dans
  `Settings.Guard`. Le temps de port minimum (5 s) et l'échéance de 90 s bornent de toute façon l'effet.
- **Ce qui ferait changer d'avis** : si des voleurs honnêtes se font annuler à tort (faux positifs sur réseau lent), élargir `speedTolerance` ou
  `slack`, ou passer à une fenêtre plus longue.

### Tranche 2d : relecture anti-triche du garde, et élargissement à tous les joueurs (décision solo, à relire)

- **Constat de la relecture** : (1) un téléport juste avant la livraison passait environ 3 fois sur 4, car le garde ne juge qu'en fin de fenêtre ;
  (2) un voleur pouvait fuir à ~1,5 fois la vitesse prévue sous le seuil ; (3) le garde ne commençait qu'au début du maintien, donc un joueur
  pouvait se téléporter devant n'importe quelle vitrine avant de commencer ; (4) **l'achat sur le tapis utilisait la position fournie par le client** :
  un téléport suffisait à atteindre une relique rare avant tout le monde. Les points 3 et 4 ont la même racine : tant que le serveur ne rejette pas
  les téléports de TOUS les joueurs, aucune vérification de distance n'est fiable.
- **Choix** : le garde mesure maintenant **tous les joueurs** (échantillon toutes les 0,25 s, coût négligeable). Un **saut net** (distance sur 1 s >= 2 fois
  la limite, donc impossible même avec un gros retard réseau) ramène le joueur à sa dernière position valide, quoi qu'il fasse. Un **dépassement modéré**
  (vitesse truquée ou retard réseau) n'est qu'un avertissement ; le deuxième en moins de 10 s est une violation, et pour un joueur concerné par un vol
  elle annule le vol (relique rendue, vol compté rendu au voleur si le dépassement n'était que modéré). Une **fenêtre longue de 5 s** (tolérance plus serrée)
  attrape la vitesse truquée maintenue sous la limite courte.
- **`checkNow`** : avant toute décision qui dépend du lieu où se trouve le joueur (achat sur le tapis, début et fin du maintien, filet, livraison), le serveur
  échantillonne tout de suite et refuse si le joueur vient de commettre une violation. La livraison exige en plus que la **dernière position validée** soit
  dans le musée du voleur : un téléport de dernière seconde ne livre plus.
- **Autres corrections** : « Maison » refusé aussi pendant un étourdissement ; la racine d'un étourdi est **ancrée** par le serveur (le client ne peut plus
  la bouger) ; le voleur qui change de personnage (mort, reset) ne livre jamais, quel que soit le délai de réapparition ; période de grâce de 0,6 s après une
  téléportation voulue du serveur ; positions non finies traitées comme un saut net.
- **Risque assumé** : un joueur honnête avec un gel réseau de plus de ~4 s peut être ramené de quelques dizaines de studs (reconnexion). Réglable dans
  `Settings.Guard` (`severeFactor`, `speedTolerance`, `slack`).
- **Ce que ce garde ne protège toujours pas** : murs et noclip, petits déplacements sous les seuils, position verticale. Toute future téléportation voulue
  (Portail des Fouilles, TeleportService) devra appeler `MovementGuard.noteTeleport`. Les vitesses ajoutées (pass +20 %, potions) devront passer par
  `MovementService.setMultiplier`, sinon faux positifs. À vérifier avec de vrais joueurs debout sur le tapis.

### Tranche 2d, version 3 du garde : toute référence vient du serveur

- **Constat de la 2e relecture (sur ma version 2)** : « Maison » ouvrait une période de grâce qui adoptait la position du client (téléport libre toutes les
  3 s) ; le premier échantillon d'un nouveau personnage était pris tel quel (téléport possible juste après un reset) ; un seul gel réseau comptait deux
  avertissements ; un acheteur pouvait sauter jusqu'à ~59 studs et agir dans la même requête ; une fenêtre de 0,5 s sans jugement suivait chaque
  réinitialisation.
- **Principe de la v3** : **aucune position de référence n'est jamais celle que le client annonce.** La référence est la dernière position validée par une
  fenêtre complète, ou la destination SERVEUR d'une téléportation (`noteTeleport(joueur, destination)`), ou le point d'apparition relevé à
  `CharacterAdded`. Pendant une période de grâce de 1 s, les paquets clients en retard sont rejetés (le joueur est ramené à la référence) mais le joueur peut
  marcher normalement (rayon calculé à pied).
- **Tout dépassement ramène le joueur** (même modéré, même non surveillé) : une position obtenue par un saut non validé n'est jamais adoptée. Seule une
  **violation** (saut net, ou deuxième avertissement en 10 s) interdit vol, filet et achat pendant 3 s et annule un vol en cours. Un seul événement compte
  un seul avertissement (la fenêtre est vidée après chaque détection). Les avertissements survivent à la mort et au respawn.
- **`checkNow` strict** : false au moindre dépassement, à une violation récente, ou si l'état vient d'être créé (aucune référence à comparer).
- **Vitesse et saut réimposés à TOUS les joueurs** à chaque contrôle, pas seulement aux surveillés ; position non finie traitée comme un saut net ; limite courte
  jugée sur au moins une seconde entière (plus de « porte » après un reset).
- **Quota rendu** à un voleur annulé par un dépassement modéré : une seule fois par fenêtre de 10 min, pour qu'on ne puisse pas provoquer un dépassement
  exprès afin de contourner la limite de 3 vols.
- **Vérifié en jeu** : téléport de 96 studs annulé ; saut de 50 studs annulé ; « Maison » puis téléport immédiat ramené au point d'apparition (2,7 studs) ;
  reset puis téléport dès l'apparition ramené au point d'apparition (0,5 stud) ; achat juste après un téléport refusé.
- **Reste exploitable (inchangé)** : murs et noclip, vitesse jusqu'à ~1,45x en continu sur la fenêtre longue, position verticale. Un gel réseau de plus de
  ~4 s peut ramener un joueur honnête de quelques dizaines de studs.

### Tranche 2d : 3e relecture du garde (v3), corrigé / accepté

- **Confirmé fermé** : « Maison » n'adopte plus la position du client ; le premier échantillon d'un nouveau personnage vient du point d'apparition serveur ; un événement
  compte un avertissement ; plus de fenêtre sans jugement après un reset.
- **Corrigé** : les écouteurs de violation sont toujours appelés (ils étaient conditionnés à une liste recalculée toutes les 0,25 s, ce qui ratait un port de moins de
  0,25 s) ; plus de 3 rejets en période de grâce en 10 s valent une violation (un téléporteur obstiné n'était puni qu'une fois) ; `checkNow` répond false pour un
  personnage mort ou absent ; `noteTeleport` ne recrée plus d'état pour un joueur parti ; l'ancrage de la racine d'un étourdi n'agit qu'aux transitions (un futur
  système qui ancrerait un joueur ne sera plus désancré à chaque contrôle).
- **Accepté et documenté (limite connue)** : un client peut sauter jusqu'à ~31 studs (limite d'une seconde) et agir dans la même requête, soit une portée d'achat d'environ
  48 studs au lieu de 16, répétable toutes les ~1,5 s. Une correction plus stricte (juger chaque échantillon de 0,25 s) ramènerait aussi les joueurs honnêtes après un
  gel réseau de moins d'une seconde, ce qu'on refuse pour l'instant. Si des tricheurs exploitent cette marge en bêta, réduire `Settings.Guard.slack` et
  `speedTolerance` en échange de plus de faux positifs. Les murs, le noclip, la vitesse soutenue jusqu'à ~1,45x et la position verticale restent non protégés.
- **Mineur non traité** : avertissements et violations perdus quand le joueur quitte (se reconnecter remet le compteur à zéro ; son port est de toute façon terminé) ;
  un voleur peut provoquer exprès un dépassement modéré pour récupérer une tentative (une seule fois par fenêtre de 10 min, chaque tentative alerte la victime :
  harcèlement borné) ; un déplacement physique subi (tapis physique, siège, plateforme mobile) compterait comme de la vitesse : à vérifier avec de vrais joueurs.

## Tranche 2c : salle de coffres (décidé le 2026-11-01, après /conseil)

- **Option A choisie** (salle physique, déplacement manuel), l'option B (quota + bouton) restant le repli si A s'avère trop lourd. Avis du conseil : B préférée par
  pragmatique, performance, rentabilité et pessimiste ; A par l'optimiste. L'utilisateur préfère A si faisable.
- **Numérotation** : un coffre est un socle `Slot_101`, `Slot_102`... (`Settings.Vault.vaultBase`), dans le même dossier `Pedestals` que les vitrines. Les attributs, le
  vol, l'affichage et le transfert existants fonctionnent donc sans second chemin de code.
- **2 coffres au départ** (choix de l'utilisateur entre 2 et 3), 5 socles construits (2 + 3 du pass Coffres +3, achat à l'étape 4). Revenu en coffre : 50 %. Jamais volable.
- **Délai de 20 s** entre deux déplacements d'un joueur (anti-esquive d'un vol, et pas d'immunité de fait). Déplacement refusé si la relique est visée ou portée,
  ou si un vol est en cours contre le joueur. Le serveur vérifie la distance au socle ; pas d'échange (coffre plein = refus) : déplacement atomique d'une relique.
- **Le pass ne vend jamais d'immunité** : vocabulaire « stockage sûr ». À suivre en bêta : achat du pass, reliques en coffre par joueur, plaintes « trop de vols ».

### Tranche 2c, module 2 (serveur) : relecture anti-triche

- Aucun problème moyen ou grave. Corrigé : le délai de 20 s survit à une reconnexion (horodatage par UserId, purgé une fois écoulé).
- Accepté : une relique dont le socle devient inutilisable (pass remboursé, sauvegarde corrompue) est conservée mais bloquée (ni revenu, ni vente, ni vol) ;
  à traiter quand le pass existera (étape 4).

## Étape 3 : Rebirth (décidé le 2026-11-01, après /conseil)

- **Option B choisie** (utilisateur) : le Rebirth se déclenche par un **bouton dans l'interface** avec écran de confirmation (liste de ce qui est perdu et gardé), pas
  d'autel physique pour l'instant (l'autel pourra plus tard ouvrir le même écran). Avis du conseil : A préférée par optimiste, pessimiste et rentabilité ; B par
  pragmatique ; performance neutre. La logique serveur est la même dans les deux cas.
- **Règles** (brief, pas de C) : reset des pièces et des reliques d'ordre < 5 (jusqu'à Épique), en vitrine comme en coffre ; Légendaire et plus gardées ; +25 % de revenu
  par niveau (additif) ; +2 vitrines ; seuil 1 M puis x2,5. Un item inconnu de la config est toujours gardé.
- **Garde-fous exigés** : reset atomique en une seule section sans yield, drapeau anti double Rebirth, sauvegarde forcée juste avant et après, confirmation claire. Vitrines
  construites à la demande (+2 par Rebirth) plutôt que 30 socles d'avance dans 12 musées.
- **Cosmétique : repoussé.** Table `Config/Cosmetics` avec des titres provisoires (Conservateur I à III), à remplacer à la passe esthétique. Purement visuel, jamais
  vendu pour contourner le Rebirth. Matchmaking par niveau reporté (on affiche seulement le niveau).

### Étape 3, module 2 (Rebirth serveur) : relecture anti-triche

- Aucun problème grave. **Corrigé** : refus si la sauvegarde d'avant échoue ; reset en deux temps (toutes les mutations de données en tout ou rien via
  `MuseumService.removeManyData`, puis l'affichage une seule fois) pour qu'une erreur d'affichage ne laisse pas un reset à moitié fait.
- **Accepté** : un voleur qui commence un maintien de 3 s verrouille une relique et bloque le Rebirth de la victime pendant ce maintien (borné par `maxBeginsPerMinute`).
- **À traiter avant le Rebirth 8** : un musée tient 20 vitrines (`MuseumLayout.capacity`), le plafond de données est 30. Agrandir le sol et les positions pendant la passe esthétique.

- **Idée de l'utilisateur (2026-11-01) : agrandir les musées en hauteur avec des étages** pour dépasser 20 vitrines (jusqu'à 30). À faire avec la passe de carte : `MuseumLayout`
  devra donner aussi la hauteur d'un étage ; `isPointInsideOwnMuseum` (limite verticale de 14 studs) et la distance de vol/déplacement (en 3D, déjà mesurée en 3D) devront
  couvrir tous les étages ; escalier ou rampe lisible sur mobile ; le garde de mouvement ne protège pas la position verticale (limite connue). À valider par un /conseil au moment de le faire.

## Étape 3 : tutoriel d'accueil (décidé le 2026-11-01, après deux /conseil)

- **Option C** (hybride) avec ta zone d'entraînement (D1) gardée en réserve : si moins d'environ 40 % des joueurs tentent un vol dans leurs 10 premières minutes en bêta,
  ou si les plaintes sur l'incompréhension dominent, on construit D1. D2 (serveur séparé) écartée (chargement mobile).
- **Le tutoriel de vol est FORCÉ** (choix de l'utilisateur), contre un **mannequin** serveur visible seulement du joueur, géré par un script séparé qui ne passe jamais par
  `StealService` (pas de quota anti-grief, aucun vrai vol). Les étapes : relique offerte (privée, une fois par compte), premier achat, revenu, vol du mannequin et retour.
  Vente, coffres, alarme, filet, Rebirth : astuces contextuelles non bloquantes. Aucune offre Robux en première session.
- **Les Ailes et les Fouilles n'ont pas de tutoriel pour l'instant** : seule l'Aile 1 existe (aucun module `Wings`, aucun portail), les Fouilles sont prévues en MAJ 2, l'Aile 2
  « Abysses » au mois 3. Le tutoriel est une table d'étapes et d'astuces en config : ajouter un tutoriel d'Aile ou de Fouilles = ajouter des lignes quand ces systèmes existeront.
- **Décidés le 2026-11-01** : le bouton « Passer » reste (discret, pour qu'un joueur coincé ne soit jamais bloqué) ; **pas de première perte pardonnée** (les règles du vol ne changent pas).
- **Idée de l'utilisateur (2026-11-01) : message de bienvenue et traits au sol** pour montrer le chemin (de la porte vers le tapis, du tapis vers la base, vers le mannequin). À faire avec
  l'interface du tutoriel : des `Beam` locaux entre deux points guidés par l'étape en cours (client seulement, un seul jeu de traits réutilisé), plus un court message de bienvenue à la
  toute première connexion. Pas encore fait.

## Ailes, Fouilles au lancement et tapis multi-Ailes (décidé le 2026-11-01, après /conseil)

- **Première Aile : l'Égypte** (8 reliques = un set Codex +5 %). Liste des mondes à venir : antiquité, préhistoire, renaissance, aztèque, viking, moderne, alien. Aujourd'hui les 8 reliques
  `w1_*` sont génériques : elles prendront le thème égyptien (noms, couleurs, modèles) ; l'inspiration détaillée de l'utilisateur est à venir.
- **Fouilles AU LANCEMENT** (changement de périmètre : elles étaient prévues en MAJ 2), sans rien repousser du MVP, quitte à rallonger le calendrier : **option B en deux jalons**, groupes de 4
  joueurs dans le même serveur, une arène instanciée par groupe. Jalon 1 : groupes, arène, creusage coop, Fragments et Caisses (12 à 18 j). Jalon 2 : vagues et un seul boss (reste jusqu'à 25 à 35 j au total).
  Estimation globale : MVP d'environ 11 à 15 semaines au lieu de 8 (ordre de grandeur, à recaler après le jalon 1). La première Fouille est liée à l'Aile égyptienne.
- **Garde-fous des Fouilles** : un seul point d'écriture serveur des récompenses avec journal idempotent par expédition ; ticket débité à la fin ou rendu si l'expédition est annulée ; durée minimale et
  plafond de Fragments par minute ; interrupteur pour désactiver les Fouilles ; moins de 1 500 Parts par arène, ennemis simulés simplement (8 max par groupe) ; toute téléportation vers l'arène
  déclarée au garde de mouvement ; Caisses = loot boxes (chances affichées, `PolicyService`, pas de pression d'achat dans l'UI des Fouilles, un ticket vend du temps jamais de la chance).
- **Structure : option B** (un seul monde, un tapis partagé, déblocage des Ailes par Rebirth, sélection d'expédition avec niveau de Rebirth requis), en **version minimale au lancement** : une seule Aile jouable,
  un module `Wings` en données (avec `requiredRebirth`) et un filtre d'achat serveur par Aile débloquée. Le multi-Ailes sur le tapis ne s'active qu'avec la 2e Aile (5 à 6 j, puis 1 à 2 j par Aile).
- **Tapis multi-Ailes** (idée de l'utilisateur) : toutes les relique sont sur le même tapis, chaque écran ne montre et ne permet d'acheter que les Ailes DÉBLOQUÉES du joueur ; le serveur valide l'achat. L'Aile de chaque
  relique est tirée selon le nombre de joueurs du serveur qui peuvent l'acheter (une Aile que personne n'a débloquée ne sort pas). Le vol d'une relique d'Aile non débloquée est autorisé (elle garde son revenu).
  Le déblocage d'une Aile ne se vend jamais en Robux. Filtre validé sur TOUS les chemins (tapis, vol, caisses, échange, récompenses de Fouilles).
- **Aperçu grisé de l'Aile suivante** : reporté (inutile avec une seule Aile), à revoir avec la 2e Aile.

### Tutoriel, mannequin : relecture anti-triche

- Aucun problème grave. **Corrigé** : l'étape « relique offerte » se termine même si le don a échoué (un joueur n'est jamais bloqué) ; le mannequin refuse de démarrer si le joueur porte déjà une vraie
  relique, et ne nettoie les attributs d'affichage du port que s'ils sont les siens (ils sont partagés avec le vrai vol).
- **Accepté** : si le versement des 500 pièces échoue (plafond atteint, quasi impossible), l'étape se termine quand même sans réessai.
- **À décider (utilisateur)** : le nombre de reliques par Aile passe de 8 à plus. Proposition : pyramide de 24 (5/4/4/3/3/2/2/1) ; le Codex devra être revu (bonus par rareté complète ou par Aile entière).

## Aile Égypte : contenu, Fouilles de combat (décidé le 2026-11-01, après /conseil)

- **24 reliques d'Égypte en pyramide** (Commune 5, Peu commune 4, Rare 4, Épique 3, Légendaire 3, Mythique 2, Divine 2, Secrète 1) écrites dans `Config/Relics` (ids `egypt_*`, noms EN/FR dans `Locale`,
  traductions anglaises proposées par Claude). Les chances de rareté restent celles du brief, réparties à parts égales entre les reliques d'une rareté (la Secrète, le Livre de Thot, reste à 0,03 %).
  Les anciens ids de test `w1_*` n'existent plus : une sauvegarde de test qui en contient garde ses reliques mais elles ne rapportent plus rien (ids inconnus de la config, jamais supprimées).
- **Mutations par Aile** : chaque mutation a un champ `wing` ; seules celles de l'Aile de la relique tirée peuvent tomber. Égypte : Dorée (x2, 5 %), Maudite (x3, 2 %), **Sable (x6, 0,5 %)** et
  **Momie (x10, 0,1 %)** (Sable et Momie reprennent les paliers de Du Vide et d'Arc-en-ciel ; PROVISOIRE, à régler avec l'équilibrage). Du Vide et Arc-en-ciel restent en config, marquées `Reserved`
  (réservées à de futures Ailes). Les mutations d'événement (Gelée, Citrouille) restent valables partout.
- **Module `Wings`** (données : id, niveau de Rebirth requis, activée ou non) et `WingRules.isUnlocked`. Le serveur refuse l'achat d'une relique d'une Aile non débloquée (`err.wingLocked`), au tapis.
  Une seule Aile est activée (Égypte, Rebirth 0) ; les 7 autres sont listées désactivées avec des niveaux de Rebirth PROVISOIRES (1 à 7).
- **Fouilles : COMBAT, pas de creusage** (choix de l'utilisateur, confirmé par le conseil : 4 avis sur 5). Une pyramide sombre en coop à 4 : labyrinthe, petits scarabées, momies, boss ANUBIS ; ambiance
  sombre, musique égyptienne puis musique de tension au boss ; feeling visé : Assassin's Creed Origins ; ton aventure, pas horreur (pas de sang, les ennemis se dissipent). Version MINIMALE d'abord : 1 attaque,
  1 esquive validée par un délai serveur, 2 types d'ennemis, 1 labyrinthe modulaire, Anubis à 3 attaques annoncées, jalon prototype (1 joueur, 1 salle) avant d'investir.
- **Calendrier réestimé** (sous-agent pragmatique) : combat 30 à 40 jours de code + 15 à 20 jours d'art et d'animation, soit +6 à 8 semaines, MVP d'environ **17 à 23 semaines**. À recaler après le prototype.
- **Fragments** : s'échangent contre des Caisses de l'Aile (que des reliques de l'Aile, chances affichées + `PolicyService`) et des cosmétiques, ou des tickets. PAS de bonus de run achetables aux deux monnaies
  (pay-to-win déguisé). Le nombre de Fragments par expédition reste à définir.
- **Retour de l'utilisateur sur le tutoriel** : textes d'astuces coupés (corrigé : les bulles s'adaptent au texte), tutoriel « très rapide et très moche » : le visuel sera refait dans la passe DA et 3D.
- **Mutations d'Égypte réordonnées (2026-11-01, ordre voulu par l'utilisateur : Sable, Dorée, Momie, Maudite, par valeur croissante)** : Sable x2 (5 %), Dorée x3 (2 %), Momie x6 (0,5 %), Maudite x10 (0,1 %).
  Cela remplace les valeurs du brief (Dorée 5 % x2, Maudite 2 % x3) pour l'Égypte ; valeurs PROVISOIRES à régler avec l'équilibrage. Total inchangé (7,6 % de reliques mutées).

## Fouilles de combat : design (décidé le 2026-11-01, après /conseil)

- **Option C minimale** : mêlée automatique au contact (cône de 140° devant soi), **un seul bouton de pouvoir de relique**, une esquive à délai fixe validée par le serveur. Repli sur B (distance auto-visée, la moins
  chère) si le prototype d'une salle est trop lourd ou peu fun. Avis : C préférée par l'optimiste, le pessimiste, la performance et la rentabilité ; B par le pragmatique (46 j contre 58 à 63 j).
- **Estimations divergentes** : optimiste 25 à 30 j ; pragmatique 63 j (proto 9 j, jalon 1 28 j, jalon 2 26 j) + 15 à 20 j d'art. Retenu : l'estimation détaillée du pragmatique, à recaler après le prototype.
  Le MVP passerait d'environ 11 à 15 semaines à environ 20 semaines ou plus.
- **Santé et KO** : santé en points (affichée en cœurs), KO puis réanimation par un coéquipier proche (maintien 3 s), **aucune perte de relique à la défaite**, les ennemis ne visent pas les joueurs KO, un KO non
  relevé est retiré de l'expédition au bout de 30 s sans perte.
- **Pouvoir** : fixe pour le prototype (Pulsation, Lumière de soin) ; l'équipement d'une relique du musée (1 à 2 emplacements) viendra ensuite. La rareté changera l'EFFET (zone, soin, bouclier), JAMAIS les dégâts bruts.
- **Groupe** : lobby au Portail des Fouilles, expédition solo possible, **file anonyme aussi** (choix de l'utilisateur, utile aux joueurs solo), amis par invitation. Ticket « réservé » puis « consommé » à la fin validée,
  rendu si l'expédition est annulée ; une place est gardée 60 s en cas de reconnexion. Sécurité enfants : chat filtré par Roblox, emotes prédéfinies, ennemis dissipés en poussière, aucun sang.
- **Performance** : IA serveur sans Humanoid ni pathfinding (grille/waypoints précalculés), ligne de vue limitée à 5 Hz, réplication groupée à 10 Hz, 8 ennemis max par groupe, pool de 3 arènes, moins de 1 500 Parts,
  budget serveur < 2 ms par frame pour toutes les Fouilles, réseau < 3 Ko/s par joueur en descente. Esquive = déplacement serveur d'une distance et d'une durée fixes, passé par `MovementService`.
- **Interrupteur** `Settings.Features.expeditions` pour désactiver les Fouilles sans toucher au reste du jeu.
- **Ordre des modules** (une phase chacun) : 1 config + règles pures (fait) ; 2 santé/dégâts serveur ; 3 ennemi + IA ; 4 attaque + esquive ; 5 groupe/lobby ; 6 arène instanciée ; 7 salles + KO/réanimation ;
  8 boss Anubis ; 9 récompenses + sauvegarde ; 10 interface mobile ; 11 textes + équilibrage. Prototype = modules 1 à 4 avec une salle et un joueur, formes simples.

### Fouilles, module 2 (HealthService) : relecture anti-triche

- Aucun problème grave. **Corrigé** : un joueur KO est traité comme étourdi par `MovementService.isStunned` (racine ANCRÉE par le serveur, plus de saut, surveillé de près par le garde) ; `enter` nettoie une entrée
  précédente ; la progression de réanimation est plafonnée par échantillon (lag) ; `beginDodge` impose le délai d'esquive côté serveur et rend false si refusée ; l'entrée est liée au personnage (reset ou mort =
  sortie de l'expédition sans aucune perte).
- **À faire par les modules suivants** : les services d'attaque et d'expédition doivent appeler `HealthService.leave` à la fin de l'expédition et déclarer toute téléportation au garde de mouvement.

### Fouilles, module 3 (EnemyService) : relecture anti-triche

- Aucun problème grave ; aucun Remote client vers serveur. **Corrigé** : une erreur sur un ennemi ne fige plus le groupe (pcall par ennemi, instantané hors du bloc protégé) ; le groupe garde sa copie de la liste des
  joueurs, `removePlayer` retire un joueur du groupe, un groupe sans joueur présent est libéré ; instantanés quantifiés et liste vide envoyée une seule fois.
- **À faire par les modules suivants** : l'attaque lit l'origine et le regard sur le personnage SERVEUR (jamais dans un argument de Remote) et borne la portée ; le service d'expédition borne la vitesse et le déplacement
  par tick (anti-téléportation : un joueur qui s'éloigne pendant l'annonce d'un coup n'est pas touché) et ramène à la dernière position valide ; les ennemis se superposent sur une même cible (cosmétique).

### Fouilles, module 4 (CombatService) : relecture anti-triche

- Aucun problème grave. **Corrigé** : un délai de fréquence PAR type de demande (pouvoir et esquive ne se bloquent plus) ; le raycast de l'esquive ignore tous les personnages et respecte CanCollide (un coéquipier collé
  ne raccourcit plus l'esquive, seuls les murs solides l'arrêtent : mesuré 3,5 studs pour un mur à 6 studs) ; la coroutine d'esquive est protégée par un pcall et le drapeau retombe toujours.
- **Accepté** : l'attaque automatique prend son regard dans le personnage (position client) : le cône de 140° peut être contourné par un client modifié (auto-visé à 360°), cadence bornée par `attackInterval`, impact
  négligeable ; l'esquive part de la position client jugée plausible par le garde (gain borné par ce que le garde tolère déjà).

### Fouilles, module 5 (salle d'attente) : règles retenues

- **Interprétation du brief « 1 gratuite par jour, puis cooldown de 30 min ou ticket »** : la première expédition du jour (jour UTC) est libre ; ensuite il faut attendre `Combat.Expedition.cooldownSeconds`
  (30 min) après une expédition TERMINÉE, ou dépenser un ticket pour ignorer l'attente. Valeurs en config, règle pure dans `ExpeditionRules` (testée).
- **Ticket** : jamais consommé au départ. Le départ pose seulement `data.digs.reserved` ; la consommation (et le délai, et la gratuite du jour) n'ont lieu qu'à `finish(groupId, true)`. Annulation (serveur arrêté,
  tous partis) = aucun coût, aucun délai. `reserved` n'est jamais conservé d'une session à l'autre (nettoyé au chargement et à la sortie).
- **File anonyme** : un groupe complet (4) part tout de suite ; sinon le plus ancien attend `queueWaitSeconds` (20 s) puis le groupe part avec ce qui est là ; au plus 3 expéditions simultanées par serveur (arènes).
  Départ en solo possible. L'invitation d'amis reste à faire.

### Fouilles, module 5 : relecture anti-triche de la salle d'attente

- Aucun défaut grave : pas d'expédition gratuite en plus, pas de contournement du délai, pas de double dépense de ticket, le mode solo respecte la limite d'arènes. **Corrigé** : un groupe plus vieux que la durée
  d'une expédition plus 90 s, ou sans joueur présent, est libéré d'office (annulation sans coût) ; un écouteur qui plante annule l'expédition ; **quitter une expédition après 60 s compte comme terminée pour celui qui part**
  (gratuite du jour et délai appliqués), avant 60 s aucun coût ; la gratuite compte pour le jour du DÉPART ; un joueur en expédition ne vole pas et n'est pas volé (`StealService.setAwayCheck`) ; la sortie de file est limitée.
- **À respecter par le service d'expédition** : verser les récompenses UNIQUEMENT à la fin validée (`finish(groupId, true)`), jamais en cours de route, sinon un départ juste avant la fin garderait le butin.

### Fouilles, module 6 (ExpeditionService) : relecture anti-triche

- **Corrigé** : la fin d'expédition est protégée étape par étape (une erreur sur un joueur n'empêche plus de libérer l'arène ni de prévenir le salon) ; la préparation est protégée et, si elle plante, tout est défait
  (joueurs ramenés, arène libérée, annulation sans coût) avant que la boucle ne suive l'expédition ; un joueur éliminé est compté (gratuite, délai, ticket) et sort du groupe, donc « Maison » et la file lui sont rendus.
- **Vérifié en jeu** : défaite (tous KO) comptée comme terminée, retour au musée, nouvelle demande refusée par le délai (et non plus « déjà en expédition »).
- **Accepté** : si le retour au musée échoue faute de personnage, le prochain respawn se fait de toute façon dans le musée du joueur. **Rappel** : les récompenses ne se versent qu'à `finish(groupId, true)`.

### Fouilles, module 8 (boss Anubis) : relecture anti-triche

- Aucun problème grave ; le client ne peut influencer ni la vie, ni les dégâts, ni la position du boss. **Corrigé** : la victoire ne vient plus de « le boss n'est plus dans la liste » mais du signal « Anubis TUÉ » d'EnemyService
  (`onKilled`) ; si le boss disparaît sans avoir été tué, l'expédition est annulée sans coût ; une erreur interne ne supprime plus le boss (journalisée au plus une fois par seconde, fin par le temps écoulé).
- **Accepté, à traiter avec le labyrinthe** : les invocations apparaissent à 8 studs du boss sans borne d'arène ; le déplacement est en ligne droite sans collision (décor entre le boss et le joueur).
- **À régler en jouant** : l'équilibrage du boss (1500 points de vie, attaques 25 / 18) ; le test a utilisé des valeurs réduites puis les a rétablies.

## Fouilles : récompenses, Fragments et Caisses (décidé le 2026-11-01, après /conseil)

- **Option A** (vision de l'utilisateur) : une CAISSE GARANTIE à chaque expédition réussie, et dans la boutique des caisses achetées avec des FRAGMENTS ; **aucune caisse en Robux au lancement** (la caisse payante du brief
  est repoussée à l'étape 4, après vérification de `PolicyService`). Avis : A préférée par optimiste, pessimiste, pragmatique (6 à 8 jours) et performance ; C (selon la performance) préférée par la rentabilité mais rejetée par
  la performance ; limitée aux Fragments si adoptée. Les Fragments ne se vendent JAMAIS contre des Robux (sinon les caisses redeviennent des loot boxes payantes).
- **Chiffres retenus (provisoires, `Config/Crates`)** : victoire = 1 caisse + 40 Fragments ; défaite ou temps écoulé = 10 Fragments, pas de caisse ; caisse de boutique = 120 Fragments (environ 3 victoires) ; au plus 8 caisses garanties par jour ;
  pitié : une Rare ou mieux au plus tard toutes les 10 caisses, une Divine ou mieux toutes les 500 (mesuré : à 100 ou 200 la pitié multipliait les Divines).
- **Taux de la caisse d'Égypte** : volontairement un BOOST LÉGER par rapport au tapis, pour que les Secrètes soient possibles (demande de l'utilisateur) sans casser l'économie : Commune 52 / Peu commune 25 / Rare 12,5 /
  Épique 6 / Légendaire 3 / Mythique 1,2 / Divine 0,25 / **Secrète 0,05** (0,03 sur le tapis ; l'utilisateur a demandé un boost encore plus léger). Revenu moyen par relique environ x2,2 le tapis (garde-fou testé : moins de x3). Raison : une Secrète = 100 000/s, soit le seuil du Rebirth 1
  (1 000 000) en 10 s ; un boost fort court-circuiterait la progression. À mesurer en bêta (revenu moyen avant/après les caisses).
- **Garde-fous exigés par le conseil** : récompenses seulement à la fin validée, journal idempotent par expédition (30 derniers) écrit avant tout versement ; un seul point d'entrée pour les Fragments ; achat d'une caisse en une
  transaction serveur sans yield ; les caisses non ouvertes (500 au plus) et les reliques sans vitrine attendent dans le profil, JAMAIS perdues ; verrou contre la double ouverture, délai de 1 s, lot de 10 au plus, historique de 20 ;
  chances affichées (somme 100 %) ; `PolicyService` pour tout achat payant futur.

### Récompenses, module 9.2 : relecture anti-triche

- Aucun contournement client. **Corrigé** : l'ouverture d'un lot est transactionnelle (tout est tiré SANS écrire, puis stock et pitié sont débités, puis les reliques posées : une erreur de tirage ne donne rien et ne coûte rien) ;
  une caisse de victoire qui ne rentre pas dans le stock est convertie en Fragments (son prix en boutique) au lieu d'être perdue ; une entrée de réserve impossible à poser ne bloque plus les suivantes ;
  la réserve ne refuse l'ouverture que si elle ne peut vraiment pas tout contenir (vitrines libres comprises) ; `check.sh` vérifie aussi que seul `CrateService` écrit le stock de caisses ; un test de configuration vérifie
  que chaque rareté pondérée a au moins une relique dans l'Aile.
- **Accepté** : `busy` est inopérant tant que la section n'a pas de yield (le délai d'une seconde suffit) ; une entrée de réserve dont la relique disparaît de la config reste en réserve (jamais supprimée).

### Fouilles : portail et interface des caisses (2026-11-01)

- **Départ par un PORTAIL physique** dans la plaza (`Workspace.Portal`, à l'ouest du tapis, construit par `tools/studio/build_portal.luau`), voulu par l'utilisateur à la place d'un bouton ; son invite ouvre le panneau de départ
  (solo, file anonyme, quitter la file, caisses). Le texte « FAILLE » (au lieu de « Fouilles ») est provisoire, à confirmer ; décor = formes simples pour la passe esthétique. Un bouton de secours apparaît si le portail est absent.
- **Interface des caisses** (`CrateUI`) : toutes les chances affichées (somme 100 %), pitié en « Une Rare ou mieux est garantie dans N caisse(s) », achat 1 ou 10 en Fragments, ouverture 1 ou 10, écran de résultat avec la
  rareté en couleur et « en attente d'une vitrine », bandeau de récompense en fin d'expédition (caisse convertie en Fragments si le stock est plein). Le client n'écrit rien : seulement `CrateBuy` / `CrateOpen`.
- **À polir à la passe esthétique** : séparateur décimal français (12,5 au lieu de 12.5), animation d'ouverture, rendu sur petit écran.

## Fouilles, module 7 : le labyrinthe (décidé le 2026-11-02, après /conseil)

- **Option B** (4 avis sur 5 ; l'optimiste préférait C, livré en deux temps) : labyrinthe en **graphe de salles décrit en données**, 3 salles de combat obligatoires + salle du boss Anubis sur le chemin principal,
  2 salles optionnelles en cul-de-sac (trésor, piège ; pas d'énigme), ordre des branches tiré par une petite graine serveur, AUCUNE génération de géométrie. Clés/leviers (option C) se brancheront plus tard sur le même graphe.
- **Contraintes retenues** : salles rectangulaires ouvertes de moins de 250 Parts, ennemis confinés à leur salle (pas de pathfinding), IA et réplication seulement pour la salle active, salles optionnelles de moins de 60 s,
  chemin minimal d'environ 5 min dans une expédition de 8 à 10 min (durée cible allongée, validée par l'utilisateur), mini-carte et flèche vers le boss, test automatisé « le boss est toujours atteignable »,
  protégé par `Features.expeditions`. Estimation 10 à 13 jours.
- **Repli** : si la durée dépasse 10 min ou l'abandon 20 % en bêta, retour à la chaîne linéaire (A). Estimation initiale des avis : A 4-6 j, B 9-13 j, C 15-22 j.
- **Ordre des sous-modules** : 7a config + règles pures du graphe (testées) ; 7b construction des salles ; 7c progression serveur (portes, salle active, vagues par salle) ; 7d salles optionnelles ; 7e mini-carte et flèche.

### Labyrinthe, module 7b (construction des salles)

- **Décor FIXE préconstruit** (`tools/studio/build_labyrinth.luau`, `Workspace.Labyrinths.Labyrinth_N`, un par arène simultanée) : toutes les salles possibles (colonne centrale + une case de chaque côté de chaque salle de combat, soit 11)
  et tous les couloirs/portes possibles existent déjà. Le serveur choisit le plan avec `LabyrinthRules.generate(graine)` puis OUVRE ou SCELLE les portes et allume les salles utilisées (7c) : rien n'est créé ni détruit en expédition.
- **Mesuré** : 178 Parts par labyrinthe (budget 1 500), 3 labyrinthes à 420 studs d'écart. Les anciennes arènes (`Workspace.Arenas`, `build_arenas.luau`) ont été supprimées au module 7c.
- **Repères pour 7c** : `Origin` = centre de la salle de départ (argument `origin` de `LabyrinthRules`) ; `Room_c{col}r{row}` (attributs `Col`, `Row`, `BaseKind`) ; `Corridor_<a>_<b>` avec attributs `A`, `B` et une `Door` (attribut `Closed`).
- **À faire** : enregistrer la place Studio (Ctrl+S) pour garder le décor.

### Labyrinthe, module 7c (progression serveur) : règles et relecture anti-triche

- **Déroulé** : plan tiré par une graine SERVEUR (`Random.new()`), vérifié par `LabyrinthRules.validate` puis appliqué par `LabyrinthService.prepare` (portes du plan fermées, toutes les autres SCELLÉES) ; la porte du départ s'ouvre
  tout de suite ; un joueur entrant dans une salle de combat déclenche sa vague (rang de la salle = rang de la vague de `Combat.Waves`), ennemis confinés à la salle (`EnemyService.setBounds`) ; salle vaincue =
  toutes ses portes du plan s'ouvrent (y compris vers la salle optionnelle) ; entrer dans la salle du boss le fait apparaître ; victoire uniquement sur le signal « Anubis tué ». Durée portée à 10 minutes.
- **Corrigé après relecture** : une salle ne s'engage que si elle touche le départ ou une salle vaincue, le boss seulement quand TOUTES les salles de combat sont vaincues (sinon une téléportation ou un mur franchi sauterait des
  salles) ; un joueur trouvé dans une salle interdite est ramené au départ ; contrôle de hauteur ; si plus personne n'est dans la salle active les ennemis ciblent quand même (pas de blocage, pas de tir sans riposte) ;
  zone sûre du bord réduite (la marge couvre toute la salle) ; plan refusé si moins de vagues que de salles de combat ; ennemi jamais perdu quand `spawn` refuse ; signal du boss ignoré avant son apparition ; attributs d'expédition effacés pour un joueur retiré.
- **Vérifié en jeu** (profil vierge, vie et dégâts gonflés le temps du test, rien commité) : parcours complet des 3 salles puis Anubis, victoire, 40 Fragments + 1 caisse, labyrinthe remis à zéro (14 portes refermées) ; défaite aussi.
- **Accepté / à décider** : un joueur resté dans le décor si son retour au musée échoue (le prochain respawn le ramène) ; les piliers n'arrêtent pas les ennemis (déplacement en ligne droite) ; une expédition qui finit au TEMPS
  compte comme terminée et paie la récompense « défaite » (10 Fragments) même sans ennemi tué : à trancher avec l'équilibrage (se faire porter par un groupe actif).

### Labyrinthe : piliers solides pour les ennemis aussi (2026-11-02, demande de l'utilisateur)

- Les piliers étaient solides pour les joueurs mais PAS pour les ennemis (déplacés par le serveur, sans collision). Corrigé : `Config/Labyrinth` décrit les piliers (positions, taille, `pillarKeepOut` 3,8 studs),
  `LabyrinthRules.roomBounds` les renvoie comme obstacles circulaires pour les salles de combat et du boss, `LabyrinthRules.pushOut` (pure, testée) repousse un point hors du cercle avec un léger décalage de côté
  (un ennemi pile en face d'un pilier le contourne au lieu de rester collé), `EnemyService` l'applique à chaque déplacement et à l'apparition (boss compris). Simulation : l'ennemi contourne et rejoint le joueur derrière le pilier.
- **Limite connue** : seuls les piliers arrêtent les ennemis ; les murs de la salle les arrêtent déjà (bornes). Un obstacle d'une autre forme demandera un autre type d'obstacle.
- **Trésor (décidé)** : salle optionnelle, UNE par expédition (accrochée à une des 3 salles de combat), 10 Fragments fixes, jamais de caisse ; une salle piégée par expédition aussi. À trancher : porte secrète à trouver ou porte visible.

### Labyrinthe : un VRAI labyrinthe (refonte du 2026-11-02, remarque de l'utilisateur)

- **Constat** : le premier plan (colonne droite du départ au boss, deux salles collées sur le côté) n'était pas un labyrinthe : aucun choix de route, personne ne pouvait se perdre. Remplacé, avec l'accord de l'utilisateur.
- **Nouveau plan** : grille **4 x 5** de cellules de 34 studs (couloirs de 10). Labyrinthe PARFAIT (parcours en profondeur aléatoire depuis le départ, rangée du bas, colonne tirée) + **2 passages en plus** (boucles et raccourcis).
  Boss = cellule la plus lointaine (un cul-de-sac), chemin le plus court d'au moins 8 cellules (mesuré : 8 à 16) ; 3 salles de combat sur CE chemin (aux fractions 0,3 / 0,55 / 0,8, une vague chacune dans l'ordre du chemin) ;
  trésor et salle piégée au fond de culs-de-sac HORS du chemin (donc cachés : il faut explorer). Mesuré sur 500 graines : tous les plans valides, 496 distincts, tous avec boucle.
- **Décor fixe** : 20 cellules et 31 couloirs avec porte, 387 Parts par labyrinthe (budget 1 500). Le serveur laisse fermées les portes du plan (puis les ouvre), SCELLE les autres (un passage non tiré = un mur) et masque les piliers
  des cellules qui ne sont ni salle de combat ni boss. `Origin` = centre de la cellule (colonne 0, rangée 0).
- **Progression** : tout le labyrinthe s'explore librement ; entrer dans une salle de combat la déclenche et **verrouille ses portes** jusqu'à la fin du combat (une porte ne se referme jamais sur un joueur) ; la porte du boss reste
  fermée tant que les 3 combats ne sont pas vaincus, et se referme pendant le combat contre Anubis. Un joueur trouvé dans la salle du boss avant la fin des combats est ramené au départ.
- **Vérifié en jeu** (profil vierge, vie et dégâts gonflés le temps du test, rien commité) : parcours des 3 combats dans l'ordre du chemin puis victoire (40 Fragments + 1 caisse), labyrinthe remis à zéro.
- **Accepté** : les types de cellule sont lisibles côté client (attribut `Kind`, qui servira à la mini-carte) : un client modifié peut voir où est le trésor ; le gain est de 10 Fragments, vérifié par le serveur.

### Labyrinthe, module 7e (mini-carte et flèche vers le boss)

- **Carte dévoilée au fil de l'exploration (choix proposé et validé)** : le serveur envoie au groupe, par le remote `LabyrinthMap`, UNIQUEMENT les cellules déjà visitées par au moins un joueur (type, vaincue ou non, passages) ; les
  voisines encore inconnues apparaissent en carrés sombres « ? ». Le boss n'apparaît sur la carte qu'une fois les 3 combats vaincus. `MazeMapUI` (client) dessine : carrés colorés (départ doré, combat rouge, vaincu vert, boss violet,
  trésor jaune, piège orange), une lettre provisoire par type (D ! B $ x, à remplacer par des icônes à la passe esthétique) et un point blanc pour le joueur.
- **Flèche** : une fois les combats vaincus, le serveur calcule pour chaque joueur la PROCHAINE cellule du chemin le plus court vers le boss (`LabyrinthRules.nextStep`, testée) et la publie dans l'attribut `ExpeditionHint` ;
  le client oriente la flèche d'après sa caméra. Pas de flèche avant (le labyrinthe se découvre) ni pendant le combat contre Anubis.
- **Vérifié en jeu** : la carte passe de 2 à 20 carrés au fil du parcours, le boss apparaît après les combats, la flèche suit le chemin, victoire normale.
- **À polir** : icônes à la place des lettres, taille de la carte sur petit écran, position (haut droite) à valider sur un vrai téléphone.

### HUD pendant une expédition (retour de l'utilisateur sur une capture, 2026-11-02)

- La capture (émulateur mobile) montrait la mini-carte recouverte par les boutons du musée (Rebirth, Maison, Alarme) et le bouton « Acheter » du tapis en plein labyrinthe. Pendant une expédition (`ExpeditionState = inExpedition`) :
  `RebirthGui` et `DefenseHud` sont désactivés (aucun vol n'a lieu en expédition, « Maison » y est refusé), le bouton d'achat, la carte de relique et « Maison » sont masqués ; les pièces restent affichées.
- **Reste à régler sur téléphone** : le coin haut gauche (pièces) chevauche les boutons Roblox ; position de la carte et des boutons de combat à valider sur appareil.

### Labyrinthe : salles plus grandes (retour de l'utilisateur, 2026-11-02, priorité mobile puis PC)

- Test de l'utilisateur : le système est bon, mais les salles de 34 studs sont trop petites pour bouger dedans. Cellules passées à **50 x 50** studs, couloirs de 12, portes de **10** (au pouce sur mobile), piliers à 4 studs écartés de 12 x 10.
  Décor reconstruit (toujours 387 Parts par labyrinthe, pas de grille 62 studs). Toutes les valeurs restent dans `Config/Labyrinth`.
- **Constaté** : avec des boucles, le chemin le plus court vers le boss a plusieurs variantes ; les salles de combat sont sur celui tiré par la graine mais un joueur peut en prendre un autre et rencontrer les combats dans le désordre
  (sans conséquence : le boss reste fermé tant que les 3 combats ne sont pas vaincus ; la carte montre les « ! » découverts).
- **Priorité de conception** : le MOBILE d'abord, puis le PC (voir la mémoire du projet).

### Outil de test : tickets de fouille illimités dans Studio (2026-11-02)

- `Settings.Dev.studioTickets = 9999` (le plafond de `DataService`) : au chargement du profil, `ExpeditionLobbyService` remonte les tickets à ce nombre SEULEMENT si `RunService:IsStudio()`. Le profil de test (`..._Studio`) est séparé
  du vrai : rien ne passe en production. Le délai de 30 min reste affiché mais un ticket permet de l'ignorer. Vérifié : 9999 tickets au chargement. Pour l'enlever : supprimer `Settings.Dev` et le bloc dans `onLoaded`.

### Mini-carte : taille et place sur téléphone (capture de l'utilisateur, 2026-11-02, mobile d'abord)

- La capture (émulateur paysage ~310 px de haut) montrait la carte (157 x 194) géante et cachée derrière les boutons POUVOIR et ESQUIVE, qui occupent tout le côté DROIT en paysage. Maintenant : carte à GAUCHE, sous les boutons Roblox
  (position 12, 56), cellules = 5 % de la hauteur de l'écran (14 à 28 px), soit environ 87 x 107 px sur ce téléphone ; l'affichage des pièces est masqué pendant l'expédition (il chevauchait les boutons Roblox).
- **Règle de placement** : droite = combat (pouvoir, esquive, saut) ; haut centre = santé, temps, flèche ; haut gauche sous le menu Roblox = carte ; bas gauche = joystick. Toute nouvelle interface d'expédition doit respecter ce découpage.
- **À valider sur la capture suivante** : lisibilité des lettres sur de si petites cellules. Constaté sur la capture : le bouton ESQUIVE a un fond rectangulaire sombre (défaut visuel de `CombatUI`, à voir à la passe esthétique).

### Interface : découpage de l'écran sur les 2 états (retour de l'utilisateur, captures, 2026-11-02)

- **Audit automatique** (rectangles de chaque élément visible, zones réservées Roblox : menu/chat en haut à gauche jusqu'à x = 210, saut en bas à droite, joystick en bas à gauche) dans le musée ET en expédition, écran 750 x 381
  (la taille de l'émulateur de l'utilisateur) : **aucun chevauchement** après correction. Avant : l'Alarme tombait sur la zone du saut, les pièces recouvraient les boutons Roblox, le message temporaire recouvrait la santé et le compteur.
- **Musée** : pièces (214, 8) à droite des boutons Roblox ; colonne GAUCHE sous eux : Maison (y 64) puis Alarme (y 116), 150 x 46 ; colonne DROITE en haut : Rebirth (y 8), le filet pendant un vol dessous ; bas centre : carte de relique puis bouton d'achat
  (le « [E] » n'apparaît plus sur écran tactile) ; messages centrés sous la rangée du haut, largeur écran moins 472 (jamais sur les colonnes ni les boutons de combat). Noms de reliques du tapis : visibles à moins de 30 studs seulement (ils se chevauchaient).
- **Expédition** : santé au centre, compteur de salle et temps en haut à DROITE (ancré au bord, ne sort plus de l'écran), carte en haut à gauche sous les boutons Roblox, flèche au centre, boutons de combat à droite ; le HUD du musée est masqué.
  Le voile de recharge des boutons de combat est un disque (le rectangle sombre débordait du bouton rond de l'esquive).
- **Règle** : toute nouvelle interface se place dans ce découpage et repasse l'audit ; le mobile en paysage d'abord, le PC ensuite.

### Esquive fluide (retour de l'utilisateur : « l'esquive bug un peu »)

- **Cause mesurée** : le serveur déplaçait le personnage par 5 gros sauts (2,2 studs) alors que le client le contrôle en physique : saccade visible. Un premier essai (serveur à chaque image, propriété réseau retirée) restait en marches d'escalier chez le client.
- **Nouvelle méthode** : le SERVEUR décide (direction lue sur lui, distance raccourcie devant un mur, durée fixe, recharge, invulnérabilité) et envoie `DodgeStart` ; le CLIENT joue l'élan à chaque image en suivant une position visée (démarrage vif, freinage doux) ;
  le serveur VÉRIFIE à la fin (durée + 0,15 s) : déplacement au-delà de la distance accordée plus la marche normale, ou trajet à travers un mur (raycast du trajet réel) = joueur ramené à la destination autorisée. Mesuré : 14 images au lieu de 5,
  pas de 1,5 studs au lieu de 2,2, départ en 0,08 s, 10,7 studs sur 11 accordés ; une téléportation de 40 studs ou un mur traversé sont corrigés.
- **Relecture anti-triche** : pas de faille critique. **Corrigé** : un joueur déplacé par un autre service juste après l'esquive (fin d'expédition, « Maison », garde) n'est plus ramené en arrière (`MovementGuard.referenceToken`) ;
  recharge consommée seulement après validation ; un joueur étourdi n'esquive pas ; point de correction à la hauteur actuelle, vitesse remise à zéro ; envoi protégé ; client : valeurs non finies refusées, vitesse bornée, élan arrêté si le personnage est déplacé de force.
- **Accepté** : l'élan n'est pas obligatoire pour la vérification (un client qui l'ignore ne gagne que l'invulnérabilité de 0,35 s, prévue) ; la marge de 22 studs en 0,4 s est la limite haute d'un client modifié, comme le garde le tolère déjà.

### Labyrinthe, module 7d (coffres et salle piégée)

- **Trésor** (salle cachée, UN par expédition) : coffre au centre avec une invite à MAINTENIR (1,2 s), 10 Fragments. **Salle piégée** (UNE par expédition) : grille de 5 x 5 dalles autour d'un coffre central ; toutes les 2,2 s, 5 dalles clignotent en orange
  (1,3 s d'avertissement) puis frappent en rouge (0,5 s) : 15 points de vie, UNE fois par vague et par joueur ; coffre de **5 Fragments** (petite récompense : un risque, pas un jackpot ; `Labyrinth.Chests.trap.fragments = 0` pour ne rien donner).
  Tout est en données dans `Config/Labyrinth` (`Chests`, `Trap`). Coffres et dalles sont créés au départ (`LabyrinthService.populate`) et détruits à la libération ; la salle piégée n'est simulée (10 Hz) que tant qu'un joueur y est.
- **Paiement** : jamais en cours de route. L'ouverture ajoute au `bonus` de l'expédition ; `ExpeditionLobbyService.finish(..., bonus)` le transmet à `RewardService` qui l'ajoute aux Fragments de fin, borné à 15 et protégé par le journal idempotent. Un joueur éliminé en route
  touche les Fragments de défaite sans le bonus. **Vérifié en jeu** : 55 Fragments = 40 (victoire) + 10 + 5, une caisse, accessoires détruits.
- **Relecture anti-triche** : aucun problème critique ; ouverture seulement par un joueur du groupe, debout, présent dans la salle du coffre, une fois (drapeau posé avant tout). **Corrigé** : un joueur croisant plusieurs dalles frappées ensemble ne prend plus qu'un coup par vague.
- **Accepté / à décider** : le bonus est versé EN ENTIER à chaque membre présent à la fin (4 joueurs = 15 chacun, pas 15 partagés) ; la durée du maintien n'est vérifiée que par le client (sans impact : coffre unique, joueur dans la salle).

### Textes du labyrinthe et bonus des coffres (retour de l'utilisateur, 2026-11-02)

- **Bonus des coffres : 15 Fragments POUR CHAQUE membre présent à la fin** (validé : « 15 chacun c'est bien »), pas un partage.
- Le compteur du haut devient « Salles 0/3 » (EN : « Rooms 0/3 ») et le message de victoire « Anubis est vaincu » : il n'y a plus de vagues, seulement des salles gardées.

### UI module 10a : écran de fin d'expédition (2026-11-02)

- **Pas de Figma** : l'utilisateur ne sait pas s'en servir ; le serveur MCP de Figma est quasi inutilisable en gratuit (20 appels par mois) et demande un siège Full ou Dev payant (200 appels par jour sur Professional) pour des limites réelles. Décision : les interfaces sont construites
  directement dans le jeu (Luau, formes et textes), l'utilisateur donne ses retours sur capture. Les images (icônes) viendront plus tard, par export PNG ou par les outils de Studio.
- **Écran de fin** (`EndScreenUI`, modal centré 380 x 340 au plus, jamais plus haut que 92 % de l'écran) : titre (VICTOIRE ! doré, « Expédition terminée » bleu doux, sans reproche en cas de défaite), Fragments qui comptent jusqu'au total, détail (récompense de base, bonus des coffres),
  caisse obtenue ou « stock plein : converti en N Fragments », boutons « Ouvrir la caisse » et « Continuer » (52 px de haut). Il remplace le bandeau de `CrateUI`.
- **Contrat** : `RewardSummary` envoie maintenant `{ outcome, base, bonus, converted, crate }` = ce qui a VRAIMENT été versé (le serveur a déjà tout payé). Le client lit prudemment (valeurs non finies ou absurdes ramenées à 0).
- **Vérifié en jeu** : 3 cas (victoire + caisse + bonus, fin sans caisse, caisse convertie) et données absurdes ; carte dans l'écran, sans défilement ; vraie défaite : écran reçu avec +10 Fragments.

### UI module 10a, passe d'identité : thème ÉGYPTE (retour de l'utilisateur : « c'est l'écran le plus basique du monde », 2026-11-02)

- **Direction artistique retenue (proposée par Claude, à valider sur capture)** : nuit de lapis-lazuli, or, sable, turquoise ; titres en police `Antique` dans un cartouche couleur sable ; cadre doré à double filet avec ornements en équerre aux quatre coins ; soleil ailé en haut ; rayons de lumière dorés qui tournent
  lentement derrière la carte ; éclats dorés qui montent à la victoire ; gemme turquoise devant les Fragments ; chiffre doré qui brille une fois le total atteint ; coffre doré dessiné en formes pour la caisse ; défaite = soleil argenté, sans rouge ni reproche.
- **Tout est dessiné en code** (cadres, dégradés, formes) : aucune image importée, donc net à toutes les tailles. Les outils de Studio ne génèrent pas d'images d'interface (`generate_texture` retexture des modèles 3D) ; de vraies illustrations (œil d'Horus, scarabée, hiéroglyphes) demanderont des images
  faites ailleurs (Figma ou autre), à importer par `upload_image`. Limite assumée : le rendu n'est pas jugé à l'écran par Claude, seulement mesuré ; les retours de l'utilisateur sur capture pilotent la suite.
- **Réutilisable** : `cornerOrnament`, `gem`, `wingedSun`, `chestIcon`, `rays`, `sparkles` sont des briques pour les prochains écrans (roulette des caisses, panneau du portail) : même cadre, même palette.
- Vérifié en jeu : 3 cas + données absurdes, tout visible après l'animation, rien ne déborde, aucun défilement nécessaire à 380 x 340.

### UI : défauts de rendu trouvés sur capture (retour de l'utilisateur : « ça bloque là », 2026-11-02)

- **Bug** : la carte s'affichait VIDE (fond et filet seulement). Cause : la carte et son filet avaient un `ZIndex` (2) plus haut que leurs enfants (1) ; ils recouvraient tout leur contenu. **Règle** : ne jamais donner à un parent un `ZIndex` supérieur à ses enfants ; le `ScreenGui` fixe
  `ZIndexBehavior = Sibling`. Les modules `CombatUI`, `CrateUI` et `MazeMapUI` utilisent des `ZIndex` : à repasser en vérifiant visuellement.
- **Outil découvert** : `screen_capture` fonctionne aussi en mode Play : Claude peut maintenant VOIR le rendu des interfaces et le juger avant de livrer (à faire systématiquement). Le serveur MCP de Figma reste inutile pour l'instant.
- **Autres défauts corrigés après capture** : un `UIStroke` sur un bouton contourne son TEXTE (mode `Border` pour la bordure) ; un `UIGradient` sur un bouton teinte aussi son texte (bouton = cadre décoré + bouton transparent par-dessus) ; ornements des coins recouverts par les boutons ; éclats dorés qui passaient devant le texte
  (ils montent maintenant sur les côtés) ; carte trop petite sur grand écran (échelle selon la hauteur, 1 sur téléphone, jusqu'à 1,7) ; grand vide en cas de défaite (hauteur de la carte selon son contenu).

### UI module 10b : roulette d'ouverture des caisses et module partagé EgyptUI (2026-11-02)

- **Style validé par l'utilisateur** (« simple et efficace ») : on garde le thème égyptien sobre. Ses briques sont maintenant dans `EgyptUI` (palette, carte modale à cadre doré, soleil ailé, cartouche, boutons, gemme, coffre, rayons, éclats) et servent à `EndScreenUI` et `CrateRouletteUI` (et serviront au panneau du portail).
- **Roulette** (`CrateRouletteUI`, remplace l'ancien écran de résultat de `CrateUI`) : le SERVEUR tire et pose les reliques, le client ne fait que MONTRER `CrateResult`. Une relique : une bande de 40 cartes qui défile (3,6 s, freinage progressif) et s'arrête pile sous le repère doré sur la vraie relique ; les 39 autres cartes sont des
  figurants tirés selon les chances affichées de la caisse (purement visuel). Plusieurs reliques (lot de 10 au plus) : cartes dorées face cachée retournées une à une (0,3 s). Toucher l'écran termine l'animation. Fin : nom, rareté, revenu, « en attente d'une vitrine » ; totaux par rareté pour un lot ;
  flash et éclats dans la couleur de la rareté dès Épique ; boutons « Ouvrir N » (si du stock reste) et « OK ». Lecture prudente des données (entrées invalides ignorées).
- **Échelle des cartes modales** : 1 sur téléphone, jusqu'à 1,7 sur grand écran, réduite si la carte ne tient pas dans 92 % de la hauteur (au lieu de tasser le contenu).
- **Vérifié en jeu** (captures) : bande en cours de défilement et à l'arrêt sur la relique du serveur, lot de 10 en cours de retournement et terminé, écran de fin inchangé après refactor. **Non testé** : le chemin réel `CrateOpen` -> `CrateResult` de bout en bout (pas assez de Fragments dans le profil de test) ; la rotation est montrée par appel direct du module.

### UI module 10c : HUD d'expédition dans le thème égyptien (2026-11-02)

- **Combat** : POUVOIR (or) et ESQUIVE (lapis) sont des disques cerclés d'or avec filet intérieur, texte porté par un bouton TRANSPARENT par-dessus (l'ancien texte était brouillé par un contour qui s'appliquait au texte) ; barre de santé et barre du boss cerclées d'or, remplissage à dégradé BLANC (il multiplie la
  couleur de base qui change avec la vie) ; message de KO cerclé d'or. Compteur « Salles x/3 - temps » en cartouche sombre doré.
- **Carte** : cadre doré, tuiles en dégradé aux couleurs du type avec filet d'or, **icônes dessinées en formes** à la place des lettres : soleil (départ), épées croisées (combat), pyramide (boss), coffre (trésor), mini-grille de dalles avec une case rouge (piège), coche blanche sur vert (vaincu), « ? » pour l'inconnu ; passages en sable.
  Vérifié en capture agrandie ; à taille de téléphone les icônes restent petites mais distinctes par la couleur.
- **Bandeaux d'événements** (`RunBannerUI`) : cartouche sable à liseré d'or sous la flèche (y = 118, largeur écran moins 472, entre la carte et les boutons de combat), file de 4 au plus, 3 s chacun. Le serveur n'envoie qu'une CLÉ (préfixe `run.`) : `run.start`, `run.roomCleared`, `run.treasure`,
  `run.bossOpen` (nouveau : quand les 3 combats sont vaincus). Le toast du musée (`BuyUI`) ignore ces clés.
- **Vérifié** : captures de l'écran d'expédition, du bandeau (déclenché depuis le serveur) et de la carte avec toutes les icônes (plan de test envoyé par le serveur).

### Carte : couleurs seulement, sans icônes (retour de l'utilisateur, 2026-11-02, mobile d'abord)

- « Pas d'icône, juste des couleurs, c'est mieux pour les joueurs mobile » : les icônes dessinées en formes sont retirées (trop petites pour être lues sur téléphone). Une couleur par type, teintes bien écartées : départ sable clair, couloir bleu nuit, **combat rouge**, boss violet, trésor jaune vif,
  piège magenta, salle vaincue vert, inconnu presque noir (sans « ? »). Le bandeau de départ dit « Vaincs les 3 salles rouges » (la couleur remplace le « ! »). Vérifié en capture.
- **Règle** : sur mobile, privilégier la COULEUR et la taille plutôt que les petites icônes ou le texte fin.

### UI module 10d : panneau de départ du portail (2026-11-02)

- Le panneau devient une carte modale du thème égyptien (`EgyptUI.modal`), CRÉÉE à l'ouverture et détruite à la fermeture : titre « Faille » (provisoire) dans le cartouche, statut (gratuite du jour, délai, tickets, ou « recherche de coéquipiers… » avec le temps), puis de gros boutons empilés :
  [Expédition solo] (or) et [Trouver une équipe] côte à côte tant qu'on est libre, [Quitter la file] quand on attend, [Caisses], [Fermer]. Se ferme tout seul en s'éloignant du portail (32 studs) ou en partant en expédition. `ExpeditionUI.open()` est exposé.
- Vérifié en capture (état libre et état en file). Le test de l'ouverture réelle par l'invite du portail n'est pas possible depuis un script (le garde de mouvement ramène le personnage) : à confirmer à la main.

### Équilibrage des Fouilles : constat chiffré (2026-11-02, AUCUNE valeur modifiée ; à décider avec les mesures de la bêta)

Calculs faits à partir des données actuelles (`Config/Relics`, `Config/Crates`) :
- **Revenu moyen par relique** : tapis 101 /s, caisse d'Égypte 147 /s (x1,45, sans compter la pitié). **Valeur moyenne** d'une relique de caisse en pièces du tapis : environ 47 000 (une relique du tapis coûte 31 600 en moyenne).
- **Une victoire** = 1 caisse garantie + 55 Fragments (40 + 15 de coffres, soit 0,46 caisse) = **1,46 caisse**, soit environ **69 000 pièces de valeur** et +214 /s de revenu moyen. En comparaison, 6 vitrines de Communes rapportent 12 /s.
- **Rythme** : si une expédition dure ~10 min, une victoire vaut ~7 000 pièces de valeur par minute ; le rythme visé du tapis (Rebirth 1 = 1 000 000 en 30 à 40 min) est ~28 600 par minute. Les Fouilles ajoutent donc de l'ordre de **un quart** de la vitesse du tapis : raisonnable, pas dominant.
- **Queue de loterie** : médiane d'une caisse = Commune ; au moins Rare 23 %, Épique+ 10,5 %, Légendaire+ 4,5 %, Mythique+ 1,5 % ; Divine ou Secrète : 3 % sur 10 caisses, 14 % sur 50, 26 % sur 100 (pitié garantie à 500). Une Secrète rapporte 100 000 /s : le seuil du Rebirth 1 en 10 secondes. La variance est forte.
- **Plafonds** : 8 caisses garanties par jour, 8 victoires utiles par jour (440 Fragments), 1 expédition gratuite par jour puis délai de 30 min ou ticket.
- **À mesurer en bêta** : revenu moyen avant/après les caisses, durée médiane d'une expédition, taux de victoire (le boss a 1 500 PV, valeur provisoire), part des joueurs qui abandonnent, nombre de Divines/Secrètes par semaine.
- **Questions ouvertes (à trancher par l'utilisateur)** : durée visée d'une expédition (aujourd'hui limite à 10 min, chemin minimal ~5 min) ; la caisse garantie à chaque victoire est-elle trop généreuse (option : une sur deux, ou plafond plus bas) ; prix d'une caisse en Fragments (120 = ~2,2 victoires) ; difficulté du boss et des vagues (jamais testées avec de vrais joueurs, seulement avec un joueur renforcé).

### Suite de tests : relancée en entier (2026-11-02) : 366 vérifications, 0 échec

- Méthode (sans coller le fichier à la main) : copier `tools/studio/run_tests.luau` dans `src/server/Services/ZZTempTests.luau` (NE PAS commiter), laisser Rojo synchroniser Studio arrêté, lancer Play, puis `require(ServerScriptService.Server.Services.ZZTempTests)` côté serveur ; supprimer la copie ensuite.
- Défauts de test corrigés : `VaultRules` utilisé avant sa déclaration ; trois attentes de revenu périmées (la mutation « Dorée » vaut x3 depuis le réordonnancement des mutations d'Égypte : les tests utilisent « Sable » x2) ; le test des musées exigeait exactement 6 vitrines alors que le musée d'un joueur ayant fait des Rebirths en a davantage (maintenant « au moins 6 »).

### Périmètre du thème égyptien (précision de l'utilisateur, 2026-11-02)

- **Le thème ÉGYPTE ne vaut que pour les FOUILLES et les RELIQUES** : écran de fin d'expédition, HUD d'expédition (combat, santé, compteur, carte, bandeaux), roulette d'ouverture des caisses (elle montre des reliques). **Tout le reste garde le thème de BASE** : musée, boutons du HUD (Rebirth, Maison, Alarme, Acheter),
  **portail et son panneau de départ**, écran des caisses (`CrateUI`), tutoriel. 
- **Correction** : le panneau du portail avait été refait en thème égyptien (module 10d) par erreur de périmètre ; il est **revenu à l'ancien style de base** (panneau sombre à filet violet, boutons plats colorés). L'entrée 10d plus haut est donc annulée pour l'apparence ; `ExpeditionUI.open()` n'existe plus.
- Les briques `EgyptUI` ne s'utilisent QUE dans les Fouilles et pour les reliques.

### Durée des expéditions, caisses garanties et CAISSE UNIVERSELLE (décisions de l'utilisateur, 2026-11-02, après /conseil)

- **Durée** : une expédition dure de **5 à 8 minutes au plus**. Limite dure portée à **480 s** (`Combat.Expedition.durationSeconds`, avant 600). Le chemin le plus court vers le boss se parcourt en moins d'une minute ; le reste est le temps des combats, de l'exploration et du boss.
  **À mesurer en bêta** : durée médiane réelle (si elle dépasse 8 min, réduire la grille ou les vagues). Le compteur du haut affiche le temps restant.
- **Caisse garantie à chaque victoire** : celle d'ÉGYPTE (inchangé). Les caisses d'Égypte gardent le thème égyptien (écrans et roulette).
- **Nouvelle caisse UNIVERSELLE** (« lambda ») : reliques de TOUTES les ailes (`wing = Crates.AnyWing`), achetée en Fragments (jamais en Robux). **Prix et cotes décidés par Claude sur délégation** (« essaye de trouver un prix »), après /conseil :
  4 avis sur 5 pour des cotes INTERMÉDIAIRES (optimiste, pessimiste, performance, rentabilité) à environ 120 Fragments ; le pragmatique préférait les cotes du tapis à 90. **Retenu : 120 Fragments, cotes Commune 53,05 / Peu commune 25 / Rare 12,3 / Épique 5,7 / Légendaire 2,7 / Mythique 1 /
  Divine 0,2 / Secrète 0,05 (somme 100), pitié identique à l'Égypte** (Rare ou mieux toutes les 10, Divine ou mieux toutes les 500). Revenu moyen ~132 /s (tapis 101, Égypte 147) : à prix égal elle rapporte un peu moins que l'Égypte, mais donne accès à toutes les ailes (collection) et gagnera en valeur à mesure
  que les ailes arrivent ; garde-fou testé : elle ne devient JAMAIS plus rentable que l'Égypte (par caisse ni par Fragment) ni moins que le tapis.
- **Limite connue** : tant qu'une 2e Aile n'existe pas, la caisse universelle ne contient que des reliques égyptiennes (donc moins bonne que celle d'Égypte pour le même prix) : à masquer ou à ne mettre en avant qu'avec une 2e Aile. Risque noté par le conseil : dilution (une relique précise passe de 1/24 à ~1/190
  dans sa rareté avec les 8 ailes) : prévoir une pitié par Aile ou par Codex plus tard. Prix à régler par pas de 10 en bêta (répartition des Fragments dépensés entre les deux caisses, retours J1 et J7).
- **Technique** : `Config/Crates` gagne `theme` ("egypt" ou "base") ; `RelicFactory` indexe les reliques aussi sous « toutes ailes » ; `CrateRules.coverageValid` accepte `AnyWing` ; `CrateUI` (thème de base) a un sélecteur de caisse (stock, chances, pitié par caisse, badge = stock total) ; `CrateRouletteUI` choisit son thème
  d'après la caisse (nouveau `BaseUI`, mêmes fonctions qu'`EgyptUI`) ; l'écran de fin ouvre la caisse de la victoire. Le serveur (achat, ouverture, pitié, stock par caisse) était déjà générique. Tests de configuration pour TOUTES les caisses (386 vérifications, 0 échec).

### Caisse unique « basique » et thème MUSÉE pour toute l'interface de base (retours de l'utilisateur, 2026-11-02)

- **Caisses** : la caisse d'Égypte est RETIRÉE ; il ne reste qu'une caisse, **« Caisse »** (id `basic`, nom sans le mot « universelle »), visible, reliques de TOUTES les ailes, 120 Fragments, mêmes cotes intermédiaires et même pitié (voir l'entrée précédente), **garantie à chaque victoire**
  (`Crates.Rewards.victoryCrate = "basic"`). **Migration** (`DataService`) : les anciennes caisses d'Égypte d'un profil deviennent des caisses basiques, une pour une. Le sélecteur de caisse de `CrateUI` reste (masqué tant qu'il n'y a qu'une caisse). Tests : 379 vérifications, 0 échec.
- **Thème de base = thème MUSÉE** (« c'est censé être un genre de musée, fais un truc beau ») : `BaseUI` devient la bibliothèque du thème : **noyer sombre** (panneaux), **laiton** (cadres, filets, bouton principal), **cartel crème** à texte encre en serif (titres), **vert de musée** (actions positives), **velours bordeaux** (alertes), bronze (secondaire),
  bois (indisponible). Appliqué à : pièces, bouton d'achat, carte de relique, Maison, Alarme, filet, bandeau d'alerte de vol, Rebirth et sa confirmation, tutoriel, écran des caisses, **panneau du portail**, roulette d'ouverture (la caisse est en thème de base). Les Fouilles et les reliques (écran de fin, HUD d'expédition) gardent le thème égyptien.
- **Défaut hérité corrigé** : la rareté Secrète est presque noire, donc illisible sur un fond sombre (liste des chances, roulette) : `EgyptUI.readable` l'éclaircit ; le vert de Rebirth en texte est éclairci aussi.
- **Reste** : l'utilisateur propose de trouver de l'inspiration (images de référence) : à utiliser pour affiner le style musée (le premier jet est volontairement sobre : aplats, bordures de laiton, cartels).

### Conformité : PolicyService (2026-11-04, aucun achat Robux ajouté)

- `PolicyRules` (pur, testé) : transforme la réponse de `GetPolicyInfoForPlayerAsync` en décision. **Restrictif au moindre doute** : achats aléatoires payants restreints sauf si `ArePaidRandomItemsRestricted == false` explicite ; échange d'objets payants interdit sauf si `IsPaidItemTradingAllowed == true` explicite.
- `PolicyService` (serveur) : lit la politique à l'arrivée, la garde en mémoire (restrictive tant qu'elle n'est pas connue ou si l'appel échoue), publie `PaidRandomRestricted` / `PaidTradingAllowed` en attributs d'affichage. API : `mayOfferPaidRandom(player)`, `mayTrade(player, itemIsPaid)`.
- **À faire par les futurs systèmes** : la boutique de caisses payantes doit appeler `mayOfferPaidRandom` côté serveur et, si faux, proposer l'achat direct au prix de la valeur attendue ou la version gratuite ; l'échange (MAJ 3) doit appeler `mayTrade` pour les DEUX joueurs. Rien ne les appelle encore (aucune caisse payante, pas d'échange).
- Non relancé en Play : tests ajoutés à `run_tests.luau` (lint propre), à exécuter avec la méthode habituelle.

### Boutique phase 2 : option B (conseil + choix de l'utilisateur « go », 2026-11-04)

- **Ajoutés** (identifiants Roblox à 0 = « Bientôt » tant que non créés) : passe **Vitesse +20 %** (149), passe **Coffres +3** (249), **Pack de pièces L** (699, 120 min de revenu, minimum 24 000).
- **Reportés** : Potions de chance (lot 2 après la bêta ; boost sur le tapis partagé, expiration en `os.time()`), Alarme instantanée (risque « immunité au vol vendue »), Tickets de fouille (à revoir avec le contenu des Fouilles).
- **Vitesse** : multiplicateur nommé `pass` posé par `MonetizationService.publish` (serveur seul). **Ignoré pendant le port d'une relique volée** (`MovementService.computeSpeed`) : le payant n'aide jamais à fuir (demande du conseil pessimiste).
- **Coffres +3** : `MuseumService.usableVault` compte `data.extraVaults + ProductRules.extraVaults(passes)` (socles déjà construits, 5 au total).
- **Boutique mobile** : passes et packs dans des rangées qui défilent au doigt (la 5e carte dépasse pour inviter à défiler) ; les panneaux Boutique, Catalogue et Pass de Saison passent au-dessus des boutons du HUD (DisplayOrder 16). Reste : le bouton Rebirth (gui 9) passe sous ces panneaux, mais ses propres fenêtres peuvent être recouvertes par les trois boutons de menu.
- Test modifié : « pass +20 % et port » attend maintenant 12,8 (bonus ignoré), plus 8 vérifications ajoutées (suite : 479 vérifications, seul ce test attendait l'ancien comportement).

### Rebirth : reliques précises exigées, gardées, 30 niveaux (idée de l'utilisateur + conseil, 2026-11-04)

- **Règle** : chaque Rebirth exige une ou plusieurs reliques PRÉCISES (`Config/Rebirth.Levels[n]` = ce qu'il faut pour gagner le niveau n). Elles ne sont **jamais consommées** et sont **protégées du reset** (même sous Légendaire). Elles doivent être en vitrine ou en coffre, pas visées ni portées par un voleur. Le serveur revérifie au moment du Rebirth (`RebirthRules.evaluate`, pure, partagée avec l'écran).
- **Rythme** (proposé par l'utilisateur) : [t], [t,t], [t+1], [t,t+1], [t+1,t+1], puis plus haut (Rare -> Épique -> Légendaire -> Mythique -> Divine -> Secrète). **Niveau 10 = porte de l'Aile suivante** : en plus, un **set de 8 reliques différentes** de l'Aile précédente. **Niveaux 20 à 30 = durs** : Divine/Secrète/Mythique plus 1 à 5 reliques qui doivent porter une mutation (`mutated`).
- **Niveaux jouables** : 30 lignes (Égypte seule). Un niveau sans ligne affiche « Bientôt » et refuse le Rebirth (`err.rebirth.soon`) : ajouter des lignes (ou des raretés/Ailes) suffit à les ouvrir. Niveaux de Rebirth des Ailes (provisoires) : Antiquité 10, Préhistoire 18, Renaissance 26, Aztèque 34, Viking 40, Moderne 45, Alien 50.
- **Risque connu** : le blocage par la malchance (surtout les niveaux 20+, mutation sur une Divine/Secrète). Remède prévu si la bêta le montre : pitié ciblée sur les reliques exigées, jamais de Robux obligatoire. Les niveaux 20+ sont **à régler en bêta** (valeurs provisoires).
- **Écran** (mobile) : une pastille par relique exigée (✓ vert / ✗ rouge, bordure à la couleur de rareté), pastilles « Mutées x / y » et « Set Égypte x / 8 », bouton « RELIQUES MANQUANTES » tant qu'il en manque. Panneau 540 x 394 ; sous-titre et 3e ligne des colonnes retirés pour gagner de la place.
- Tests : 496 vérifications, 0 échec (config valide, 30 niveaux, protection, verrouillage, mutations, set de 8).

### Plaques au sol à la place des boutons de menu (demande de l'utilisateur, 2026-11-04, mobile d'abord)

- **Boutons transformés en plaques** : Boutique, Catalogue, Pass de Saison, Rebirth (menus qui ouvrent une fenêtre). **Restent des boutons** : Acheter (contextuel, doit être immédiat), Filet (urgence pendant un vol), Alarme, boutons de combat.
- `PlatesView` (client, local, rien de répliqué) pose 4 plaques dans MON musée, près de l'entrée (z = -16,2, au repère du sol), avec étiquette en studs au-dessus ; marcher dessus ouvre la fenêtre (`BaseUI.openPanel`) ; la plaque s'éclaire. Le serveur valide toujours chaque action. Interrupteur `Settings.UI.menuMode` : « plates » (défaut) ou « buttons » (anciens boutons du HUD).
- Testé en Play : les 4 plaques ouvrent bien leur fenêtre. Limite : les plaques sont dans le musée seulement ; sur la plaza ou en expédition, il n'y a plus de bouton de menu (à reconsidérer : plaques sur la plaza, ou bouton Maison/menu).

### Courbe d'économie du Rebirth : OPTION C (conseil + choix de l'utilisateur « go C », 2026-11-04)

- **Seuil de pièces = revenu moyen visé x durée visée**, en TABLE (`Config/Rebirth.Levels[n].coins`, arrondie à 2 chiffres) ; durée visée = 35 min au niveau 1 puis +10 min par niveau (5 h 25 au niveau 30). Revenu moyen visé : 476 /s (niv. 1), 2 000 (5), 14 000 (10), 140 000 (20), 600 000 (30), interpolé géométriquement. Seuils : 1 M, 9 M (niv. 5), 100 M (10), 1,9 Mrd (20), 12 Mrd (30). Le conseil préférait C (durée contrôlée, packs de pièces utiles sans casser la progression) ; l'optimiste, le pragmatique et la performance préféraient A. **À régler en bêta** : mesurer la durée réelle par niveau, ajuster d'abord `incomeBonus`, puis les lignes de la table.
- **Revenu permanent** : +8 % par niveau (`Settings.Rebirth.incomeBonus`), x3,4 au niveau 30 (avant : +25 %, x8,5).
- **Récompenses** : Aile 2 (Antiquité) au Rebirth 10, Aile 3 (Préhistoire) au 20 (autres Ailes provisoires : 32, 38, 44, 48, 50) ; **Rebirth 30 : la Relique du Conservateur** (Secrète spéciale, `obtainable = false` : jamais sur le tapis ni en caisse) avec une chance de mutation x8 (`RelicFactory.rollMutationOnly`), offerte une seule fois ; titres cosmétiques provisoires aux niveaux 1-5, 7, 10, 13, 16, 20, 25, 30.
- **À surveiller** : un pack de pièces payant ne doit pas sauter des niveaux (plafond de valeur par pack à ajouter avant la monétisation des packs).
- Liste complète des 30 niveaux : `docs/REBIRTHS.md`. Tests : 510 vérifications, 0 échec.

### Hub des menus sur la plaza (demande de l'utilisateur, 2026-11-04)

- Les plaques quittent le musée : elles sont dans un lieu COMMUN, le **Hub des menus** (« Services du musée »), à (-30, 0, 36), au sud-ouest du tapis, symétrique de la Faille (nord-ouest). Décor provisoire construit en local (estrade, mur du fond, enseigne) ; **pour le vrai décor 3D**, créer dans Workspace un modèle `MenuHub` contenant des parts `Plate_shop`, `Plate_catalogue`, `Plate_season`, `Plate_rebirth` : `PlatesView` les utilise telles quelles. Testé en Play : la plaque Rebirth ouvre l'écran.

### Rebirth par chapitres d'Aile : OPTION A validée (conseil 5/5 pour A + « je valide » de l'utilisateur, 2026-11-04)

- **Un seul compteur global** `data.rebirths` (revenu, vitrines, seuil) ; le **chapitre est une étiquette** sur une tranche de niveaux : `Config/Rebirth.Chapters` (Musée 1-10, Égypte 11-20, Antiquité 21-30 « bientôt »), `RebirthRules.chapterOf` / `isChapterEnd` / `playableLevels`. Aucune migration de sauvegarde. Toute lecture du niveau passe par `RebirthRules`, pour pouvoir passer à un compteur par Aile plus tard (option B) sans tout réécrire.
- **Jouable aujourd'hui : 20 niveaux** (au lieu de 30 égyptiens avec mutations obligatoires dès le 20). Chapitre Musée : exigences par RARETÉ (`rarities` : « une relique de cette rareté ou mieux », en attendant l'Aile de base) ; chapitre Égypte : reliques PRÉCISES. Fin de chapitre (10 et 20) : set de 8 reliques + titre ; le Rebirth 20 offre la Relique du Conservateur (mutation x8) et débloque l'Aile Antiquité (niveau d'Aile : Antiquité 20, Préhistoire 30, Renaissance 40, Aztèque 50, Viking 60, Moderne 70, Alien 80 ; `maxLevel` 100).
- **Durées par chapitre** (la règle +10 min par niveau ne tient pas sur 80+ niveaux) : Musée 35 min +6 par niveau (1 h 29 au niveau 10), Égypte 70 min +8 (2 h 22 au niveau 20) ; les durées repartent plus bas à chaque chapitre. Seuils de pièces recalculés (1 M, 7,1 M au niveau 5, 64 M au 10, 1,2 Mrd au 20). Pastille de chapitre sur l'écran Rebirth (« Chapitre : Égypte (3 / 10) »).
- **Risque suivi** : chapitre suivant sans contenu = « Prochain Rebirth : bientôt » (pas de blocage dur) ; le chapitre Musée sera refait avec les reliques de l'Aile de base. Tests : 520 vérifications.

### Aile de base « Classique » (art classique, 32 reliques) (demande de l'utilisateur, 2026-11-04)

- **Thème** : l'art classique (Le Penseur de Rodin, La Joconde...). **Nom provisoire : « Classique »** (id `Masters`, clé `wing.masters`, facile à renommer dans le Locale). **Ordre des Ailes** : Classique (de base, Rebirth 0), Égypte (Aile 1, Rebirth 10), Préhistoire (Aile 2, Rebirth 20), puis Renaissance 30, Aztèque 40, Viking 50, Moderne 60, Alien 70 (l'Antiquité disparaît de la liste).
- **32 reliques** en pyramide 7 / 6 / 5 / 4 / 4 / 3 / 2 / 1 (de Commune à Secrète) ; Secrète = La Joconde. Œuvres d'auteurs morts depuis plus de 70 ans seulement (pas de Dalí, Picasso...). **4 mutations** propres à l'Aile : Cadre doré x2 (5 %), Marbre x3 (2 %), Craquelé x6 (0,5 %), Chef-d'œuvre x10 (0,1 %) (valeurs provisoires).
- **Tapis** : chaque spawn tire une Aile parmi celles ACTIVES et débloquées par au moins un joueur du serveur (`ConveyorService.pickWing`) ; Aile par défaut de `RelicFactory` = Galerie. **Limite** : sur un tapis partagé, un joueur sous le Rebirth 10 ne peut pas acheter les reliques d'Égypte qui apparaissent (message « Aile verrouillée ») ; à régler avec le matchmaking par niveau de Rebirth ou en pondérant les Ailes.
- **Rebirth** : chapitre 1 (niveaux 1 à 10) = reliques PRÉCISES de la Galerie (Grande Vague, Naissance de Vénus, ..., Penseur, David...), niveau 10 = set de 8 de la Galerie + Aile Égypte ; chapitre 2 (11-20) inchangé ; le type d'exigence « rareté ou mieux » reste disponible (testé) pour les futurs chapitres.
- **Point ouvert** : les œuvres Renaissance (Joconde, David, La Cène...) sont dans la Galerie alors qu'une Aile « Renaissance » est prévue plus tard : à redéfinir (sans les reprendre) le moment venu. **Codex** : 4 sets (Galerie) + 3 (Égypte) = +35 % mais plafonné à +25 % (`Codex.maxBonus`) : à recalibrer. Les modèles 3D des 32 reliques restent à faire (Blender).
- Tests : 556 vérifications, 0 échec.

### Nom « Classique », bonus de set PAR AILE, matchmaking, remise à zéro (demandes de l'utilisateur, 2026-11-04)

- **Nom de l'Aile de base : « Classique »** (EN « Classic », id `Classic`, clé `wing.classic`). Remplace « Galerie des Maîtres » partout (config, textes, docs).
- **Bonus de set du Catalogue = PAR AILE** : +5 % par set de 8 reliques d'une Aile, appliqué UNIQUEMENT au revenu des reliques de cette Aile (Classique : 4 sets = +20 % sur ses reliques ; Égypte : 3 sets = +15 % sur les siennes). Plus de bonus global ni de plafond global : `Codex.maxBonus` = plafond PAR Aile (25 %). Calculé par relique dans `MuseumService.getIncomeData` (`CodexRules.bonuses`), publié en attributs `CodexBonus_<Aile>` ; l'écran Catalogue affiche le bonus de l'Aile choisie.
- **Matchmaking par niveau de Rebirth** : palier = nombre d'Ailes ACTIVES débloquées (`MatchmakingRules.bracketFor` : palier 1 = Classique seule, palier 2 dès le Rebirth 10 avec l'Égypte...). `MatchmakingService` : le serveur prend le palier de son premier joueur ; un joueur d'un autre palier est renvoyé vers un serveur du bon palier (annonces MemoryStore, battement 30 s, expiration 90 s) ou vers un nouveau serveur réservé ; au plus 2 renvois, jamais en cours de partie, inactif dans Studio (`Settings.Matchmaking`). **Le tapis** ne tire que parmi les Ailes que TOUS les joueurs du serveur ont débloquées (`pickWing`) : personne ne voit passer une relique qu'il ne peut pas acheter, même sur un serveur resté mixte. **Non testable dans Studio** (règles pures testées : paliers, Ailes communes, choix de serveur) : à valider sur un jeu publié.
- **Remise à zéro de tous les comptes** : `Settings.Data.storeName` passe à `PlayerData_v2` ; chaque joueur repart d'un profil vierge. **Rien n'est effacé** : les anciennes données restent dans `PlayerData_v1` (revenir à v1 les rend). Vérifié dans Studio : Rebirth 0, pièces de départ.
- Tests : 570 vérifications, 0 échec.

### Tutoriel v2 : plus interactif, explique les Ailes, les Fouilles et le Rebirth (demande de l'utilisateur, 2026-11-05)

- **9 étapes** (avant : 3), toujours pilotées par `Config/Tutorial` : relique offerte, achat sur le tapis, vol du mannequin (inchangés), puis **plaque Catalogue** (marcher dessus), **explication des Ailes** (« Compris »), **aller à la Faille** (ouvrir l'écran des Fouilles), **explication des Fouilles** (« Compris »), **plaque Rebirth**, **fin**. Compteur « Étape n / 9 » dans la bulle ; la flèche et le trait au sol pointent la plaque ou la Faille ; « Passer » reste toujours là.
- **Validation** : les étapes de départ restent validées par le serveur (cadeau, achat, vol : seules à avoir une récompense). Les étapes d'explication sont validées par une ACTION du client (`TutorialAction`, liste blanche `Tutorial.ClientActions` de 6 noms : `ui_catalogue`, `ui_rift`, `ui_rebirth`, `ack_wings`, `ack_rift`, `ack_end`) : sans effet sur l'économie, un client truqué ne gagne rien en les envoyant ; une action arrivée en avance est mémorisée.
- `BaseUI.onPanelOpened` / `notifyPanelOpened` annoncent l'ouverture d'une fenêtre (plaque, bouton ou Faille). La relique offerte devient `art_palette` (Aile Classique : l'Égypte est verrouillée jusqu'au Rebirth 10).
- **Limites** : les textes d'explication sont longs (6 lignes) : à raccourcir après un test sur téléphone ; un compte qui avait fini l'ancien tutoriel (3 étapes) reprendrait à l'étape 4 (sans objet ici, comptes remis à zéro) ; la flèche au-dessus des plaques est cachée par leur étiquette (le trait au sol suffit). Chaîne serveur complète (cadeau, achat, vol, puis ack) non rejouée de bout en bout dans Studio : testée par la liste blanche et l'affichage de chaque étape. Tests : 576 vérifications.

### Message de bienvenue (demande de l'utilisateur, 2026-11-05)

- Nouvelle étape 1 du tutoriel, `welcome` (carte centrale, `card = true`) : nom du jeu **RELIC RUSH** (titre de travail), « Bienvenue, conservateur ! », le but (« bâtir la plus grande collection ») et trois points (acheter sur le tapis, protéger/voler, Rebirth), bouton « C'est parti ! » (`ack_welcome`). Le tutoriel passe à 10 étapes. Le minuteur du cadeau démarre maintenant quand l'étape « relique offerte » devient courante (`TutorialService.armGift`), pas à l'arrivée. Tests : 576 vérifications.

### Profil vierge à chaque Play en Studio (demande de l'utilisateur, 2026-11-05)

- `Settings.Dev.freshStudioProfile = true` : en Studio SEULEMENT, `DataService` ajoute l'heure de démarrage au nom du store de test (`PlayerData_v2_Studio_<heure>`), donc chaque Play repart d'un profil vierge (tutoriel à l'étape 1, Rebirth 0). La production n'est jamais concernée (garde `RunService:IsStudio()`). Mettre `false` pour garder la progression d'un Play à l'autre. Vérifié : TutorialStep 1, Rebirth 0, pièces de départ.

### « Passer l'étape » + chemin au sol en chevrons (demandes de l'utilisateur, 2026-11-05)

- **Passer = UNE étape** : `TutorialSkip` valide seulement l'étape COURANTE (`TutorialService.complete`), jamais tout le tutoriel ; rien n'est donné ; un double tap ne saute pas deux étapes (0,5 s) ; sur la dernière étape, cela termine le tutoriel ; si le vol d'entraînement est sauté en portant la relique, le port est nettoyé. Bouton renommé « Passer l'étape » / « Skip step ». Vérifié en Play : 1 tap = 1 étape, double tap = 1 étape.
- **Chemin au sol** : le trait plat devient une file de **14 chevrons dorés « > »** (deux barres néon inclinées) qui avancent vers la cible comme sur un tapis roulant (3 studs/s, un tous les 4,5 studs), estompés au loin et près de la cible, masqués à moins de 7 studs. Pièces locales réutilisées (aucune création par image). Un vrai décor 3D (dalles lumineuses, particules) pourra les remplacer plus tard ; le code ne dépend que de la cible.

### Tutoriel : « Bien joué ! », présentation Catalogue + Rebirth d'affilée, socle d'entraînement ; monde plus grand (demandes de l'utilisateur, 2026-11-05)

- **Message « Bien joué ! »** après chaque étape (`doneKey`) : carte verte au centre avec une petite explication, visible 5 s ou plus selon la longueur, ne bloque rien ; pas affiché quand l'étape a été sautée avec « Passer l'étape ».
- **Présentation d'AFFILÉE** : plaque Catalogue, explication des Ailes, plaque Rebirth, explication du Rebirth (nouvelle étape `rebirthInfo`, action `ack_rebirth`), puis la Faille et les Fouilles. **11 étapes** ; 8 actions client autorisées.
- **Mannequin remplacé par un SOCLE avec une relique** (colonne de marbre, relique dorée qui tourne et flotte) ; même mécanique de vol d'entraînement (maintenir 3 s, courir chez soi), textes mis à jour.
- **Catalogue** : la rangée d'onglets d'Aile dépassait à droite (« AILE 8 » coupé) : onglets plus étroits.
- **Monde** (décor dans la PLACE, à sauvegarder avec Ctrl+S) : les 12 musées sont écartés (rayon 115 -> 150), le tapis et la Faille sont agrandis de x1,3 (`Model:ScaleTo`, attribut `Scaled`), le Hub des services du musée aussi (plateforme 13 x 36, plaques 6,5, reculé à z = 44 pour ne pas toucher la Faille). `tools/studio/build_museums.luau` utilise le nouveau rayon ; les scripts du tapis et de la Faille portent une note : refaire `ScaleTo(1.3)` après les avoir rejoués. Tests : 577 vérifications.

### Messages « Bien joué » SEULS, socle identique aux musées posé au sol, piste de saison (demandes de l'utilisateur, 2026-11-05)

- **Séquence** : après une étape, le message « Bien joué ! » s'affiche SEUL (bulle, bouton, flèche et chemin masqués), puis l'étape suivante apparaît à la fin du message (4,5 s minimum, plus si le texte est long). L'état serveur avance tout de suite ; seul l'affichage attend. Vérifié en Play (message visible, bulle cachée, puis bulle).
- **Socle d'entraînement = la vitrine des musées** (copie du socle 1 de mon musée, mêmes dimensions et matière), **posé sur le sol de la plaza** (rayon vers le bas pour trouver le sol : plus de lévitation) avec une relique **commune** (`Tutorial.PedestalItem` = Chevalet) qui flotte et tourne dessus comme dans les vitrines (`MuseumView.showStatic`). Aucune invite de vente ou de coffre dessus ; l'invite « Voler » du tutoriel est inchangée.
- **Pass de Saison** : sur les captures de l'utilisateur la piste restait vide ou décalée ; la piste est maintenant complétée après la mise en page et à chaque redimensionnement, avec une largeur visible minimale de 520 (la fenêtre pouvait mesurer 0 un instant à l'ouverture). Non reproduit dans Studio (la piste s'y affichait bien) : correctif de précaution, à confirmer sur l'appareil de l'utilisateur. Tests : 578 vérifications.

### Tapis EN ANNEAU, plus grand ; piste de saison (demandes de l'utilisateur, 2026-11-05)

- **Tapis circulaire** : les reliques font presque le tour (340 degrés, trou de 20 entre l'arrivée et le départ) en 40 s ; **rayon 48** (arc ~284 studs ; le tapis droit faisait 104, soit plus de 2,7x). Valeurs dans `Settings.Conveyor.ring` (centre, rayon, angle de départ, arc, hauteur), lues par `ConveyorPath.getPosition(spawnTime, now)` (serveur : validation de l'achat ; client : animation) et par `tools/studio/build_conveyor.luau` (anneau de segments tous les 5 degrés, rails dorés, repères `ConveyorStart` / `ConveyorEnd`, deux balises). Les reliques avancent à ~7 studs/s (2,6 avant) : un joueur à pied (16 studs/s) les rattrape. **Limite** : `buyRange` (14) inchangé ; le tapis est plus long à surveiller depuis le centre.
- **Disposition de la plaza** : la Faille (ouest, -80, -34) et le Hub des services (-80, 34) sont reculés hors de l'anneau ; le point d'apparition par défaut est au centre. Le décor est dans la PLACE (Ctrl+S).
- **Pass de Saison (suite)** : en plus de la complétion après mise en page, la piste est maintenant vérifiée **à chaque image** tant que la fenêtre est ouverte (le défilement tactile ou à l'inertie peut ne pas signaler chaque pas) et redessinée dès que la position change. Reproduction impossible dans Studio : à confirmer sur l'appareil de l'utilisateur ; sinon, supprimer la virtualisation (environ 500 éléments pour 60 paliers). Tests : 582 vérifications.

### Tapis agrandi autour de la Faille, 11 joueurs max, un musée devient les Services (demandes de l'utilisateur, 2026-11-05)

- **Anneau agrandi : rayon 55** (arc ~326 studs), `travelTime` 45 s (40 s avant ; l'anneau plus long irait trop vite sinon : ~7 studs/s). La **Faille des Fouilles est au CENTRE de l'anneau** ; le point d'apparition par défaut est reculé hors de l'anneau. Une relique toutes les 6 s : ~7 à 8 visibles.
- **11 joueurs max** : `Settings.Museum.count` = 11 musées de joueurs, `Settings.Matchmaking.roomSize` = 11. **À faire par l'utilisateur** : régler « Max Players » à 11 dans les réglages du jeu (Game Settings > Basic Info) : la propriété `Players.MaxPlayers` est en lecture seule depuis un script. CLAUDE.md mis à jour (11 joueurs, 12e musée = Services).
- **12e musée = « Services du musée »** : attribut `Services = true` et `OwnerUserId = -1` (jamais attribué), sans vitrine, coffre ni point d'apparition ; le sol, les murs et l'enseigne « SERVICES » restent. Les 4 plaques (Boutique, Catalogue, Pass de Saison, Rebirth) y sont posées, alignées au centre du sol (`PlatesView.findServicesMuseum`) ; l'ancienne estrade provisoire sur la plaza n'est qu'un repli. `MuseumService` ignore ce musée (attribution et contrôle des vitrines) ; `build_museums.luau` le crée ; le test vérifie « 11 musées de joueurs + 1 musée de services ». Testé : la plaque Boutique ouvre la boutique. Décor dans la PLACE (Ctrl+S). Tests : 583 vérifications.

### Socle du vol seulement à l'étape 4, messages plus courts (demande de l'utilisateur, 2026-11-05)

- Le socle d'entraînement n'apparaît plus pendant le message « Bien joué » de l'étape précédente : il est créé à la fin du message, avec l'étape du vol (`refreshDummy` attend `holdUntil`). Vérifié en Play : pendant le message, étape 4 côté serveur mais aucun socle ; 5 s plus tard, le socle est là.
- Durée des messages « Bien joué » réduite : `max(3 s, 1,5 s + 0,04 s par caractère)` (avant `max(4,5 s, 2,5 s + 0,06 s par caractère)`), soit environ 3 à 5 s.

### Pass de Saison : fin de la virtualisation (symptôme précis donné par l'utilisateur, 2026-11-05)

- **Symptôme** : au départ tout va bien, puis en faisant glisser la piste les paliers « disparaissent un par un » sans que les suivants apparaissent. Cause probable : la piste ne gardait que les colonnes visibles et les recréait selon la position de défilement ; le défilement tactile (inertie) ne déclenchait pas la recréation, et les colonnes sorties de l'écran étaient détruites. Deux correctifs précédents (complétion après mise en page, vérification à chaque image) n'ont pas suffi sur l'appareil de l'utilisateur.
- **Correctif** : plus de virtualisation. Les **60 paliers sont tous construits** à l'ouverture de la fenêtre (une fois, puis seulement quand l'état change : XP, premium, paliers réclamés) ; le défilement ne touche plus à rien. Coût : ~650 éléments d'interface (mesuré), créés seulement fenêtre ouverte. Vérifié en Play : 60 colonnes à toutes les positions de défilement (0, 1500, 4000, 8000, 11000), aucune erreur. À confirmer sur l'appareil de l'utilisateur.

### Mobile : tutoriel compact, boutons Acheter et Alarme plus petits (demande de l'utilisateur, 2026-11-05, sur captures d'émulateur 650 x 300)

- **Tutoriel** : bulle d'étape 62 % de la largeur (330 px maximum), texte 15 (avant 22), marges réduites, compteur « Étape n / 11 » en petit ; boutons « Compris » 140 x 34 et « Passer l'étape » 100 x 24 ; message « Bien joué » 320 px maximum, texte 14 (avant 21) ; astuces contextuelles aussi en 14 ; carte de bienvenue 430 x 330, 90 % de la largeur / 86 % de la hauteur. Vérifié en capture : la bulle ne recouvre plus le centre de l'écran.
- **Bouton Acheter** : 220 x 56 à l'échelle 0,76 (~167 x 43, cible tactile suffisante), texte 24 **centré** ; la pastille « E » est supprimée (elle décalait visuellement le texte ; la touche E reste active au clavier, mais plus d'indication à l'écran : la priorité est le mobile).
- **Bouton Alarme** : 104 x 34, texte 14 maximum.
- **À mesurer sur appareil** : taille réelle des cibles tactiles (minimum conseillé 44 px) ; au besoin remonter les boutons Compris / Passer.


### Correctifs de l'audit du 2026-11-05 (sur « fais tout » de l'utilisateur, avec une seule exception)

- **Exception voulue par l'utilisateur** : PAS d'interdiction de vendre une relique exigée par le prochain Rebirth ; seulement un message de prévention dans l'invite de vente (« Vendre X - requise pour ton Rebirth ! », `ui.sell.required`).
- **A, équilibre** : le tapis tire l'Aile la plus récente à 70 % (`Settings.Conveyor.newestWingShare`, `MatchmakingRules.pickWing`) ; Rebirth 1 = 700 000 ; chapitre Égypte 95 min +6 par niveau (au lieu de 70 +8) ; R18-R19 exigent UNE autre relique mutée Rare ou mieux (`extraMutated`), R20 une seule mutée ; pitié ciblée des reliques exigées (après 12 caisses sans en voir une, `Crates.RequiredPity`, compteur dans `loot.pity["req"]`) ; pitié Divine toutes les 150 caisses (500 avant) ; plafond de caisses garanties 12 par jour ; revenu hors ligne : 0,5 h au Rebirth 0 puis +0,15 h par niveau jusqu'à 2 h.
- **B, sécurité** : matchmaking sans donnée client (palier de la sauvegarde ou de MemoryStore, renvois comptés par UserId, réservation de place atomique, amis ensemble, palier oublié serveur vide) ; quota de vols, protection et délai d'alarme PERSISTÉS dans le profil (`antiGrief`, `alarmReadyAt`) ; Rebirth : tout est calculé avant la première écriture et l'affichage est dans son propre `pcall` ; `sanitize` valide chaque relique (une relique corrompue est écartée au lieu de bloquer le chargement) et une fonction `migrate` existe ; un passe remboursé est retiré (jamais sur un doute réseau).
- **C, monétisation** : pack L 150 min / 699 R$ ; minimums 5 000 / 20 000 / 60 000 ; un pack ne verse jamais plus de 25 % du seuil du Rebirth en cours ; VIP x1,5 (pas d'alarme gratuite supplémentaire : ce serait une immunité) ; **potions de chance de serveur** (15 min 99 R$, 1 h 249 R$, x2 pour tout le serveur, le temps s'additionne, la puissance non ; identifiants à 0 = « Bientôt ») ; piste premium du Pass : 8 min de revenu au lieu de 5. **Non fait volontairement** : caisses dans la piste premium (la config l'interdit : pas de loterie payante).
- **D, performance** : reliques de vitrine animées seulement à moins de 70 studs et une image sur deux ; boucles « cacher en expédition » remplacées par un seul signal ; `BuyUI` n'écrit qu'au changement ; chevrons du tutoriel : filtre fixe, sol relevé à 10 Hz.
- **E, process** : README, ARCHITECTURE et commentaires remis à jour, tableau des décisions en vigueur en tête de ce journal. **Non fait** : tests automatiques dans `check.sh` (Lune non installé : les tests restent dans Studio), export du décor en fichier (impossible depuis un script), suppression du mode « boutons » (laissé comme secours), bouton « Menu » hors du musée Services.

### Corrections du conseil sur les valeurs (2026-11-05, « applique tout » ; à la bêta TOUT est activé)

- **Bêta = le jeu tel qu'il doit sortir** : Fouilles, Fragments, caisses, Pass de Saison, boutique complète et Rebirth par chapitres restent TOUS actifs (le pragmatique conseillait de reporter Fouilles, caisses, Saison et VIP ; l'utilisateur veut tout tester). À mesurer en bêta : temps jusqu'au Rebirth 1, rétention J1/J7, taux de victoire des Fouilles, usage des caisses.
- **Combat** : joueur 140 PV (100), annonce du scarabée 0,5 s (0,3), recharge d'esquive 1,0 s (1,5), boss 1 000 PV en solo (1 500), échelle +75 % de PV par joueur supplémentaire (+60 %), **soin de 40 % des PV max à chaque salle vaincue** (il n'y a pas de régénération passive). Cible : ~50 % de victoires solo, ~80 % en équipe (estimations, à confirmer en bêta).
- **Récompenses** : **participation minimale** (30 dégâts infligés pendant l'expédition, `EnemyService.contribution`, remise à zéro au départ de chaque expédition) sinon ni Fragments ni caisse ; la caisse garantie COMPTE dans le plafond du jour qu'elle soit donnée ou convertie en Fragments ; au-delà du plafond (12 caisses/jour) une victoire donne 20 Fragments et pas de caisse ; Fragments de victoire = 40 + 3 par niveau de Rebirth (les Fouilles restent utiles quand le tapis rapporte beaucoup plus).
- **Pitié ciblée** : 12 caisses pour une relique exigée modeste, **40 pour une Divine ou Secrète**, et au plus **autant de pitiés par niveau de Rebirth que de reliques exigées** (revendre une relique donnée ne permet pas de la redemander à l'infini ; la vente reste permise avec son message de prévention). Vérifié en Play : La Grande Vague (Rebirth 1) est tombée exactement à la 12e caisse sur un profil vierge.
- **Caisse basique** : Commune 53,16, Mythique 0,9, Secrète 0,04 (revenu moyen ~120 /s, +18 % sur le tapis au lieu de +30 %). **Rebirth 20** : « une relique Rare ou mieux mutée » (`extraMutated`) au lieu d'une mutation sur l'une des 3 reliques exigées. Anciennes valeurs `baseThreshold` / `thresholdFactor` supprimées (hors table : dernier seuil plafonné).
- **Outil de test** `Settings.Dev.studioFragments` (Studio seulement, 0 par défaut). **Non fait** : compacter les paquets d'ennemis et StreamingEnabled (la performance des combats est jugée sûre ; à mesurer sur appareil).

### Refonte des interfaces de base en « musée classique » (2026-11-05, demande de l'utilisateur, d'après 9 maquettes)
- Langage visuel : fenêtres en **parchemin** (`C.PARCH`) à double filet d'or (`BaseUI.parchment`), bandeaux et boutons principaux **bordeaux**, action positive **vert forêt**, secondaire **crème** à contour d'or, indisponible beige (`C.DISABLED`) ; texte encre, légendes en petites capitales sépia ; polices Merriweather (titres, boutons) et Garamond (texte courant), car Playfair, Cormorant et Cinzel ne sont pas disponibles dans Roblox.
- Écrans refaits : Boutique, Catalogue, Pass de Saison, Rebirth, Caisses, révélation de caisse (rideaux de velours + cartel), panneau de la Faille (bannière bordeaux, boutons forêt/bordeaux/crème, cases d'équipe rondes), HUD (plaque des pièces bordeaux, cartel de relique, bouton Acheter vert), alarme et filet, tutoriel (bulles, bienvenue, « Bien joué »).
- **Non touchés** : toute l'interface égyptienne (EgyptUI, écran de fin, HUD d'expédition, carte du labyrinthe, combat) et les plaques 3D (PlatesView), en attendant la 3D.
- Outils `BaseUI` ajoutés : `parchment`, `kicker`, `pill`, `rule`, `onParchment` (assombrit les couleurs de rareté claires pour les lire sur parchemin) ; `skinButton` accepte « bordeaux/bronze », « vert », « velours », « creme », « laiton », « bois » ; `placard` devient un bandeau bordeaux.

### Récompense de connexion sur 7 jours (2026-11-06, /conseil puis validée par l'utilisateur : « ok fonce »)
- **Option B** (5 avis : optimiste, pessimiste, pragmatique, performance, rentabilité). Cycle de 7 jours, tout DÉTERMINISTE : J1 5 min de revenu, J2 1 ticket de fouille, J3 10 min, J4 potion de chance de serveur 5 min (x2), J5 20 Fragments, J6 15 min, J7 1 caisse basique gratuite (chances et pitié de `CrateRules`). Données dans `Config/DailyReward`.
- **Jour raté = pause sans perte** (le jour du cycle ne recule jamais), pas de rattrapage payant (achat né du FOMO, public tout âge), jour UTC calculé par le serveur (`os.time()`), une réclamation par jour UTC.
- Pièces : minutes de revenu actuel, minimum 500, **plafond 5 % du seuil du Rebirth en cours** (jamais un saut de niveau). Versement et note « réclamé » dans la même section sans yield ; si le versement échoue (stock de caisses plein, plafond de tickets), rien n'est noté.
- Code : `DailyRules` (règles pures, testées), `DailyService` (seul à écrire `data.daily`), Remote `DailyClaim` sans paramètre, `DailyUI` (fenêtre de 7 cases, bouton cadeau visible tant que la récompense attend, ouverture automatique une fois par session une fois le tutoriel fini). Pas de plaque 3D pour l'instant (la fenêtre est déjà enregistrée sous le nom « daily » pour `BaseUI.openPanel`).
- **À surveiller à la bêta** (ce qui ferait changer d'avis) : la potion gratuite ou la caisse du J7 qui feraient baisser les ventes payantes (alors J7 cosmétique ou sans caisse) ; une rétention J7 faible (alors rattrapage GRATUIT une fois par cycle). Piste premium liée au Pass de Saison : décision à part. Les 3 quêtes quotidiennes de CLAUDE.md restent à faire.

### Refonte de l'interface du musée en style cartoon (2026-11-06, demande de l'utilisateur, d'après le PDF « UI Musée Roblox »)
- Remplace la refonte « parchemin » de la veille. **Images avant texte** : chaque écran a des icônes (pièce, gemme, coffre, cloche...) ; les mots ne restent que là où l'image ne suffit pas. Choix de l'utilisateur : style seulement (les éléments du PDF sans système derrière, comme la barre Réputation, Salles, Réserve, la barre d'objets et les bulles de boost, sont notés pour plus tard) ; icônes dessinées par Claude.
- Langage visuel : fond crème-jaune, contour violet très foncé (`C.OUTLINE`), boutons « bonbon » (rose, vert, rouge, bleu, violet, orange, jaune, gris), police FredokaOne, bandeau coloré + pastille ronde d'icône + X rouge. `BaseUI.window` fabrique la fenêtre ; `BaseUI.icon` pose une image ; les noms de couleurs (PARCH, BORDEAUX = rose, FOREST = vert) sont conservés pour que tous les écrans suivent.
- Icônes : `tools/icons/make_icons.py` (PNG dans `assets/ui/icons/`), téléversées avec l'outil MCP `upload_image`, identifiants dans `Config/Icons`. Écrans refaits : Récompense du jour, Boutique, Rebirth, Catalogue, Pass de Saison, Caisses + révélation, Faille, HUD (pièces, alarme, filet, achat), plaques des menus (grandes icônes ; une cinquième plaque pour la récompense du jour). Thème égyptien (EgyptUI) non touché.
- Vérifications : audit automatique en Play (éléments hors du panneau, textes coupés) = 0 problème après correction ; relecture anti-triche du serveur et revue du code client sans bug bloquant ; corrections appliquées (piste de saison reconstruite seulement au changement, reflet des boutons, passe possédé non cliquable).
- **3D** : Blender n'a aucun générateur ni bibliothèque activés : modélisation low-poly par script (`tools/blender/relic_kit.py`, `relics_batch1.py`, `relics_batch2.py`). 38 modèles exportés en FBX + GLB dans `assets/3d/relics/` (le modèle commun `art_painting_generic` servira aux 18 tableaux). Normalisation : la plus grande dimension vaut 1. **Branchés (2026-11-06)** : un seul FBX `relics_all` (38 pièces) téléversé comme Model Roblox 101721166603000 ; `Config/RelicModels` (MeshId + taille de chaque pièce, alias des tableaux), `ModelView` (MeshPart soudée sur la gemme, chargement asynchrone `CreateMeshPartAsync`, la gemme reste en repli), utilisé par `MuseumView` et `ConveyorView`. Vérifié en Play : 6 reliques sur 6 habillées, aucune erreur. Reste : `CarryView` (relique portée par un voleur) garde la gemme, l'écran de révélation montre une amphore générique, les 18 tableaux n'ont pas encore leur image en texture.

### Modèles 3D v2 selon STYLE_GUIDE.md (2026-11-08)
- Demande de l'utilisateur : suivre `STYLE_GUIDE.md` (Downloads) en sautant Meshy, tout dans Blender. Fait : 24 reliques d'Égypte (or et lapis) et 14 reliques Classiques (bordeaux, vert, ivoire, or en accent) + 3 cadres et 3 toiles, atlas de palette par monde, ombrage automatique clair/moyen/sombre, budget 840 à 3 420 triangles. Détails : `docs/STYLE_GUIDE.md` section 6.
- **Rareté lisible autrement** (la couleur du modèle vient maintenant du monde) : choix de l'utilisateur entre aura, plaque ou contour ; retenu : **aura très légère** (sprite de halo, un seul ImageLabel par relique) + plaque de nom colorée. Écarté : `Highlight` (limite d'environ 31 affichés en même temps).
- Branché dans le jeu (musée, tapis, relique portée, aperçu de révélation). Reste : peintures 2D des 18 tableaux ; orientation des cadres à vérifier en jeu ; enrichir quelques modèles simples (530 à 1 000 triangles).

### Direction d'interface « D : Déco costaud » (2026-11-08)
- L'utilisateur n'aimait pas le style cartoon crème (« sans détail, sans âme ») et a demandé des propositions. Quatre maquettes ont été présentées (A velours et laiton, B bonbon en relief, C art déco de nuit, D mélange). Choix : **D** = identité de C (nuit, or, turquoise, angles biseautés, titres Bodoni) + ergonomie de B (boutons épais avec reflet, contours francs, cartes de couleur, grosses icônes). Consigne en plus : **tout centré** et **peu de texte** (par exemple la Boutique sans description sous « Revenus x2 »).
- Appliqué : palette de `BaseUI` (les NOMS de couleur gardent leur rôle : PARCH = fond de fenêtre, désormais bleu nuit ; INK = texte SUR les boutons et cartes colorés ; TEXT = texte sur le fond nuit), `BaseUI.window` (bandeau nuit, filet d'or, titre Bodoni centré), boutons or / turquoise / cornaline, police GothamBold, Boutique et récompense du jour sans phrases explicatives, carte de bienvenue à trois lignes courtes, onglets du Catalogue centrés, caisse sans description. Audit en Play (format téléphone) : 6 fenêtres centrées, 0 dépassement, 0 texte coupé.
- Reste : icônes plus riches (dessinées par script, limites reconnues), vérifier la plaque des menus, la Faille (texte d'état à raccourcir) et la roulette sous cette palette, test sur un vrai téléphone.

### Rotonde : la carte enfermée dans une grande galerie (2026-11-08)
- Idée de l'utilisateur, précisée : disposition inchangée, on remplace le ciel par une enveloppe (mur, colonnes, dôme, décors). Forme choisie : **rotonde** (proposée avec le dôme à caissons dorés et le lustre central). Construite par `tools/studio/build_rotunda.luau` (voir `docs/IDEES.md`). Aucun système ne change, donc pas de `/conseil`. Reste : Ctrl+S, perf mobile, décors.
- **Refonte de la rotonde (2026-11-08, même jour)** : le premier jet bleu nuit et or a été rejeté (« très moche »). Demande : musée classique en bois, beau lustre, rappels de musée en mode déco. Refait (voir `docs/IDEES.md`) : boiseries, parquet, dôme à caissons, lustre de laiton à bougies et cristaux, tableaux, statues, cordons de velours, enseigne. Musées rhabillés en bois pour coller au décor.

### Récompense de connexion : J2 et J7 = les deux plus grosses (2026-11-13, conseil + choix de l'utilisateur)
- Conseil sur 4 options (3 avis sur 5 pour D : plus de tickets et pièces ; pragmatique pour 1 récompense/jour). **Choix de l'utilisateur** : « les gens aiment gamble » : **J2 = 1 caisse basique + 1 ticket de fouille** ; **J7 = 1 caisse basique + 1 relique garantie dont la rareté = celle de la meilleure relique possédée (vitrines, coffres, réserve) moins 1 cran** (minimum : la plus basse). Autres jours inchangés (un seul élément, jamais de caisse).
- Format : `Config/DailyReward.Days[i] = { parts = { ... } }` (plusieurs éléments par jour). Réclamation **atomique** (`DailyService.giveReward`) : tout est vérifié avant tout versement (place dans le stock de caisses, plafond de tickets, vitrine libre ou réserve non pleine pour la relique, durée de la potion) ; l'élément refusable (pièces ou Fragments, au plus un par jour, vérifié par assert de config) est versé en premier. Si quelque chose manque : rien n'est versé ni noté, message `err.daily.full`.
- Relique garantie : tirée par `CrateService.rollRelicOfOrder` parmi les Ailes DÉBLOQUÉES (mutation tirée comme une caisse) ; si l'ordre voulu n'existe pas dans ces Ailes, on descend d'un cran. Réglages : `DailyReward.guaranteedRelicOffset` (1) et `guaranteedRelicMaxOrder` (99 = aucun plafond).
- **À surveiller** : sans plafond, un joueur dont la meilleure relique est Secrète reçoit une Divine gratuite au J7 (revenu énorme) ; si la bêta le montre, mettre `guaranteedRelicMaxOrder` à 6 (Mythique) ou 5. Les tickets du J2 peuvent concurrencer le pack x5 (99 R$) : mesurer.
- Testé en Play (profil réel) : J2 (+1 caisse, +1 ticket), double réclamation refusée, J7 (+1 caisse, +1 relique Épique avec une Légendaire en main), stock de caisses plein (rien versé, jour non avancé). Tests purs dans `tools/studio/run_tests.luau`.

### Récompense de connexion : le J7 donne DEUX CAISSES, plus de relique garantie (2026-11-13, correction par l'utilisateur)
- Remplace le « J7 = caisse + relique garantie (meilleure rareté - 1) » ci-dessus. Une liste de reliques PRÉCISES aux jours 7, 14, 21... a été proposée puis **rejetée** par l'utilisateur : « un système qui atteint facilement sa limite, le don de relique est une fausse bonne idée pour un truc fixe ». Les fonctions de relique garantie (`DailyRules.guaranteedOrder`, `CrateService.bestRarityOrder / rollRelicOfOrder / canGrantRelic`, réglages `guaranteedRelic*`) sont **retirées**.
- **J7 = 1 caisse BASIQUE (reliques de toutes les Ailes débloquées) + 1 caisse « AILE AU CHOIX »** (J2 inchangé : 1 caisse basique + 1 ticket). Les autres jours restent à un seul élément.
- **Caisse « Aile au choix »** (`Crates.List`, id `choice`, `wing = Crates.ChooseWing`) : mêmes chances et même pitié que la basique, **jamais en vente** (`buyable = false`, `CrateBuy` la refuse), le joueur choisit l'Aile à l'ouverture. `CrateOpen(crateId, count, wingId)` : le **serveur** vérifie que l'Aile existe, est activée ET débloquée par le niveau de Rebirth (`WingRules.isUnlocked`), sinon `err.crate.wing` et rien n'est consommé. La pitié ciblée (reliques exigées par le Rebirth) ne sort pas de l'Aile choisie. `CrateRules.coverageValid` vérifie, pour la caisse au choix, que CHAQUE Aile activée contient toutes les raretés.
- Interface : un onglet « Caisse d'Aile » dans la fenêtre des caisses et un bouton « Aile : X > » qui fait défiler les Ailes débloquées (une seule Aile jouable au Rebirth 0 : le choix devient utile dès l'Égypte, Rebirth 10).
- Atomicité : les deux caisses du J7 sont vérifiées ensemble (`canAddCrates(n)`) ; stock plein = rien versé, jour non avancé.
- Testé en Play (profil réel) : J7 (+1 basique, +1 au choix) ; ouverture Classique OK ; sans Aile, Aile inconnue, désactivée, non débloquée, argument non texte : refus et caisse intacte ; Égypte OK après Rebirth 10 ; caisse basique ignore l'argument ; achat de la caisse au choix refusé ; stock à 499 : J7 refusé en entier.


- **Récompense de connexion, jour 5 : 20 -> 30 Fragments** (2026-11-13, demande de l'utilisateur : « c'est nul, mets en 30 »). Les autres jours sont inchangés.

### Musées allongés : 30 vitrines enfin possibles (2026-11-13)
- **Problème (audit de la boucle)** : `MuseumLayout.capacity` valait 20 alors que les Rebirths donnent jusqu'à 30 vitrines (`Settings.Museum.maxSlots`) : dès le Rebirth 7, chaque Rebirth ne donnait plus que +8 %. Les musées avaient été agrandis x1,35 avec les reliques (même échelle), donc sans place en plus.
- **Solution** : chaque musée de joueur est **allongé de 16 studs (x1,35) vers le fond** par `tools/studio/extend_player_museums.luau` (murs latéraux et corniches étirés, murs du fond, salle de coffres et socles de coffre décalés, porte et apparition inchangées). `MuseumLayout` passe à **30 positions** : deux rangées ajoutées (z = 21 : 6 places ; z = 29 : 4 places, le centre reste libre jusqu'à la salle de coffres). Les 20 positions d'origine ne bougent pas.
- **Compensation** : l'allongement recule le centre du sol ; `MuseumService.ensurePedestals` retranche `(profondeur du sol - Settings.Museum.baseFloorDepth x scale) / 2` aux positions, et `TutorialDummyService` place le mannequin à 12 studs devant le bord avant du sol (calculé sur la taille réelle). Le premier essai avait décalé les socles 7 à 30 de 10,8 studs (chevauchement avec les 6 socles posés à la main) : trouvé par le test, corrigé.
- Testé en Play : 30 vitrines construites et garnies, aucun chevauchement, toutes dans le sol, au moins 4 studs libres entre deux socles.
- **À surveiller** : 30 reliques de 8 studs x 11 joueurs = jusqu'à 330 modèles et étiquettes (voir audit performance D1) : à mesurer sur téléphone de bas de gamme.

### Événements de serveur et bonus d'amis (2026-11-13, déjà prévus au brief)
- **Bonus d'amis** (brief : +10 % de revenu par ami présent, max +50 %) : `FriendService` détermine les amitiés CÔTÉ SERVEUR (`Player:IsFriendsWith`, en arrière-plan, symétrique, seulement si les deux sont présents ; un échec réseau = pas amis) ; `SocialRules.friendBonus` (pur, testé) ; appliqué dans `EconomyService.getMultiplier` (multiplie Rebirth et passes) ; attribut `FriendBonus` ; message « Ami présent : revenu +20 % » quand il augmente (`EventUI`). Réglages : `Settings.Social`.
- **Événements** (`Config/Events`, `EventService`) : toutes les 30 min (le premier 10 min après le démarrage du serveur), tirage pondéré en évitant de répéter le précédent. **Heure Dorée** : revenu x2 pendant 5 min, appliqué au TICK de revenu seulement (pas au revenu hors ligne, ni à la valeur des packs, des récompenses en minutes de revenu ou du prix de l'alarme). **Pluie de météorites** : chance de rareté x2 pendant 5 min, ADDITIVE avec les potions (x2 + x2 = x3, plafond de `Config/Boosts`). État en mémoire du serveur, publié en attributs de Workspace ; le client n'envoie rien (pas de RemoteEvent). Bannière avec compte à rebours (`EventUI`), cachée pendant le tutoriel.
- **Cambriolage général : NON activé** (`enabled = false`) : il retire le délai de protection des vols (règle anti-grief) ; décision à prendre avant (voir `PLAN_BOUCLE_2026-11-13.md`).
- Testé en Play (profil réel) : Heure Dorée = revenu x2,00 exact ; événement inconnu, désactivé ou durée nulle refusés sans toucher l'événement en cours ; météorites x2, avec potion x3, la potion reste après la fin de l'événement ; 2 amis = x1,2 ; 9 amis plafonnés à x1,5 (amitiés simulées par un branchement temporaire, retiré).
- **Correction après relecture anti-triche** : le bonus d'amis n'entre PAS dans le revenu hors ligne (`EconomyService.permanentMultiplier` = Rebirth x passes seulement) : les amitiés sont résolues en arrière-plan, le crédit hors ligne aurait dépendu d'une course au chargement. Restent, acceptés : le bonus entre dans `getEffectiveIncome` (valeur des packs et des récompenses en minutes de revenu : jusqu'à +50 % si on réclame avec des amis connectés) et dans la progression des quêtes de pièces ; farm par comptes multiples amis entre eux = borné par les 11 places, bonus voulu par le brief (option : âge de compte minimal).

## Acheter et remplacer (décidé le 2026-11-14, après /conseil : option B)
Musée plein : l'achat d'une relique du tapis ouvre une liste (ReplaceUI) des reliques remplaçables ; le joueur en choisit une, le serveur la revend à 50 %, la retire et pose la nouvelle en une seule section sans yield (rollback complet si échec). Protégées : mutées, Légendaire+, exigées par le prochain Rebirth, volées, coffres. Cadence = `Settings.Museum.sellCooldown` (comme la vente). Panneau « Mes reliques » complet : reporté. Relecture anti-triche : rien de critique, 2 points corrigés (reprise de pièces non créditées, cadence de vente). Non testé en Play.


## Suite de l'analyse complète (2026-11-14, à la demande « fais tous les fix »)
Voir `docs/ANALYSE_COMPLETE_2026-11-14.md`. Décidé et fait (choix de l'utilisateur, sans /conseil séparé) :
- **Retour et célébration** (`client/FeedbackUI`) : plaque d'achat avec son selon la rareté, « première fois », paliers de revenu, set du Catalogue, écran de Rebirth, objectif court, raccourci « Pack de pièces » après un achat refusé faute de pièces. Sons : `Config/Sounds` (Roblox_UI_* et APM), à régler à l'oreille.
- **Hors ligne** : plafond de départ 1,5 h (au lieu de 0,5 h), +0,05 h par Rebirth, 2 h au R10.
- **Mes reliques** (`client/MyRelicsUI`) : vente de n'importe où (deux appuis), depuis le Catalogue ; le déplacement vers un coffre reste près du socle (règle serveur).
- **Mesures** (`server/AnalyticsHub`) : AnalyticsService de Roblox (entonnoir du tutoriel, Rebirth, récompense du jour, expéditions, achats Rare+). Aucune donnée personnelle, rien dans la sauvegarde.
- **Tapis sans point de départ fixe** : chaque relique apparaît à un angle tiré par le serveur (`Settings.Conveyor.randomStart`, `phase` dans le message du tapis, `ConveyorPath.getPosition(…, phase)`). Repasser à `false` rétablit l'ancien départ.
- **Pass Vitesse** : coupé autour du tapis (`Settings.Conveyor.speedPassBeltMargin`), évalué par le serveur 2 fois par seconde.
- **Pass Vitrines +6 durable** : les Rebirths donnent des vitrines jusqu'à 24 (`Settings.Museum.freeMaxSlots`, atteint au R9), le passe ajoute ses 6 au-dessus (30). Les profils qui avaient déjà plus de 24 vitrines les gardent.
- **Pack de départ** (offre unique, 49 R$) : ligne `starter` dans `Config/Products`, champ de sauvegarde `starterBought`. **productId = 0 : il faut créer le produit (répétable) dans le Creator Hub puis coller son identifiant.** Pièces + tickets, jamais de caisse.
Non fait (voir le rapport) : défenses du brief (lasers, caméras, chien, pièges) et améliorations en pièces ; quêtes pour les reliques exigées R18-R20.


## Musée à étages (décidé le 2026-11-14, après /conseil : option A choisie par l'utilisateur)
Un étage = 6 socles (`Settings.Museum.slotsPerFloor`), 6 étages au maximum, donc 36 socles (`maxSlots`) : 24 par les Rebirths, +6 du passe Vitrines, +6 réservés à l'abonnement (pas encore en vente). Les ajouts futurs de socles se feront en LONGUEUR (étages plus profonds), pas en hauteur.
- `MuseumLayout` : le socle n est sur l'étage ceil(n / 6), à la place ((n - 1) % 6) + 1 ; mêmes 6 places sur tous les étages (`floorOf`, `floorsFor`, `floorOffset`). Aucune migration : les numéros de socle des profils existants restent valables.
- `MuseumService.ensurePedestals` construit, au déblocage du 7e socle (Rebirth ou passe), l'étage suivant : dalle (clone du sol), murs gauche et droit (clones), murs avant et arrière pleins, plaque d'ascenseur. Tout est côté serveur, dans les dossiers `UpperFloors` et `Elevators` du musée (détruits à la libération). Attribut `FloorCount` sur le musée.
- **Escalier** (remplace l'ascenseur, décision de l'utilisateur) : une volée de 20 marches de 1,05 stud (`Settings.Museum.stairs`) le long du mur gauche monte d'un étage ; les volées alternent le sens avec un palier de 5 studs à chaque bout. La dalle de l'étage du dessus est coupée en trois morceaux autour d'une trouée. Les marches sont des blocs pleins franchissables à pied : aucun déplacement serveur, donc plus de validation de téléportation. Testé : un personnage monte l'étage 1 -> 2 à pied.
- **Murs en vitre** : les murs du rez-de-chaussée (11 musées, modifiés dans la place) et des étages sont en verre (transparence 0,6), solides : tout le monde voit les reliques de chacun. La salle de coffres reste opaque.
- **Lampadaires** : 3 par étage (pied, boule lumineuse, lumière chaude sans ombres), dans le dossier `Lights` du musée.
- `isPointInsideOwnMuseum` couvre toute la hauteur des 6 étages (livraison d'une relique volée).
- Non fait : annonce « nouvel étage ! », étage visible en construction, caméras et défenses par étage.


## Écran de chargement (2026-11-14)
`client/LoadingScreen.client.luau` : à chaque lancement, un écran (nom du jeu, barre, astuce) couvre le jeu pendant que `ContentProvider:PreloadAsync` charge les images, maillages, textures et sons du monde, des interfaces et des configurations. Minimum 2,5 s, maximum 25 s, fondu de sortie. Pour qu'il démarre encore plus tôt, il pourrait aller dans ReplicatedFirst (dossier à ajouter au projet Rojo).


## Une Fouille par Aile (décidé le 2026-11-15, après /conseil : option A choisie par l'utilisateur)
Contexte : une seule Fouille existait, entièrement égyptienne, jouable dès le Rebirth 0 ; l'Égypte se débloque au Rebirth 10. Le Rebirth 20 est la porte de fin de l'Aile Égypte : sa difficulté est voulue (point 1 de la liste, aucun changement).
Choix : A (complète) malgré l'avis majoritaire pour B (légère) : Config/Digs, verrou serveur, file par Aile, Fouille Classique neuve (3 nouvelles arènes, décor Blender palette CLA, ennemis et boss propres), Faille d'entraînement en Classique, puis du contenu Égypte en plus. Thème de la Classique : à réfléchir avant l'étape B.
Points d'attention du conseil : constantes égyptiennes en dur à chercher (ExpeditionService, LabyrinthService, Combat.Boss, BossAI) ; Rebirth requis revérifié à l'entrée de la file ET au lancement du groupe ; cooldowns et Fouille gratuite restent PARTAGÉS (profil inchangé) ; file séparée par Fouille seulement quand le joueur a le choix ; recoloration par couleur/attribut, pas de seconde texture lourde ; vérifier StreamingEnabled avant 3 labyrinthes de plus ; tutoriel : Faille raccourcie.
Étapes : A1 `Config/Digs` + `DigRules` (fait) ; A2 branchement serveur (digId dans ExpeditionJoin, file et arènes par Fouille, boss par Fouille) ; A3 interface (choix de la Fouille, cadenas) ; B contenu Classique ; C tutoriel ; D tests.


### Fouille Classique : design retenu (2026-11-15, choix de l'utilisateur)
- **Thème : « Les Réserves du musée »** (piste 1). Ton sérieux sans être trop sombre : réserves poussiéreuses mais chaudes (lumière ambrée, bois, toile), pas d'horreur. Ennemis : armures, bustes, statues animées. Boss : le Conservateur Fantôme.
- **Chaque Fouille est une petite quête annexe**, comme l'Égypte : un court récit posé par le décor et les textes (pas de cinématique), propre à l'Aile. Classique : le Conservateur Fantôme a brisé le Grand Cadre de la salle d'honneur et caché ses morceaux dans les réserves ; il faut le reconstituer pour rouvrir la salle du boss.
- **Salles cachées : propres à chaque Fouille.** Les deux salles cachées (coffre au trésor et salle piégée) restent pour l'ÉGYPTE seulement. Dans la Classique, les salles cachées contiennent des MORCEAUX DU TABLEAU (correction de l'utilisateur) : chaque fois qu'un joueur en trouve un, il gagne des Fragments. Optionnels (comme les coffres : le chemin principal « 3 salles de combat puis boss » ne dépend pas d'eux) ; Fragments versés à la fin VALIDÉE de l'expédition, jamais en cours de route, jamais une caisse, jamais contre des Robux.
- **Intégration au décor (proposition de l'assistant, à valider)** : chaque morceau est posé dans une alcôve ou sur un chevalet au fond d'un cul-de-sac (visible, éclairé), à ramasser par un maintien d'invite vérifié par le serveur. Le Grand Cadre décore la porte de la salle du boss et montre les morceaux trouvés par l'équipe (un vide comblé par morceau) : pur affichage, il n'ouvre rien. Nombre de morceaux et Fragments par morceau : proposition 3 morceaux x 5 Fragments = 15 (même total que l'Égypte : 10 + 5), à valider.
- **Récompenses identiques** à l'Égypte (caisse de l'Aile jouée, Fragments, Fragments des coffres).
- **Difficulté** : plus douce que l'Égypte (Rebirths 0 à 9 et tutoriel) : moins d'ennemis, boss plus court.
- **Fragments par morceau : 5 (validé).** **Plan de la Classique : OUVERT** (choix de l'utilisateur) : le labyrinthe d'Égypte (portes scellées, salles qui s'ouvrent une à une) reste propre à l'Égypte ; dans la Classique aucune zone n'est bloquée, on circule librement. Forme exacte (grille aux passages tous ouverts ou grande salle ouverte) et déclencheur du boss : à fixer.
- **Plan de la Classique (décidé par l'utilisateur, remplace « grille ouverte » ci-dessus)** : MOINS de salles, mais plus GRANDES et plus OUVERTES (pas de portes scellées entre elles). Au fond de la dernière, un GRAND TABLEAU qui BOUGE pour dévoiler l'entrée de la salle du boss (ouverture déclenchée par le serveur quand les camps d'ennemis sont vaincus). Le labyrinthe d'Égypte sera lui aussi refait plus tard : ne rien figer dans `LabyrinthRules` pour la Classique, qui aura sa propre forme d'arène.
- **Morceaux du tableau : optionnels et vraiment ALÉATOIRES** : l'arène offre plus d'emplacements possibles que de morceaux (cachés dans le décor : sous une bâche, dans une caisse, derrière un rayonnage) ; le serveur en tire quelques-uns par expédition avec une graine serveur ; le client ne reçoit que ceux déjà trouvés ou proches. 5 Fragments par morceau, versés à la fin VALIDÉE.
- Points encore à fixer : nombre de salles (3 grandes + salle du boss proposé), nombre d'emplacements candidats par arène, tutoriel en version courte.
- **Plan de la Classique, précisé (utilisateur)** : **5 salles + la salle du boss**. 3 salles avec des ennemis (camps) et 2 salles « vides » à fouiller pour trouver des morceaux. Le grand tableau s'ouvre quand TOUS les ennemis sont vaincus. (Remplace le « 3 grandes salles » proposé plus haut.)
- **IDÉE EN ATTENTE (nouveau système, /conseil avant de coder)** : si l'équipe trouve TOUS les morceaux, elle obtient « Le Tableau », une relique spéciale de Fouille qui peut être mutée. Questions à trancher : rareté et revenu ; pour qui (tous les participants ou le ramasseur) ; limite anti-farm (la Fouille se relance toutes les 30 min avec un ticket) ; appartient-elle à l'Aile Classique pour le Codex ; mutation tirée comme une caisse ; place (vitrine libre ou réserve, comme les reliques de caisse) ; textes EN/FR.
- **« Le Tableau » : décisions de l'utilisateur (2026-11-15)** (remplace l'IDÉE EN ATTENTE ci-dessus) : rareté **Épique** (la Fouille Classique vise les Rebirths 1 à 9) avec une chance de mutation ACCRUE ; donnée à **TOUS les participants** si l'équipe a trouvé tous les morceaux ; **1 relique par jour et par joueur** ; catégorie **« Spéciale »** (choix de l'utilisateur, plus unique que l'Aile Classique, choix confirmé par l'assistant) : hors tapis, hors caisses, hors set de Codex d'une Aile. **Musée plein** : on utilise la fonction « vendre la moins rentable » de l'acheter-et-remplacer (revente à 50 %, protections inchangées : mutées, Légendaire+, exigées au prochain Rebirth, volées, coffres).
- **À préciser au moment de coder (avec /conseil court si l'économie bouge)** : ordre de repli quand il n'y a pas de place (vitrine libre, puis réserve si elle existe, puis vente de la moins rentable, puis Fragments si rien n'est remplaçable : jamais de relique perdue) ; « le jour » = jour UTC comme la récompense de connexion ; revenu exact de la relique Épique ; valeur de la chance de mutation ; versée à la fin VALIDÉE de l'expédition, atomiquement, comme les autres récompenses, avec identifiant d'expédition (idempotence).

### Fouille Classique : état d'avancement (2026-11-15)
- **Fait** : `Config/Digs` + `DigRules` (verrou serveur par Aile, file et arènes par Fouille) ; plan fixe `Labyrinth.ClassicPlan` (3 combats, 2 salles à fouiller, boss derrière le tableau) avec géométrie propre ; 3 arènes `LabyrinthClassic_1..3` (outil `tools/studio/build_classic_arena.luau`, passages en arche, grand tableau qui coulisse dans le sol) ; ennemis Buste / Armure / Statue et boss Conservateur Fantôme (`Combat.Bosses`, `BossAI` piloté par les données du boss) ; **morceaux du tableau** : 3 par expédition, tirés au hasard (graine serveur) parmi les 10 `PieceSpot` des salles à fouiller, ramassés par invite maintenue (même vérification serveur que les coffres : membre du groupe, debout, dans la salle), 5 Fragments chacun versés à la fin VALIDÉE (`Labyrinth.Chests.piece`).
- **Choix de conception** : la Classique est jouable dès le Rebirth 0 et n'est PAS encore la Fouille du tutoriel (`Digs.Classic.tutorial = false`) : la Faille d'entraînement reste égyptienne tant que sa version Classique n'est pas faite.
- **Reste** : Faille d'entraînement Classique ; décor 3D (rayonnages, caisses, bâches, cadres vides, Grand Cadre qui montre les morceaux trouvés : l'attribut `ExpeditionPiecesFound / ExpeditionPiecesTotal` est déjà publié) ; modèles Blender des ennemis et du boss ; relique « Le Tableau » (décisions notées ci-dessus, /conseil court avant de coder) ; écran de choix de Fouille avec cadenas.

### Fouille Classique : décor et modèles 3D (2026-11-15)
- **Modèles** (Blender, `tools/blender/monsters_cla.py` et `decor_cla.py`, style « chunky et assumé », palette CLA) envoyés à Roblox par Open Cloud (modèles « RelicRush Classic Monsters » 99864100042861 et « RelicRush Classic Decor » 133469810739084, créateur = le compte propriétaire de l'expérience, modération approuvée). Ennemis branchés dans `Config/EnemyModels` (bust, armor, statue, curator, bras qui pivotent) ; décor dans `Config/ClassicDecor`, posé par `tools/studio/decorate_classic_arena.luau` dans un dossier « Furniture » par salle (528 pièces pour 18 salles, aucune collision, jamais touché par le serveur). Texture : `RelicModels.Textures.CLA_DIG`.
- **Piège Blender** : `lpm.box`, `lpm.prism` et `lpm_kit.blob` prennent le centre de la BASE ; mes recettes raisonnent en centres, les fonctions d'aide `box` et `blob` des deux scripts convertissent.
- **Morceaux du tableau** : leur modèle remplace le bloc doré (`PieceSkin`), détruit au ramassage.
- **Reste** : le Grand Cadre qui montre les morceaux trouvés ; un second jeu d'ambiance (le sol sombre vs lumière) à juger sur téléphone.

## Défenses du brief : option B (décidé le 2026-11-15, après /conseil)
Position de l'utilisateur : le vol n'est PAS une mécanique centrale (interaction entre joueurs, légère crainte), il ne doit JAMAIS devenir impossible, et quatre défenses seraient beaucoup trop gros. Les avis du conseil : B (améliorer filet et alarme) en tête chez le pragmatique, la performance et la rentabilité ; C chez le pessimiste ; A (la caméra) chez l'optimiste. **Choix : B**, aucune nouvelle défense (lasers, caméras, chien, pièges restent hors du jeu : à rouvrir seulement si la bêta montre un manque).
- **Deux pistes, 3 niveaux chacune** (`Config/Defense`, `DefenseRules`, `DefenseService`, fenêtre « Sécurité » `SecurityUI`) : **filet renforcé** (portée 10 -> 11 / 12 / 13 studs, étourdissement 3 -> 3,5 / 3,75 / 4 s, plafond 4 s) et **alarme à recharge rapide** (gratuite toutes les 20 -> 17 / 14 / 12 min ; le bouclier dure toujours 60 s, le délai de 3 min après le bouclier reste). On n'allonge JAMAIS le bouclier ni le maintien de 3 s.
- **Prix en pièces uniquement**, proportionnel au revenu réel : 5 min / 20 min / 1 h de revenu (minimum 500 / 2 000 / 6 000). Jamais en Robux. Niveaux permanents (`data.defense`, survivent aux Rebirths). Achat par `UpgradeDefense(piste)` : le serveur valide la piste, le niveau sauvegardé, le prix et la cadence, débit et niveau dans la même section sans yield. Confirmation en deux appuis côté client.
- **À mesurer à la bêta** : le taux de vols réussis (cible > 50 % pour un voleur seul) avant publication ; si le vol devient trop rare, baisser les paliers dans `Config/Defense`.

### Cambriolage général et prime de capture : abandonnés (2026-11-15, décision de l'utilisateur)
« Oublie les 2 idées » : le Cambriolage général reste désactivé (`enabled = false` dans `Config/Events`, il retirerait la protection anti-grief) et la prime de capture n'est pas faite. Le vol n'est pas une mécanique centrale ; ces deux idées l'auraient durci. À ne rouvrir que si la bêta montre un manque.

### Pluie de météorites : x3 et habillage (2026-11-15, choix de l'utilisateur)
`Events.meteorShower.luckMultiplier` passe de 2 à 3 : x2 sur les POIDS ne faisait passer les raretés Rare+ que de 21 % à 35 % des tirages du tapis ; x3 donne environ 45 % (environ 12 reliques Rare+ de plus en 5 min au lieu de 7). Cumul avec une potion x2 : x4, sous le plafond de x5 (`Config/Boosts`). Textes EN/FR mis à jour. **Habillage** (`client/MeteorView`, affichage local, aucun effet sur le jeu) : pendant l'événement des étoiles filantes (jusqu'à 10 pièces neon avec traînée, détruites en fin de course) traversent la Rotonde, sous la voûte lumineuse, devant les murs rouges ; rien n'est créé hors de l'événement. Testé en Play avec un attribut local simulé ; à voir sur téléphone bas de gamme.
- **Habillage revu (2026-11-15, après retour de l'utilisateur : « c'est dégueulasse »)** : les simples traînées sur la coupole sont remplacées. Pendant l'événement, la COUPOLE s'efface (pièces de `Rotunda.Shell` et `DomeBacking` au-dessus de y = 121, invisibles pour ce joueur seulement, leurs lumières éteintes) et laisse voir un CIEL ÉTOILÉ : éclairage de nuit en fondu de 3 s (ClockTime 0, ambiance bleutée, étoiles du ciel de Roblox, lune, moins de brume), nébuleuses colorées (4 gros nuages doux en particules), étoiles qui scintillent et pluie de météorites dans ce ciel. Suspendu pendant une expédition (LightingMood gère l'ambiance sombre), repris au retour, éclairage d'origine rendu à la fin. Tout est local (`client/MeteorView`) ; testé en Play avec `Settings.Dev.startEvent`.

### Événements de serveur : un par heure, en alternance (2026-11-15, décision de l'utilisateur)
`Events.intervalSeconds` passe de 1800 à 3600 : un événement par HEURE (le premier 10 min après le démarrage du serveur). Avec deux événements activés (Heure Dorée, pluie de météorites) et la règle « jamais le même deux fois de suite » (`EventService.pickId`), ils alternent : chacun revient toutes les 2 heures. Le brief disait « toutes les 30 min ».

### Tapis : retour au départ fixe (2026-11-15, « bug du tapis » signalé par l'utilisateur)
Le départ au hasard (`Settings.Conveyor.randomStart`, analyse du 14/11) est **désactivé** : chaque relique apparaissait et disparaissait à un angle quelconque, en plein milieu de l'anneau, loin du vide du décor (départ et arrivée avec leurs poteaux) ; l'utilisateur l'a vécu comme un défaut d'apparition et de disparition. Mesuré en Play : toutes les reliques apparaissent maintenant à -90° (le vide du nord) et disparaissent à 250° (juste avant le vide). L'inconvénient n° 7 de l'analyse (avantage au point de départ) revient ouvert ; si on veut le traiter, ce sera autrement (par exemple deux ou trois départs fixes marqués dans le décor). Le code du départ aléatoire reste, il suffit de remettre `randomStart = true`.

### Pass de Saison : XP des achats de reliques (2026-11-15, décision de l'utilisateur)
Sur la proposition « baisser le coût d'un palier à 850 XP », l'utilisateur a choisi autre chose : **ne plus brider l'XP venant de l'achat des reliques, mais en donner moins, proportionnellement à leur rareté.** Fait : `Season.Sources.relicDailyCap` (800 XP par jour) supprimé ; `relicByRarity` = 2, 4, 8, 16, 32, 64, 128, 256 (chaque rareté vaut le double de la précédente, toutes moins qu'avant : Commune 10 -> 2, Mythique 300 -> 64, Secrète 300 -> 256). `xpPerTier` reste à 1 000 (60 000 XP, saison de 56 jours : un joueur occasionnel n'atteint toujours pas le palier 60, c'est voulu). Le plafond TOTAL par jour (`dailyCap` = 2 000 XP, toutes sources) reste le seul garde-fou : à confirmer si l'utilisateur veut aussi le lever. Testé en Play : 100 Communes = 200 XP sans plafond propre, puis les Mythiques s'arrêtent au plafond total du jour.
- **Plafond journalier total supprimé aussi** (2026-11-15, « enlève même le plafond journalier ») : `Season.Sources.dailyCap` (2 000 XP par jour) n'existe plus ; `SeasonRules.grantXp` ne borne plus que par le total de la saison (60 000 XP). Restent les limites propres à une source : une connexion par jour, 3 expéditions payées par jour, un Rebirth par saison. Testé en Play : 100 Mythiques = 6 400 XP et 5 expéditions = 750 XP (3 payées), 8 750 XP en un jour, palier 8. **Conséquence à surveiller à la bêta** : un joueur qui achète beaucoup de reliques rares monte vite (une Secrète = 256 XP) ; le seul frein est le coût en pièces des reliques et la vitesse du tapis. L'anti-triche reste côté serveur (l'XP n'est jamais envoyé par le client).
- **Courbe finale de l'XP des reliques (2026-11-15, après simulation)** : la simulation (500 saisons par profil) a montré que les valeurs 2 à 256 ralentissaient le pass pour tout le monde (joueur normal : palier 44 -> 24). Choix de l'utilisateur : **Commune 6, Peu commune 8, Rare 12, puis le double** (24, 48, 96, 192, 384), palier toujours à 1 000 XP. Simulé : occasionnel (3 jours sur 7) palier 9, normal palier 29, très actif qui achète 90 reliques par jour fini au jour 37, très actif qui en achète 30 par jour fini au jour 56. Hypothèses de jeu à vérifier à la bêta.

### « Bon retour » : récompenses quotidiennes boostées après une absence (2026-11-15, demande de l'utilisateur, valeurs par défaut validées)
Un joueur absent depuis au moins **3 jours entiers** (jours UTC depuis la dernière réclamation de la récompense de connexion) voit ses **3 prochaines récompenses quotidiennes x2** : pièces (minutes de revenu), Fragments, tickets de fouille et durée de la potion ; les **caisses restent inchangées**. Les plafonds habituels s'appliquent toujours (5 % du seuil du Rebirth pour les pièces, plafond de tickets, empilement de la potion). Le boost ne redémarre pas avant **14 jours** et pas pendant qu'un autre est en cours. Rien ne se gagne en s'absentant exprès (les jours ratés ne se rattrapent pas) ; jamais de Robux. Valeurs dans `DailyReward.Comeback`, règles pures dans `DailyRules` (`missedDays`, `startsBoost`, `pendingBoost`, `claimMultiplier`, `rewardFor`, `commitBoost`), le serveur décide du multiplicateur à la réclamation (`DailyService`), sauvegarde `data.daily.boost` et `boostDay`, affichage par l'attribut `DailyBoost` (bandeau en bas de la fenêtre et pastille x2 sur les jours concernés). Réglage de test Studio : `Settings.Dev.studioAbsentDays`. Testé en Play avec une absence simulée de 4 jours : annonce de 3 récompenses, réclamation = 3 612 pièces au lieu de 1 800, 2 boostées restantes, 2e réclamation le même jour refusée. Pas testé : les jours suivants (changement de jour UTC) ni le versement des Fragments, tickets et potion boostés.

### Passes de revenu : « Revenus doublés » supprimé, VIP seul à +50 % (2026-11-15, décision de l'utilisateur)
Constat : le x2 (499 R$) doublait la vitesse de progression dès le Rebirth 0 et se multipliait avec le bonus de Rebirth, donc l'écart restait x2 (x3 avec le VIP) jusqu'au bout : trop fort. **Décision** : le passe `income2` est **supprimé** (config, boutique, textes, tests, guide) ; le **VIP** (799 R$, inchangé) reste seul avec **+50 % de revenu AJOUTÉ au bonus de Rebirth** (`Products.Pass.incomeBonus = 0.5`, `ProductRules.totalIncomeMultiplier` = 1 + 0,08 x niveau + bonus des passes) : x1,5 au Rebirth 0, x2,3 au Rebirth 10 (contre x1,8), x3,1 au Rebirth 20 (contre x2,6) ; l'avantage se tasse avec la progression. `EconomyService.permanentMultiplier` l'utilise (revenu hors ligne compris). Le VIP gagne en plus un **titre doré visible** au-dessus de la tête (`client/VipTagView`, lit l'attribut `Pass_vip`, cosmétique pur) : le « titre doré » de sa description n'existait pas dans le code. **À faire par l'utilisateur dans le Creator Hub** : retirer de la vente (ou supprimer) le game pass « Revenus doublés » 2089772469. Testé en Play : revenu 3/s au lieu de 6/s avec une relique de 2/s, passe supprimé absent, titre visible. Le VIP à 799 R$ pour +50 % reste cher face à sa valeur : à surveiller à la bêta (ventes).

### Reliques : œuvres remplacées pour la modération (2026-12-20, décision de l'utilisateur : « choisis d'autres œuvres »)
Après l'avertissement Roblox dû au Baiser, les 6 œuvres à risque (nu, violence) et Le Baiser sont remplacées par des tableaux du domaine public sans personnage dénudé, sans couple et sans violence. **Les ids ne changent pas** (sauvegardes, Rebirth, Codex) : seuls les noms EN/FR (`Config/Locale`) et les images changent.
- art_olympia -> La Chambre à Arles (Van Gogh) ; art_birth_venus -> La Femme à l'ombrelle (Monet) ; art_liberty -> Surpris ! (Rousseau) ; art_medusa_raft -> Le Voyageur contemplant une mer de nuages (Friedrich) ; art_kiss -> Les Ménines (Velázquez) ; art_creation_adam -> La Tour de Babel (Bruegel) ; art_vitruvian -> La Dame à l'hermine (Léonard).
- Statues (déjà décidé) : art_venus_milo -> Statue de la Liberté, art_samothrace -> Moaï, art_pieta -> Guerrier de terre cuite ; noms reportés dans `Config/Locale`. Les anciens maillages de `Config/RelicModels` restent jusqu'aux maillages Blender (étape suivante).
- Images : à téléverser seulement après accord de l'utilisateur (chaque avertissement compte).

## Reliques v4 : un maillage Blender par relique (2026-12-20)

- Les 56 brouillons en Parts (`tools/studio/build_relics_parts.luau`) sont exportés de Studio (`tools/blender/relics4_parts.txt`, 968 Parts), reconstruits dans Blender en un maillage par relique (`tools/blender/relics4_from_parts.py` : formes lisses, atlas de couleurs unies), puis envoyés en un FBX (Model Roblox 119376710737876, palette 86219871716936). `tools/blender/relics4_to_luau.py` réécrit `Config/RelicModels`.
- Chaque tableau a son cadre et sa toile (quad unité) avec la peinture en `image` (TextureID posé par `ModelView`). Seul « Le Tableau » de la Fouille garde le cadre v2.
- Budget : ~116 000 triangles pour les 56, ~2 000 en moyenne, 5 100 au plus (David).
- Pour changer une relique : modifier le brouillon, relancer l'export, le script Blender, l'envoi et `relics4_to_luau.py`.

## Ménage du HUD : une page Améliorations (2026-12-20)

- Demande du propriétaire : trop de boutons. Pioche, Sac, +1 table et Plus rapide quittent la colonne du Gouffre pour une page **Améliorations** (`client/UpgradesUI`), ouverte par un seul bouton de la colonne. La page mène aussi à la **Sécurité du musée** (filet, alarme) : le bouton Sécurité du HUD est retiré, sa fenêtre reste.
- Depuis la refonte, on ne vole que pendant la Nuit des Voleurs (4 min par heure) : le bouton **Alarme** ne s'affiche que pendant la Nuit, la minute d'alerte avant, ou tant qu'un bouclier tourne (`HeistRules.alarmUseful`, testé). Si `heistNight` est coupé, le vol redevient permanent et l'alarme reste affichée. L'astuce du tutoriel sur l'alarme attend aussi la Nuit.
- Titres des fenêtres : capitales avec accents (« AMÉLIORATIONS », plus « AMéLIORATIONS »).
- Suite (même jour, captures iPhone du propriétaire : « trop gros, ça se chevauche, pas sérieux ») : colonne du Gouffre plus petite (180 px), sous les pièces, boutons du kit avec icône ; Maison et Inviter en boutons du kit avec icône, en pile en bas à gauche ; le cadeau quotidien passe au-dessus d'Inviter (à droite il chevauchait la colonne) ; « Acheter » n'apparaît que devant une relique du tapis.
- Chemin du tutoriel (même jour, capture du propriétaire : la ligne qui guide ne se voyait pas) : les chevrons étaient fins, dorés sur parquet doré, très transparents, et passaient SOUS les disques du parquet de la Rotonde (CanQuery = false, ignorés par les rayons). Refaits : chevrons épais cyan néon (`BaseUI.Colors.GUIDE`), posés au-dessus du décor, le long du chemin calculé par PathfindingService (ligne droite en secours), arrêtés au bord du Gouffre.
- Audit de style de toutes les UI (même jour, demande du propriétaire : « toutes dans le même style ») : polices Antique et FredokaOne remplacées par GothamBlack (bandeau d'expédition, carte du labyrinthe, combat, roulette, Tombeau, cartouche Égypte) ; bandeau d'expédition et pastille Boss passés de cartouche sable à bandeau nuit à contour épais ; Marché et Échange (coupés pour l'instant) passés sur la fenêtre et les boutons du kit ; titres réécrits (Rebirth, caisses) gardés en capitales ; fenêtres centrées sous la barre du haut (la fenêtre de la Faille sortait de l'écran sur iPhone).
- Écrans qui se chevauchaient pendant le tutoriel (même jour, demande du propriétaire : « les pop-up arrivent 1 par 1 ») : nouveau `client/ScreenFlow` (règles pures dans `shared/PopupRules`, testées). Les « moments » (relique révélée, caisse, bon retour, cadeau du jour, retour d'achat, bravo du tutoriel, astuce) passent un par un, le plus important d'abord ; un retour d'achat de plus de 4 s est oublié. La bulle du tutoriel se cache pendant un moment puis revient. Le haut de l'écran devient une pile : bulle du tutoriel, événement, Nuit des Voleurs, Tombeau, retour d'achat et messages se rangent l'un sous l'autre au lieu de se recouvrir.
- Suite (captures iPhone du propriétaire) : fenêtres centrées sur l'écran entier, même marge en haut et en bas (centrées sous la barre Roblox, elles paraissaient trop basses) ; la Faille passe à 496 de haut (son contenu dépassait et le bas était coupé) ; le cadeau du jour ne s'ouvre plus par-dessus une fenêtre déjà ouverte ; les messages (« Trop loin »...) passent en bas au centre, petits, au-dessus du bouton Acheter : en haut, sous la bulle du tutoriel, ils tombaient sur le personnage.
- Site du Gouffre (même jour, choix du propriétaire) : la MOYENNE des Ailes des joueurs présents (`PitRules.siteForPlayers`, testé), arrondie au plus proche et vers le bas en cas d'égalité, au lieu de l'Aile la plus avancée (un seul joueur Égypte rendait les blocs 45 fois plus solides pour tous les débutants). Le matchmaking regroupe déjà par palier ; la moyenne règle les serveurs mélangés (ami d'un autre palier, Rebirth en pleine partie). Tant que personne n'a creusé, le Site suit les arrivées et les départs (avant : Gouffre Classique jusqu'au premier Tombeau, même sur un serveur Égypte).
- Récompenses du Gouffre sans plafond (même jour, question du propriétaire : « si je suis le seul Aztèque, je suis bloqué ? ») : chaque joueur reçoit les reliques, les pièces et les prix de SA meilleure Aile, quel que soit le Site du Gouffre. Avant, un joueur avancé dans un Gouffre plus bas était plafonné à ce Gouffre. La difficulté ne dépend pas du Site (solidité des blocs et dégâts de la pioche ont la même échelle) : le Site ne change que l'aspect et, avec l'option B, le thème du Tombeau. Les prix affichés suivent aussi le Site du joueur (`site` dans PitMine) : avant, l'écran montrait ceux du Gouffre alors que le serveur facturait ceux du joueur. Fouilles : option B retenue (Tombeau seule entrée, exploration en équipe, gardien court), à concevoir.

## 2026-12-20 : le Tombeau, seule entrée des Fouilles (étape 1 de docs/PLAN_TOMBEAUX.md)

- `Settings.Features.riftEntry = false` : le portail de la plaza est retiré au lancement du serveur (il reste dans la place),
  la Faille et la Faille d'entraînement sortent du tutoriel, tout départ par `ExpeditionJoin` est refusé (`err.expedition.tombOnly`).
- Porte du Tombeau construite par `PitService` au fond du Gouffre, au centre ; à l'ouverture, le puits central (3 x 3 colonnes) s'effondre jusqu'à elle.
  Son invite (serveur) fait entrer le joueur dans l'équipe de la Fouille de l'Aile du Site (`DigRules.tombDigFor`) ; départ à 4 ou après 20 s.
  Le Tombeau du serveur est ouvert à tous, sans Aile débloquée : chacun gagne les reliques de sa propre Aile.
- Seuil d'ouverture selon le nombre de joueurs (`PitRules.tombThreshold` : 35 % à 8 joueurs ou plus, jamais moins de 35 % de ce seuil),
  annonce « bientôt » à 70 % du seuil, ouverture forcée après 1 h (décision du propriétaire : un événement régulier).
- Pass « Fouilles Plus » supprimé, combat : 1 salle d'ennemis au plus + un gardien court (étapes 2 et 4, à venir).

## 2026-12-20 : Fouilles en mode B (étape 4 de docs/PLAN_TOMBEAUX.md, faite pour les DEUX Ailes)

- 1 salle de combat au plus (avant : 3) : Classique = l'antichambre du tableau (c1r1) ; Égypte = au milieu du chemin.
- Nouvelle salle « puzzle » (énigme d'équipe) : 2 dalles dorées à allumer ensemble ; une dalle reste allumée 4 s (seul, on court de l'une à l'autre).
  Elle compte comme un combat à vaincre avant le boss (`allCombatCleared`), donne 10 Fragments à la fin validée. Égypte : cul-de-sac tiré par la graine ; Classique : c2r0.
- Gardiens courts, une seule phase : Conservateur 480 -> 300 PV, Anubis 600 -> 360 PV. Limite de durée 8 -> 6 min.
- Bug corrigé le même jour : aucun coffre ne s'ouvrait (Roblox envoie HoldEnded avant Triggered).
- Reste pour l'étape 6 : morceaux et relique spéciale de l'Égypte.

## 2026-12-21 : ménage des Fouilles (étape 2 de docs/PLAN_TOMBEAUX.md)

- Tickets de fouille supprimés partout (récompenses, boutique, sauvegarde). Aucun n'avait été vendu (identifiants Robux à 0).
  Ceux qui restent dans une sauvegarde deviennent des Fragments à la connexion : 25 par ticket (`Combat.Expedition.legacyTicketFragments`,
  environ une Fouille : victoire 40, défaite 10), avec un message. Si l'ajout échoue, les tickets restent et la conversion est retentée.
  Le champ `digs.tickets` reste dans la sauvegarde (toujours 0 ensuite).
- Remplacements : jour 2 de la récompense du jour = caisse + 25 Fragments ; bonus des 3 quêtes = 25 Fragments ;
  Pass de Saison = des pièces (gratuit : 10 min aux paliers 5, 15, 25... ; premium : 15 min aux paliers 10 et 25, 20 min au 55).
  Solo, à relire : la Saison ne donne ni Fragments ni caisse premium (règle du 2026-11-02), d'où les pièces plutôt que des Fragments.
- Pass « Fouilles Plus » supprimé (Q2). Pack de départ : pièces seulement (il donnait 3 tickets) ; solo, à relire : son prix (49 R$) et ses 30 min
  ne changent pas pour l'instant.
- Quête « fais une expédition » retirée (le Tombeau peut ne pas s'ouvrir pendant la session). Remplacée par « Casse 15 blocs au fond du Gouffre »
  (`deepBlocks`, couche 3 = la pierre ou plus bas, `Quests.deepLayerMin`), qui aide aussi le serveur à atteindre le Tombeau.
- L'entrée par la Faille (si `riftEntry` revient à true) garde la gratuite du jour et le délai de 30 min, sans ticket.
- Tests Studio remis à jour avec le mode B et le tutoriel sans Faille (843 vérifications, 0 échec) ; tests Lune du ménage (`50_menage.spec.luau`).

## 2026-12-21 : la grosse pioche descendait le Gouffre en 5 s (avant l'étape 3 de docs/PLAN_TOMBEAUX.md)

Signalé par le propriétaire. Cause : à partir de la pioche 11 (ou 9 avec 10 Renommées), chaque bloc cassait en un coup ; 22 rangées à 4 coups/s
= 5 s, et un serveur bien équipé ouvrait le Tombeau en moins d'une minute. /conseil fait en synthèse (agents du projet non chargés dans
cette session) ; choix du propriétaire : A + C léger + délai minimum, et deux idées à lui (fond plus profond, porte au hasard).
- Coups minimum par couche (`Pit.Layers[].minHits` : 1, 1, 2, 3, 4, 5 ; voir le second retour plus bas) : `ToolRules.hitDamage` plafonne un coup à PV / minHits (arrondi au-dessus).
  Le bloc fêlé (1 PV) reste en un coup. Les petites pioches ne changent pas.
- Bonus de Renommée sur la puissance plafonné à +50 % (`Tools.Rules.renownPowerMax`) ; avant : +15 % par Renommée sans limite (x2,5 à 10).
- Délai minimum : le Tombeau ne s'ouvre pas par le fond moins de 15 min après la graine (`Pit.Tomb.minWaitSeconds`). Fond atteint trop tôt :
  message « encore scellé, s'ouvre dans X min », puis ouverture par la boucle de 5 s. L'ouverture forcée à 1 h reste.
  2026-12-21 (étape 3, `tools/lune/sim_tomb.luau`) : 15 -> 25 min, choix C du propriétaire. La simulation montre que le vrai verrou est la
  pioche 10 (couche cristal) : dès qu'un joueur l'a, le seuil se creuse en 2 ou 3 min, donc le Tombeau s'ouvrait presque toujours à 15 min
  (environ 3 par heure, jamais forcé). Options : A 15 min, B 20 min, C 25 min (environ 2 par heure, chaque Tombeau plus spécial).
  Joueur neuf seul : 1er Tombeau vers 50 min (pioche 10 seulement en Renommée 1) ; il garde l'ouverture forcée à 1 h.
- 2026-12-21, même jour : le Noyau remplace le délai minimum (idée du propriétaire, choix A de ma reco). Constat : avec un minuteur, le fond
  était prêt en 2 ou 3 min puis la porte restait scellée ~20 min (« moment creux », creuser ne servait plus). Variantes simulées
  (`lune run tools/lune/sim_tomb 6 all`) : un fond plus dur avec l'ancien seuil (plafonné à 8 joueurs) ouvre en ~10 min sur un gros
  serveur et ~40 min seul ; exiger la pioche 12 exclut les Renommées 0 et 1. Retenu :
  - nouvelle dernière couche « Noyau » (2 rangées, le cristal passe de 10 à 8 : le Gouffre garde 36 rangées, coque de la place inchangée) ;
    pioche 10, 60 coups par bloc QUELLE QUE SOIT la pioche (PV = minHits), jamais de bloc spécial, la dynamite ne l'entame pas ;
  - seuil PROPORTIONNEL : 30 blocs du Noyau par joueur présent (`Pit.Tomb.blocksPerPlayer`), plafonné à 70 % du Noyau ;
  - délai minimum de sécurité 10 min, ouverture forcée à 1 h inchangée ;
  - butin du Noyau (6 000 pièces, 60 % de Gangue Légendaire ou mieux, 40 % de Fragment) : un peu plus que le cristal à la minute. PROVISOIRE.
  Simulation (config réelle) : graine -> ouverture ~26 min sur serveur mélangé, ~31 min entre débutants, de 1 à 11 joueurs.
  Point faible connu : un débutant (Renommée 0) n'a la pioche 10 que vers 25 min, il n'aide pas au Noyau. Le propriétaire veut une
  récompense rapide pour que les joueurs restent : choix « A + B » le même jour (ci-dessous).
- 2026-12-21 : récompenses rapides, choix du propriétaire « A + B ».
  - A, Cadeaux de jeu (`Config/PlayGifts`, `PlayGiftRules`, `PlayGiftService`, `client/PlayGiftUI`) : échelle PAR JOUR UTC (sa question :
    « toutes les heures de tous les jours ? » -> non) ; 5, 10, 20, 30, 45, 60 min de jeu dans la journée, toutes sessions additionnées ;
    2 min de revenu, 10 Fragments, potion x2 5 min, 5 min de revenu, 20 Fragments, 1 caisse basique ; puis plus rien jusqu'au lendemain
    (rien à gagner à laisser tourner le jeu). Dans l'ordre, un à la fois, versement atomique de la récompense de connexion
    (`DailyService.grantParts`). Sauvegarde `playGifts` (jour, secondes, pris). PROVISOIRE.
  - B, Ferveur du Noyau (`Pit.Fervor`) : à 25, 50 et 75 % des blocs du Noyau à casser, tout le serveur gagne 2 min de +15 % de pièces et
    de chance de Gangue dans le Gouffre ; bandeau sous celui du Tombeau. Bonus de pièces arrondi vers le HAUT (sinon il disparaissait sur
    les blocs à 2 pièces : trouvé par le test). PROVISOIRE.
  Vu en Play (bureau + simulateur iPhone 16 Pro) ; Studio 845/0, Lune 69.
- Fond rallongé : 22 -> 28 rangées (pierre 5, grès 5, obsidienne 6, cristal 5). Parois, bouchons et fond de la place ajustés par la nouvelle
  étape 2c de `tools/studio/build_pit.luau` (idempotente). Descente d'une colonne avec la meilleure pioche : 5 s -> environ 15 s (puis 36 rangées, ~30 s, plus bas).
- Porte du Tombeau tirée par la graine (`PitRules.doorColumn`), plus toujours au centre ; le puits 3 x 3 s'effondre au-dessus d'elle.
- Simulation : Renommée 1 en 27,3 min (27,0 avant) : la progression ne bouge pas. Tests : Lune `55_pioche.spec.luau`, Studio 843/0.

Second retour du propriétaire le même jour (captures) : « le Gouffre paraît creux », « le Tombeau ne s'ouvre pas », « encore plus profond,
vite au début puis de plus en plus long ». Réponses :
- Profondeur 28 -> 36 rangées : 2, 3, 5, 7, 9, 10 rangées par couche, coups minimum 1, 1, 2, 3, 4, 5. Les couches du haut passent vite,
  celles du fond sont épaisses ET dures. Meilleure pioche : environ 30 s pour une colonne. Renommée 1 : 27,4 min (inchangé).
- Effet creux : la fissure rétrécissait le bloc (fentes sur le vide non dessiné) -> le bloc s'assombrit à la place ; les blocs sont dessinés
  sur deux épaisseurs autour d'un trou (une avant) ; recul de caméra limité à 9 studs sous la surface (`Settings.UI.pitCameraZoom`).
- « Ne s'ouvre pas » = la règle voulue (14 colonnes au fond en solo + 15 min) mais invisible. Panneau sur la porte (TombUI) :
  « SCELLÉ · x/14 colonnes au fond · s'ouvre au plus tôt dans mm:ss », calculé par la fonction pure `PitRules.tombDoorStatus` (testée).
  Sans AlwaysOnTop : à travers la roche, il trahirait l'endroit de la porte ; depuis la surface, l'annonce pit.tombSealed suffit.
- Améliorations : pas de changement. Elles repartent déjà à zéro à chaque Renommée et leurs prix montent ; la pioche de test Studio revient à 1.

## 2026-12-21 : Gouffre plus large (rayon 6 -> 9) et éboulis

Crainte du propriétaire : sur un serveur plein, les couches du haut partent en une minute et un nouveau (petite pioche) n'a plus rien à
casser jusqu'au prochain Gouffre (au moins 15 min). Calcul : 565 blocs faciles au rayon 6 ; ensuite la pioche 1 met 14 s par bloc en
couche 3, 40 s en couche 4. Il proposait d'enlever le tapis et d'agrandir ; choix final du propriétaire : agrandir ET garder le tapis
(il deviendra le Bazar et l'Échange, docs/REFONTE section 9), avec des éboulis.
- Rayon 9 (`Pit.Grid.radius`) : 113 -> 253 colonnes. Bord des blocs à 38 studs, trou à 39, lèvre jusqu'à 40,6, tapis à 46 : il reste
  une allée. La corde (rayon 30, dans le trou) est rangée. `tools/studio/build_pit.luau` calcule tout à partir du rayon et refait ce qui
  a été construit pour un autre rayon (l'ancien va dans ServerStorage.PitFloorBackup). La Faille (Portal) n'est pas déplacée : elle est
  retirée au lancement tant que `riftEntry = false` ; à déplacer si l'entrée par la Faille revient.
- Éboulis (`Pit.Rubble`) : quand plus de 40 % des cases des 2 couches du haut sont vides, quelques cases se remplissent toutes les 2 s
  (1 pour 3 joueurs), par le bas (jamais au-dessus d'un puits plus profond), jamais à moins de 7 studs d'un joueur, jamais pendant le
  Tombeau. Bloc d'éboulis = bloc ordinaire de sa couche (pas de bloc spécial). Le seuil de 40 % vient d'un test en Play : sans lui, la
  surface repoussait aussi vite qu'un joueur seul creusait.
- Le compte du Tombeau ne change pas : le serveur garde la rangée la plus profonde jamais atteinte par colonne (`deepestByColumn`).
  Le panneau de la porte affiche désormais ce compte du serveur (`reached`, envoyé avec PitState et PitBroken) au lieu de le recalculer.
- Seuil du Tombeau inchangé en part (seul : 31 colonnes sur 253, 8 joueurs : 89). Le propriétaire le juge peu important : le Tombeau
  revient de toute façon chaque heure. À revoir à l'étape 3 si besoin.
- Tests : Lune 58 OK (éboulis, rayon), Studio 843/0, Renommée 1 = 27,4 min (inchangé).

## 2026-12-21 : « Le Sarcophage d'or », relique de la Fouille d'Égypte (étape 6 de docs/PLAN_TOMBEAUX.md)

Choix du propriétaire entre le masque et le sarcophage : le sarcophage.
- Nouvelle relique `special_sarcophagus` (Épique, Aile « Special », jamais sur le tapis ni en caisse), à ne pas confondre avec
  `egypt_sarcophagus` (Légendaire du tapis). Modèle : le maillage du sarcophage, en or massif (`RelicModels` champ `color`, rendu métal).
- 3 morceaux par Fouille d'Égypte (`Labyrinth.Variants.normal.pieces`) : des cartouches d'or, un par salle de passage, d'abord hors du
  chemin du boss (`LabyrinthRules.pieceRoomIds`, testé sur 80 graines). Message « Morceau du Sarcophage d'or trouvé ! (2/3) ».
- Les textes et la relique viennent de `Digs.reward` (clés par Fouille) ; « 1 relique par jour » devient 1 par jour ET par Fouille
  (`loot.digRelicDays`, l'ancien `paintingDay` est repris pour la Classique au chargement).
- Bug corrigé au passage : le plafond du bonus de Fragments comptait un seul morceau et oubliait l'énigme (20). En Égypte, coffre + piège
  + énigme (25) étaient déjà rognés. Nouveau plafond calculé : `LabyrinthRules.maxBonusFragments()` = 40.
- Outil de test Studio : DevHooks `pitSite("Egypt")` impose le Site du Gouffre (Tombeau des Pharaons sans Renommée 10).
- Vérifié : Lune 61 OK, Studio 845/0 ; en Play, une Fouille d'Égypte part avec 3 morceaux dorés dans 3 salles. Pas vérifié en jeu : le
  ramassage d'un morceau (fenêtre de Studio cachée, les invites ne s'affichent pas) ; même code que les morceaux du Tableau.

## 2026-12-21 : Gouffre habillé, étape 5a (matières, lumière, poussière)

- Nouveau champ `look` dans chaque `Pit.Sites` (lu par `PitView`, client seulement) : une matière par couche, une teinte d'image
  (ColorCorrectionEffect, légère), une lampe portée par le joueur dans le Gouffre, la couleur de la poussière, et `rimFall` (sable qui
  coule du bord, Égypte seulement).
- Écart avec le plan (section 7) : des matières INTÉGRÉES de Roblox au lieu de MaterialVariant (aucune texture à téléverser, légères
  sur mobile, et la couleur de la couche les teinte). Classique : terre, boue, roche, grès, basalte, glace. Égypte : sable, calcaire,
  grès, granit, marbre (lapis), feuille d'or. Slate reste réservé au bloc fissuré (contrôlé par `PitRules.validate`).
- Lampe (PointLight, portée 22) : vu en Play, sans elle le fond du Gouffre est presque noir avec les matières texturées.
- Coût mobile : 1 émetteur de poussière qui suit le joueur (8 grains/s), 6 filets de sable (Égypte), 1 lumière. À vérifier sur iPhone.
- Demande du propriétaire (même jour) : « élargir l'ambiance autour du Gouffre ». Deux zones (`Pit.Ambience`) : aux abords (jusqu'au
  tapis, 63 studs) teinte à moitié, poussière, brume de grains qui monte du Gouffre (30 grains/s, coupée loin du Gouffre) ; dedans, teinte
  entière et lampe. Les 4 lanternes du bord (`PitDecor`, « LanternFlame ») prennent la lumière de l'Aile.
- Restent pour l'étape 5 : décor du bord par Aile (Blender), sons (AudioPlayer), porte du Tombeau par Aile.

## 2026-12-21 : creuser pendant le Tombeau

- Bogue trouvé au check complet : pendant les 4 min du Tombeau ouvert, le serveur refusait tous les coups (drapeau `collapsing`), alors
  que le client montrait des fissures. Choix du propriétaire : on creuse pendant tout le Tombeau ; seuls les 12 s d'Effondrement
  (nouveau drapeau `refilling`, envoyé au client) bloquent les coups. `collapsing` bloque toujours les éboulis et le contrôle du Tombeau.

## 2026-12-21 : Gouffre habillé, étapes 5b, 5c, 5d (décor du bord, sons, porte par Aile)

- Aucun nouveau modèle ni téléversement : on réutilise les kits 3D des Fouilles (`ExpeditionDecor` pour l'Égypte, `ClassicDecor`),
  via `PitDecorKit`. Le décor est posé par le CLIENT (`PitDecorView`, sans collision) selon `look.decor` ; il change avec le Site.
- Égypte : 4 obélisques, 4 braseros (flamme, lumière, son de feu en 3D) à la place des lanternes, 12 frises sur la paroi du Gouffre
  sous la surface. Classique : caisses, caisses empilées, statues sous drap, chevalets (les Réserves du musée).
- Le passage entre le bord (39) et le rail du tapis roulant (46) est étroit : tout le décor au sol est à 43 studs, et `PitRules.validate`
  refuse une pièce qui déborde (`Pit.Decor`). Vu en Play : à 47 studs, les obélisques étaient posés sur le rail du tapis.
- Sons : banque PRO SOUND EFFECTS publiée sur Roblox (bruitages pros, gratuits, autorisés partout), ids dans `Sounds.Pit`, joués par
  `PitAudio` avec la nouvelle API (AudioPlayer). Coup et casse selon la couche (`look.surfaces` : terre/sable ou roche), éboulis,
  grondement de pierre à l'ouverture et à l'Effondrement, grondement sourd en boucle dans le Gouffre, feu des braseros. Choisis sur leur
  description : volumes à régler à l'oreille. `SoundService.DefaultListenerLocation` doit rester « Camera » (un script ne peut pas le
  changer).
- Porte (`look.door`, posée par le serveur) : matière du cadre et du sceau, moulure dorée, et une pièce posée à plat sur le sceau
  (Égypte : relief de l'ankh `door_art` ; Classique : cadre de tableau vide), cachée quand le sceau s'allume.
- Au passage : le message `run.piece.Egypt` (morceau du Sarcophage) était muet ; il joue maintenant le son « piece ».
- 2026-12-21 : remise à zéro de TOUS les profils (demande du propriétaire) : `Settings.Data.storeName` passe à « PlayerData_v3 ».
  Rien n'est effacé : les données d'avant restent dans « PlayerData_v2 » (et v1) ; revenir à l'ancien nom les rend. Effet en jeu à la
  prochaine publication de la place.
- 2026-12-22 : retours du propriétaire après avoir joué (liste complète dans ses notes).
  - Bug du hub sur téléphone (un ami : marcher sur les guichets ne faisait rien) : avec StreamingEnabled, le modèle MenuHub n'était pas encore
    chargé au démarrage du client ; PlatesView posait des plaques de secours ailleurs et les vrais guichets ne réagissaient plus. MenuHub passe
    en « Persistent » dans la place, et le client l'attend (20 s) avant de brancher les plaques. Vérifié en Play avec un rayon de streaming de 64.
  - Noyau : 45 coups par bloc au lieu de 60. sim_tomb : ouverture vers 20 à 24 min au lieu de 26 à 31 (même seuil de 30 blocs par joueur).
  - Caisse basique : 100 Fragments au lieu de 120.

  - Remplacer (musée plein, achat sur le tapis) : TOUTE relique du musée peut être remplacée, quelles que soient la rareté et la mutation
    (avant : ni mutée, ni Légendaire+, ni exigée par le Rebirth). Restent exclues : les reliques des coffres et celles en train d'être volées.
  - Choix pour la Réserve : Bazar gardé entre 50 % et 300 % de la valeur ; l'Atelier garde sa file, une relique raffinée va dans la Réserve
    si le musée est plein ; la Réserve compte pour le Codex, pas pour les reliques exigées au Rebirth ; le Rebirth s'applique aussi à la Réserve.
    Sélecteur d'Aile du butin du Gouffre : PERSONNEL, changement limité dans le temps. Reliques gardées au Rebirth selon le niveau (R1 : Épique+,
    R5 : Légendaire+). À construire.
- 2026-12-22 : bug « on traverse le bloc du haut du Noyau » : la tête R15 n'a pas de collision et le corps solide tient dans 4 studs ;
  dans un tunnel d'un bloc de haut, la tête et la caméra entraient dans le bloc du dessus. PitView soude une boîte invisible et solide
  à la tête du joueur dans le Gouffre (vérifié en Play : le personnage s'arrête devant le tunnel). Sélecteur d'Aile du Gouffre :
  un changement par HEURE (choix du propriétaire). Rebirth : R1 à R4 gardent Épique+, R5 et après Légendaire+ (validé).
- 2026-12-22 : « musée trop lumineux, et les reliques dedans » + « aura pour les reliques mutées ». L'aura de RARETÉ sur chaque relique
  (BillboardGui insensible à la lumière) ne reste que sur les reliques MUTÉES, à la couleur de la mutation (ModelView, RelicModels.
  mutationAuraTransparency 0.5). Éclairage de la PLACE (Lighting, réglé dans Studio, pas dans src/) : Brightness 2 -> 1.4,
  ExposureCompensation 0 -> -0.25, Bloom 1 -> 0.45 (seuil 2 -> 2.4), WarmBloom 0.3 -> 0.15. À sauvegarder avec la place.
  Autres retours faits le même jour : tourner la caméra sur téléphone ne casse plus de bloc (ToolRules.touchDig), objectif « Rebirth
  disponible » seulement avec les reliques exigées, coffre sans délai hors de la Nuit des Voleurs, pile en bas à gauche plus haute
  (BaseUI.leftStackBottom), Filet à la place de la colonne du Gouffre, bouton « Quitter la Fouille » explicite.
- 2026-12-22 : RÉSERVE (plan des retours, phase 2). data.loot.reserve devient la Réserve du musée (ReserveRules, ReserveService) :
  illimitée (plafond technique Settings.Reserve.maxEntries = 1000), sans revenu, jamais volée, comptée par le Codex. Deux sortes
  d'entrées : « en attente » (caisse, échange, Atelier quand le musée est plein) posées toutes seules dès qu'une vitrine se libère,
  et « rangées » (kept, par le joueur) qui n'en sortent que sur demande. Actions : Ranger (Mes reliques), Exposer (première vitrine
  libre ou ÉCHANGE avec une relique posée), Vendre (deux appuis). L'Atelier ne bloque plus : musée plein -> Réserve.
  Vente : TOUTE relique se vend (moitié du prix de base, la mutation ne change pas le prix) ; maintien de 2,5 s au socle pour une
  Légendaire+ ou une mutée. Corrige « remplacer n'importe quelle relique » (b563712) qui refusait encore ces reliques (prix nil).
  Sac : plus de dépôt automatique en entrant au musée (sauf à l'étape « rapporte-la » du tutoriel) ; le bouton devient
  « Tout raffiner » (toujours dans son musée : sinon la capacité du sac ne voudrait plus rien dire).
- 2026-12-22 : Rebirth, reliques gardées SELON LE NIVEAU (Settings.Rebirth.keepByLevel) : Rebirth 1 à 4, Épique et plus ; Rebirth 5 et
  plus, Légendaire et plus. La Réserve est remise à zéro avec la même règle (les reliques exigées n'y sont pas protégées : elles ne
  comptent que dans le musée). L'écran du Rebirth affiche la rareté gardée et les reliques de Réserve perdues.
  Tapis, musée plein : « Mettre en Réserve » achète sans rien vendre (en attente d'une vitrine).
- 2026-12-22 : SÉLECTEUR D'AILE du Gouffre (phase 4). Personnel (data.pit.wing), un changement par heure (Pit.WingChoice.cooldown,
  heure du serveur). Il ne change QUE l'Aile des reliques des Gangues (WingRules.lootWing) ; pièces et prix des améliorations restent
  ceux de la meilleure Aile (sinon : acheter bas dans une Aile basse puis revenir). Le Gouffre partagé garde son aspect (moyenne des
  meilleures Ailes du serveur). Bouton « Aile : … » dans la colonne du Gouffre dès deux Ailes débloquées.
- 2026-12-22 : 7e GUICHET du hub « Caisses » (phase 5) : la dalle ouvre le panneau d'OUVERTURE des caisses (CrateUI, Fragments et
  caisses gagnées), pas la boutique Robux. Pour tenir entre les murs des musées voisins, les 7 guichets sont reconstruits à l'échelle
  1,15 (avant 1,35) par tools/studio/build_hub_booths.luau ; copie de l'ancien hub dans ServerStorage.MenuHub_backup_2026-12-22.
  MenuHub reste en ModelStreamingMode Persistent (fixé par le script). Place sauvegardée (à publier).
- 2026-12-22 : BAZAR branché à la Réserve (phase 6) : on peut vendre une relique de sa Réserve (elle devient « rangée ») ; l'acheteur au
  musée plein la reçoit dans SA Réserve au lieu d'un refus ; la marque « payée » suit (CrateService.grantRelic). Fourchette inchangée
  (50 % à 300 % de la valeur). Mise en vente testée en Play (seul) ; l'ACHAT demande deux joueurs : Settings.Features.market reste
  false jusqu'au test à deux (Studio, Test > Clients et serveurs, 2 joueurs), puis passer à true.
- 2026-12-22 : MUSÉE QUI GRANDIT (phase 7). Chaque musée démarre à 1 étage ; couronne, fronton et enseigne montent avec les étages, les
  colonnes s'allongent (FacadeRules pur, MuseumFacade côté serveur, appelé par MuseumService). La place garde le dessin à 2 niveaux : le
  serveur le mémorise au démarrage et repart toujours de lui. La salle des coffres ne monte pas.
  default.project.json : Lighting.Brightness 2 -> 1.4, sinon chaque synchro Rojo annulait le réglage « musée trop lumineux ».
- 2026-12-22 : la PORTE DU TOMBEAU fait 3 x 3 blocs (12 studs, avant 10), toute la largeur du puits : PitRules.doorSize suit
  Pit.Tomb.shaftRadius ; sceau, moulure et relief grandissent avec elle. Cadres d'enseigne orphelins (Rotunda.Decor.SignFrames, ils
  flottaient devant les musées) déplacés dans ServerStorage.SignFrames_backup_2026-12-22 (place sauvée v431).
- 2026-12-22 : CODES CADEAUX (demande du propriétaire : codes limités, pour le Discord et les concours). Liste dans ConfigService
  (`promoCodes`, serveur seulement, modifiable sans publier), limite globale par compteur DataStore (UpdateAsync, place réservée AVANT de
  verser, rendue si le versement échoue), une fois par joueur (data.codes), pause d'une minute après 8 codes faux. CodeRules (pur),
  CodeService, CodeUI. Mode d'emploi : docs/CODES.md. Interrupteur : Settings.Features.codes.
- 2026-12-22 : AILE SECRÈTE (demande du propriétaire). Pas de Gouffre, tapis ni caisse : elle n'est PAS dans Config/Wings mais dans
  Config/SecretWing (reliques `wing = "Special"`, « Secret » étant déjà une rareté) et n'a qu'un onglet du Catalogue. 9 reliques : les 3
  spéciales existantes + 6 UNIQUES (`unique = true`, 1 pièce/s) : 2 pour une Aile finie à 100 % (vérifié toutes les 3 s, vaut aussi pour les
  anciens joueurs), 4 cachées dans la carte (construites par SecretService, invite « ??? »). Une fois par compte (data.secret.taken). Une unique
  ne se regagne pas : ni vente, ni vol, ni échange, gardée à tout Rebirth, et elle ne compte ni comme « une Rare ou mieux » au Rebirth ni dans
  l'objectif du HUD. Pas de bonus de set pour cette Aile. Interrupteur : Settings.Features.secretWing.
  VARIANTES : par Aile, une relique de base par rareté (16 en tout) a un double secret (« Le Pinceau caca »), relique à part entière de l'Aile
  Secrète (`base` dans Config/Relics). Quand la base est déjà au Catalogue, chaque exemplaire tiré (Gangue, caisse, tapis) a 1 chance sur 2000 d'être
  la variante ; aucun boost ne change ce nombre. Même revenu et même prix que la base, vendable et volable comme elle, gardée au Rebirth, ne
  remplace jamais une relique exigée par le prochain Rebirth que le joueur n'a pas encore. (Un premier essai en mutation « Fantôme » x10 a été abandonné : mal compris.)
  Catalogue : une seule Aile « bientôt » affichée, les onglets passaient sous « Mes reliques ».
  Modèles : tools/blender/relics5_secret.py -> assets/relics5 (palette v4 réutilisée, aucune image nouvelle).
- 2026-12-22 : DYNAMITE EN ROBUX (demande du propriétaire). 199 R$ (aligné sur « 3 caisses » : ~3,8 Gangues mesurées par explosion). Elle s'ajoute
  à un stock (data.pit.dynamite, gardé au Rebirth) et s'utilise depuis une fenêtre près du Gouffre, jamais d'un seul toucher. Le serveur choisit le
  cube 3x3x3 le plus plein à 2 cases du joueur ; moins de 20 blocs = refus sans rien consommer. Jamais le Noyau ; elle suit la pioche du
  joueur, avec au moins la force de la pioche 2 (sinon 18 blocs au plus : inutilisable pour un débutant qui a payé). Pièces, Fragments et
  Gangues des blocs, 2 Gangues garanties, sac plein -> Atelier. Contenu aléatoire payant : chances par profondeur affichées avant l'achat
  (DynamiteUI, bouton % de la Boutique), masquée et refusée si PaidRandomRestricted, reliques marquées `paid`.
- 2026-12-22 : 7 produits et 2 passes créés dans le Creator Hub (accord du propriétaire), sans image à eux. Plus aucun identifiant à 0 dans Products.
- 2026-12-22 : LUMIÈRE DES MUSÉES. Les dalles du plafond sont des SurfaceLight vers le bas (portée 30, intensité 1,1), plus des PointLight : ceux-ci
  traversaient les planchers, s'additionnaient aux étages et brûlaient les reliques dorées et blanches. L'étage ouvert garde ses lampes.
- 2026-12-22 : COULEUR DE RARETÉ EN TEXTE : toujours `BaseUI.readable(couleur)` (Secrète et Du Vide, presque noires, étaient illisibles sur les fonds
  bleu nuit). `onParchment` (ancien thème clair) supprimé.
- 2026-12-22 : CATALOGUE : une relique découverte montre son modèle 3D immobile (ModelView.preview avec `onStill`) ; inconnue, elle reste en silhouette.
- 2026-12-22 : 56 modèles v4 renvoyés (Model 115802109795258) : beaucoup de faces étaient à l'envers, donc invisibles.
- 2026-12-22 : MARCHÉ ACTIVÉ (phase 6 du plan : « tester à deux, puis l'activer »). Test automatique avec deux vrais clients : 30 contrôles, 0 échec
  (tools/studio/duo_server.luau). Corrigé au passage : vendeur au plafond de pièces = vente refusée (il perdait la relique sans être payé, même cas
  dans l'Échange) ; achat en deux touchers (la liste se retrie toute seule) ; uniques absentes des listes de vente et d'échange ; une relique reçue
  par échange entre au Catalogue. L'Échange direct passe le même test mais reste coupé (Settings.Features.trade), au choix du propriétaire.
- 2026-12-22 : VOL testé avec deux clients (tools/studio/duo_steal_server.luau) : 15 contrôles, 0 échec (Nuit, distance, maintien, téléportation
  trichée, filet, livraison, protection, unique).
- 2026-12-22 : AUTEL DES AILES (demande du propriétaire : « trop de boutons »). Le bouton « Aile : … » du HUD disparaît ; un petit autel au bord du
  Gouffre, côté musée des Services, ouvre la même fenêtre (PitAltarView, Config/Pit.WingAltar). Local : chacun y voit son Aile. Touche F, car E achète
  sur le tapis voisin. Règles serveur inchangées. Caché tant qu'une seule Aile est débloquée.
  Emblèmes : Buste en plâtre (Classique), masque de Toutânkhamon (Égypte).
- 2026-12-22 : MOINS DE BOUTONS (choix du propriétaire). Marché : 8e guichet du musée des Services ; Codes : bouton dans la Boutique ; cadeau de jeu :
  bouton visible seulement quand il est prêt ; Maison et Inviter inchangés.
- 2026-12-22 : HUB DES MENUS À ÉTAGE (demande du propriétaire). 2 niveaux de 4 guichets, agrandis (échelle 1,15 -> 1,6), deux escaliers. En bas les plus
  utiles : Boutique, Marché, Quêtes, Rebirth ; en haut : Catalogue, Caisses, Pass de Saison, Récompense du jour. Pour changer un guichet de place :
  LEVELS dans tools/studio/build_hub_booths.luau, relancer en Édition, sauvegarder la place. PlatesView lit la taille réelle des dalles.
- 2026-12-22 : sur un écran étroit (moins de 900 px), la pile de bandeaux du haut est décalée de 36 px à gauche (ScreenFlow) : elle couvrait l'objectif.
- 2026-12-23 : MANETTE (demande du propriétaire). Touches dans Config/Controls : R2 creuser / pouvoir, X acheter, B esquiver / fermer, L1 filet, R1 « Compris ! »,
  croix = Maison, Améliorations, Sac, Tout raffiner. `Gamepad.luau` rend navigable toute fenêtre dont le fond s'appelle « Dim ». Au Gouffre on vise avec
  la caméra (bloc entouré), sinon le bloc devant les pieds. Clavier, souris et tactile inchangés. Consoles à ne cocher qu'après un essai sur une vraie manette.
- 2026-12-23 : ÉCRAN DE CHARGEMENT refait (`src/first`, placé dans ReplicatedFirst). Il attend seulement icônes, sons et reliques (5 s au moins pour lire le message, 8 s au plus au lieu de 25) ;
  monstres et décor se chargent ensuite. Message « jeu en bêta, bug = serveur communautaire ». RÈGLE ROBLOX (doc du 2026-12-18) : aucun lien social ni invitation
  Discord dans le jeu, seulement « le lien est sur la page du jeu » ; le lien se met dans Creator Hub > Engagement > Social Links (âge vérifié, 16 ans et plus).
- 2026-12-23 : MUSIQUE DE FOND continue (`client/Music`, `Config/Music`) : deux morceaux « Small Discoveries » d'APM Music à la suite, volume 0,08. Pas de bouton
  pour la couper (réglage de volume du menu Roblox).
- 2026-12-23 : bouton « BUG/IDÉE » (bugs et suggestions) dans la barre de la Boutique : fenêtre d'avis officielle de Roblox (`SocialService:PromptFeedbackSubmissionAsync`), messages lus dans
  Creator Hub > Audience > Feedback. Ne marche ni dans Studio ni pour le propriétaire. À FAIRE par le propriétaire : lien Discord dans Social Links.
- 2026-12-23 : COMBAT DES FOUILLES (demande du propriétaire). Le coup automatique est circulaire : toutes les 0,8 s, 10 dégâts à TOUS les ennemis à 6 studs ou moins, dos compris
  (avant : le plus proche, dans un cône de 140°). Combats plus faciles contre les groupes : à surveiller en bêta (`Combat.Player.attackDamage`, `attackRange`). Le geste, l'impact et
  l'anneau du pouvoir sont de l'affichage (`CombatHit`, `CombatFx`, `PickaxeView`).
- 2026-12-23 : SALLE DE COMBAT DURCIE (demande du propriétaire : « il faut un risque de perdre »). Avant, elle durait 4 à 7 s et même un joueur immobile la passait.
  Classique : 9 ennemis (6 bustes, 2 armures, 1 statue) ; Égypte : 10 (7 scarabées, 2 momies, 1 grosse momie). Plus de PV et de dégâts, joueur 140 -> 180 PV, gardien raccourci
  (on y arrive blessé, sans soin). Nouveau : les dégâts ennemis montent de 25 % par joueur en plus (`Scaling.damagePerExtraPlayer`). Entraînement : mêmes vagues douces.
  Réglé avec `lune run tools/lune/sim_combat [combats] [bonus %]`. Victoires solo simulées, joueur moyen : 72 % Classique, 49 % Égypte. Un bonus de relique de +10 % (dégâts et PV)
  donne déjà 93 % et 85 %, +25 % rend tout gagné : les futures reliques de combat devront donner de PETITS bonus, ou de nouvelles Fouilles plus dures.
- 2026-12-23 : RENDU « COMME LES MINIATURES » (demande du propriétaire). Tous les réglages dans `Config/Look`. Éclairage `Realistic` (avant `Soft`) :
  il ne s'écrit que dans la PLACE, un script en jeu n'en a pas le droit. Hub : soleil bas et doré, 8 projecteurs, rayons aux fenêtres, or et parquet
  réfléchissants. Reflets : le Sky contient des images livrées avec Roblox (`indoor512`, `white.png`), jamais visibles ; le ciel bleu verdissait l'or.
  Fouilles : pavés et calcaire (Égypte), parquet ciré (Classique), braseros en feu, ombres pour les 2 lampes les plus proches seulement
  (`client/RoomLights`, mobile). Noyau du Gouffre : Foil au lieu de Neon. Matières et lumières de la place : `tools/studio/polish_graphics.luau`
  (réexécutable). `default.project.json` ne fixe plus Ambient, Brightness ni Technology : la synchro Rojo écrasait le rendu.
  Remplace les valeurs « musée trop lumineux » du 2026-12-22. Mesuré sur PC : 1,5 ms de GPU au maximum, 0,4 ms en qualité basse. Pas testé sur téléphone.
- 2026-12-23 : FOUILLE CLASSIQUE, coins de lumière (accord du propriétaire) : appliques sur les pilastres, lanternes sur les caisses, projecteurs sur les
  statues et le Grand Cadre, plafonniers plus faibles, poussière (client/RoomLights, aussi en Égypte). Bug corrigé dans `decorate_classic_arena.luau` :
  le tapis (posé au centre exact) partait à y = -1 000 000 et les étagères étaient de travers. Ordre des scripts : decorate_classic_arena, PUIS polish_graphics.
- 2026-12-23 (vidéo v3) : trois défauts vus au tournage et corrigés dans le jeu. Filons d'or : Foil + contour (avant : Neon, aplat jaune fluo) ; Atelier : lampe de
  l'établi plus forte + lumière douce devant (client/WorkshopView) ; Fouilles : lueur qui suit le joueur côté caméra (`Look.rooms.player`, client/RoomLights),
  sinon lui et les ennemis étaient noirs à contre-jour.
- 2026-12-23 (damier du hub) : les 48 cases autour du tapis étaient des rectangles qui se chevauchaient à la même hauteur, d'où un clignotement (z-fighting) signalé par
  le propriétaire. Elles sont taillées en éventail par `tools/studio/trim_rotunda_tiles.luau` (à relancer après `build_rotunda`). Place enregistrée (version 496).
- 2026-12-24 : remise à zéro de TOUS les profils avant la bêta (demande du propriétaire) : `Settings.Data.storeName` passe à « PlayerData_v4 ».
  Rien n'est effacé : revenir à « PlayerData_v3 » rend les anciennes données. Effet en jeu à la prochaine publication de la place.
- 2026-12-27 : deux bugs corrigés. (1) L'écran « REBIRTH N ! » disait toujours « Légendaires et plus » : il affiche maintenant la vraie rareté gardée
  (`RebirthRules.keepRarityKey`, Épique de R1 à R4, Légendaire ensuite). (2) Fouille Classique : 4 emplacements de morceaux de tableau sur 10 étaient dans
  les caisses ou collés au piédestal ; déplacés dans la place (3 arènes) et dans `tools/studio/build_classic_arena.luau`.
- 2026-12-27 (4 retours du propriétaire) : (1) vendre ne fait plus remonter la liste en haut : `BaseUI.scrollMemory` (Mes reliques, Réserve, Marché).
  (2) Relique déjà possédée = déjà au Catalogue, mutation ignorée : plus de carte animée à la sortie de l'Atelier, un message court ; caisse à l'unité : la
  roulette reste, la carte de révélation non. Le serveur envoie `known`, lu AVANT la pose. (3) « Déjà possédée » sur le tapis, la fiche d'achat et le
  Marché ; dans la Réserve, « En double » (aussi au musée, ou deux fois dans la Réserve). (4) Bouton « Caisses » rangé dans la pile de gauche, visible
  seulement s'il y a une caisse à ouvrir (avant : aussi quand la Réserve n'était pas vide, et par-dessus « Inviter »).
  Bug trouvé en route : musée plein, le Catalogue n'était pas renvoyé au client (`MuseumService.publishCodex`).
- 2026-12-27 (HUD, capture iPhone du propriétaire) : la pile du haut (tutoriel, astuces, bandeaux) monte sur la rangée des pièces quand elle tient entre
  les boutons Roblox et le panneau des pièces (`ScreenFlow.topRow`), sinon elle reste dessous. Panneau des pièces 158 x 62 (avant 214 x 70). Colonne de
  droite collée au bord : `BaseUI.hugRight` entre dans la bande réservée à l'encoche (20 px du bord, 52 si l'encoche est à droite). « Sac » devient un
  vrai bouton du kit (bleu, rouge quand il est plein) ; « Atelier » reste une étiquette, il n'y a rien à toucher. Planning : `docs/PLANNING.md`.
- 2026-12-27 (retour du propriétaire) : bulle du haut au centre exact de l'écran sur téléphone (avant : 36 px à gauche) quand elle tient sur la rangée des
  pièces. Touches de manette : `BaseUI.usingGamepad` = manette préférée par Roblox ET vraiment utilisée (un appui, un stick poussé) ; branchée ne suffit plus.
- 2026-12-27 (demande du propriétaire : « il faut un intérêt à faire des Rebirths, plus que les 8 % ») : un CADEAU à chaque Rebirth, `Config/Rebirth.Gifts` :
  des Gangues partout (petites R1 à R3, moyennes ensuite, grosses à R10 et de R15 à R20), plus un ou deux extras parmi Fragments, Caisse, Caisse d'Aile, 1 ou 2
  dynamites, potion de chance (serveur, plafond 10 min). Montants PROVISOIRES. Versé par `RebirthService.grantGift` dans la section sans yield du Rebirth ; un
  plafond atteint ne bloque pas le reste. Même liste en images avant et après : `client/RebirthGains`. Une relique sortie d'une dynamite offerte reste marquée
  « payée » (le stock ne distingue pas offerte et achetée). « Tu perds » montre enfin la pioche et le sac, qui repartent au niveau 1 (`PitService.onRenown`).
- 2026-12-27 : cadeaux des 60 minutes : place fixe dans la pile de gauche ; en attente, petite image et compte à rebours sans cercle ; prêt, vrai bouton rond.
  Relique du Conservateur : offerte au Rebirth 20, le dernier niveau jouable (essai à 30 annulé le jour même par le propriétaire). Indice du Catalogue corrigé (il disait 30).
  Indices du Tableau et du Sarcophage corrigés : il faut les 3 morceaux (une fois par jour), la victoire n'est pas exigée.
- 2026-12-27 (interface des Fouilles, maquette v3 validée par le propriétaire) : plus de fenêtres pendant une Fouille, tout est posé sur le jeu.
  Habillage par Fouille dans `Config/DigLooks` (images, boutons, carte), briques dans `client/DigKit` ; une nouvelle Aile = une ligne. Notre vie en bas, celle du
  boss tout en haut, une petite barre sur la tête de chaque ennemi (`EnemyView`). Carte sans cadre, qui s'agrandit au toucher, avec « Quitter » dessous.
  Départ : `client/DepartureUI` (remplace le panneau d'équipe de TombUI). Fin : cartes à retourner (`shared/EndCards`, `client/EndScreenUI`), impossible à passer,
  joueur immobile, fermeture automatique après la dernière carte ; sans rien à toucher (il n'a pas combattu) ou en cas d'erreur, l'écran se ferme seul.
  Les deux écrans pleins passent devant tout (`ScreenFlow.block`). La caisse gagnée va dans le stock : plus de bouton « Ouvrir la caisse » à la fin.
  Quitter soi-même la Fouille ne montre pas de cartes (rien n'est gagné, règle inchangée).
- 2026-12-27 (retours du propriétaire après un essai de la Fouille d'Égypte ; vérifié aussi en Classique) :
  (1) La fin se joue DANS la Fouille : on reste où l'on est mort (ou où l'on a gagné), on retourne ses cartes, puis noir et retour au musée. Le serveur garde l'arène
  (`ExpeditionService.stayForCards`, attribut `ExpeditionEnding`), le client demande la sortie (`ExpeditionExit`), 45 s au plus (`Labyrinth.EndStaySeconds`).
  Quitter soi-même, une Fouille annulée ou l'entraînement perdu : retour immédiat, sans cartes.
  (2) Morceaux cachés DERRIÈRE un meuble (`Labyrinth.HidingProps`, `LabyrinthRules.hideSpot`), dans les deux Fouilles ; les « PieceSpots » du décor ne servent plus.
  (3) Carte : une porte encore fermée (boss, combat en cours) porte un cadenas ; avant, la salle du boss avait l'air ouverte.
  (4) Messages sans cadre (`RunBannerUI`), explication de la première Fouille en 3 images (`DigIntroUI`), invites des coffres et morceaux au style des boutons de
  combat (`DigPromptUI`). Le compte des morceaux s'affichait « {0}/{1} » : les nombres n'étaient pas transmis au texte.
  (5) Coffre de la salle au trésor (Égypte) : gardé, il annonce ses 10 Fragments. L'énigme sera revue plus tard, ou pas.
- 2026-12-27 (interface du Tombeau au nouveau style) : même bandeau velours et or pour le Tombeau, l'Effondrement et la Ferveur (image, titre doré, détail, temps à droite).
  La porte scellée montre une barre (blocs du Noyau cassés) et le temps minimum restant ; ouverte, elle a un gros bouton « Entrer » (`DigPromptUI`).
  Le message « le Tombeau est ouvert » est supprimé : le bandeau le dit déjà (seule l'ouverture forcée après 1 h garde son message, qui dit pourquoi).
  Un joueur qui a déjà fait ce Tombeau ne voit plus le bandeau, et la porte dit « Déjà visité » (attribut `TombDone`, affichage seulement).
- 2026-12-27 : fiche de style unique `docs/STYLE_GUIDE.md` (interface « Velours et or », icônes, 3D, style et création d'une Aile). Les anciennes fiches ne comptent plus
  pour l'apparence. Les styles Aztèque et Préhistoire y sont des propositions, à valider. Boutique : une image par passe, textes plus grands et plus courts ; onglets du Marché.
- 2026-12-28 : remise à zéro de TOUS les profils avant les pubs (demande du propriétaire) : `Settings.Data.storeName` passe à « PlayerData_v5 ».
  Rien n'est effacé : revenir à « PlayerData_v4 » rend les anciennes données. Effet à la prochaine publication.
- 2026-12-28 : 7 entonnoirs en plus de l'accueil (`docs/FUNNELS.md`). L'accueil commence maintenant par l'arrivée : ses étapes sont décalées d'un numéro.
- 2026-12-28 : une relique exigée par le Rebirth compte aussi dans la Réserve, et y est gardée (remplace la règle du 2026-12-22 « seulement au musée »). Vu sur la sauvegarde d'un testeur : 6 M de pièces, Rebirth 0.
- 2026-12-28 : les Gangues offertes (Rebirth, Tombeau, dynamite) vont dans le sac, même plein, et non plus dans l'Atelier : le joueur les ouvre lui-même.
- 2026-12-28 : prix relevés (pioche 4 à 12 : x1,4 à x2,5 ; sac, tables, vitesse : environ x1,6), plus +10 % par Rebirth sur la pioche et le sac (plafond +50 %). Simulateur : Rebirth 1 de 27 à 32 min, pioche 8 de 16 à 22 min.
- 2026-12-28 (event du Nouvel An, plan validé par le propriétaire) : du 31 décembre au 10 janvier, tout à l'heure de Paris et sans republier (`Config/NewYear`). Boosts : revenu x1,25, chance du tapis x1,5, ami +20 % (max +100 %). « Route de Minuit » : 5 paliers (250 à 7 000 points, environ 10 à 12 h), le dernier donne l'Horloge de Minuit (+10 % de revenu à vie) et un titre. Minuit à 0 h, 1 h et 6 h (Paris) : décompte de 10 min, feu d'artifice, revenu x3 et chance x3 pendant 10 min. Paliers à prendre jusqu'à 3 jours après la fin.
- 2026-12-28 (retour du propriétaire sur le spectacle de minuit) : compte à rebours et « Bonne année » géants, en vraies pièces 3D (`NewYearGlyphs`, rien à envoyer sur Roblox), au-dessus du Gouffre, colonne de lumière, fusées tirées du Gouffre et d'autres qui éclatent dans le Grand Hall (`NewYearShow`, `NewYearView`). Le texte à l'écran reste seulement dans les musées, au fond du Gouffre ou avec une fenêtre ouverte.
- 2026-12-28 (demande du propriétaire : « trop de boutons au même endroit ») : un seul bouton « Cadeaux » (`GiftsUI`) pour le cadeau du jour, les cadeaux de jeu et la Route de Minuit, qui ne s'ouvre plus toute seule. Bandeaux d'événement : en grand 7 s, puis une petite ligne ; à minuit, petite ligne tout de suite.
- 2026-12-28 (demande du propriétaire) : film de minuit de 84 s pour tous les joueurs, 20 s après chaque minuit de l'event (la musique du jeu revient entre les deux : on croit que c'est fini, puis surprise). Montage dans `Config/Film`, calé sur les temps forts de la musique ; décors `FilmSets` et `FilmEye` construits chez le joueur 75 s avant ; lecture `NewYearFilm`. Dates montrées : 3 janvier (échange), 10 janvier (Clubs), puis 16 janvier seul après l'œil de serpent (« Il dormait sous vos pieds ») : ne jamais dire que c'est une Aile. Ouverture au noir, pas de flash blanc.
  Tombeaux fermés 10 min avant et jusqu'à la fin du film ; le bonus x3 commence après lui et dure toujours 10 min. Pas de bouton « Passer » (choix du propriétaire : tout le monde le voit) ; « Revoir le film » dans la Route de Minuit. Version allégée au tactile.
  Régler une image dans Studio : `workspace:SetAttribute("FilmTime", secondes)` côté client fige le film.
- 2026-12-29 (choix du propriétaire) : vraie barre d'inventaire de Roblox (`HotbarService`, `HotbarUI`). Case 1 : la pioche ; case 2 : la dynamite, qui ouvre sa fenêtre. La pioche ne sort JAMAIS toute seule ; sans elle en main, on ne creuse pas (contrôle serveur, message `pit.noPickaxe`). La barre reste affichée, sauf derrière une fenêtre, en Fouille, et sur téléphone devant la carte d'achat. Manette : L1 et R1 vont à la barre ; filet sur L2, « Compris ! » sur Y.
- 2026-12-29 (choix du propriétaire) : filtre « Mutation » du Catalogue, en menu déroulant à côté des Ailes (une page à part a été refusée). Sauvegarde : `data.mutations[mutation][relique]`, rempli par `MuseumService.publishCodex` ; aucun bonus de revenu.
- 2026-12-29 : ÉCHANGE DIRECT (prévu pour le 3 janvier, COUPÉ jusque-là : `Settings.Features.trade`). Choix du propriétaire : reliques contre reliques,
  sans pièces (elles contourneraient la taxe et les prix du Marché) ; autant de reliques qu'on veut (30 par côté, plafond technique) ; on l'ouvre en
  s'approchant d'un joueur (touche T), dans le hall et les musées, jamais au bord du Gouffre ni pendant la Nuit des Voleurs. Aucun bouton de plus à l'écran.
  La Réserve s'échange aussi, et sert quand le musée est plein. Donner sans rien recevoir : le bouton prévient.
  Modifié le 2027-01-01 (choix du propriétaire) : 10 min de jeu au lieu de 30 ; les reliques UNIQUES et celles exigées au prochain Rebirth
  s'échangent (la fenêtre prévient pour les exigées) ; toujours refusées : en cours de vol, et payées si Roblox l'interdit à l'un des deux.
  Actu « L'échange est là ! » (`NewsUI`) : une fois par compte, dès que le joueur peut échanger.
- 2026-12-31 (demande du propriétaire) : l'EVENT DU NOUVEL AN se débloque à la fin du film de minuit (Paris), jamais avant : boosts, points, paliers et
  grande soirée (`NewYear.startsAt`). Avant : seulement le compte à rebours (10 min), le spectacle et le film (`NewYearRules.skyOn`).
- 2026-12-31 (statistiques de la pub : 75 arrivés, 46 Gangues trouvées, 23 déposées) : TUTORIEL plus simple. Flèche du Gouffre dès la fin de la carte de
  bienvenue ; une seule consigne à la fois, plus grande, sans message entre deux étapes ; compteur 1/3 à 3/3 ; chevrons plus larges ; gros bouton
  « Aller au musée » pendant l'étape du dépôt seulement ; « Passer » après 20 s de blocage.
- 2026-12-31 (demande du propriétaire, la pub amène surtout des joueurs russes et brésiliens) : jeu traduit en RUSSE et en PORTUGAIS DU BRÉSIL (`Config/LocaleRu`,
  `Config/LocalePt`, écran de chargement compris). Tout nouveau texte s'écrit dans les 4 langues (les tests le vérifient). Russe : police Nunito, car Fredoka One n'a pas
  le cyrillique (`LocaleFont`). Majuscules : `Locale.upper`, jamais `string.upper`. Voir une langue dans Studio : `ReplicatedStorage:SetAttribute("StudioLocale", "ru")` avant Play.
- 2026-12-31 (idées validées par le propriétaire : la moitié des arrivés de la pub partait avant une minute, et personne ne revenait) : RÉTENTION, trois ajouts.
  (1) Départ au bord du Gouffre (`Pit.Start`, `PitRules.startAngle`), pas dans le musée ; la toute première Gangue s'ouvre SUR PLACE, relique Rare au moins, portée
  au-dessus de la tête et exposée en entrant au musée, sans restauration (`gangue.opened`). Remplace la première Gangue Commune.
  (2) Cinq objectifs après le tutoriel (`Config/Goals`, `GoalService`, `GoalUI`) : Gangue de nuit, 3 reliques, pioche, 8 reliques, caisse ; un cadeau à chaque fois.
  2027-01-01 : la Gangue de nuit passe de la 5e à la 1re place (17 tutoriels finis, 1 seule pose). Ignorée, elle est passée à 3 reliques. Vieilles sauvegardes : `GoalRules.sanitize`.
  Un ancien joueur passe sans cadeau ceux qu'il a déjà faits. Pendant ce temps : pas de ligne « Objectif » sous les pièces, pas d'astuce « calme » (`Tutorial.Hints`).
  (3) Gangue de nuit (`Config/Night`, `NightService`, `NightView`) : socle à l'entrée du musée, s'ouvre 10 h après, même hors ligne. Première : Épique ; ensuite
  Rare 70 %, Épique 26 %, Légendaire 4 %. À la pose, un message court (« Elle s'ouvre dans 10 h… »), pas de carte « À demain ! » (sa demande, 2027-01-01). Pas de bouton à l'écran.
- 2026-12-31 (demande du propriétaire : « rien n'explique les boutons », sans rallonger le tutoriel ni charger le téléphone) : BOUTONS PRÉSENTÉS UN PAR UN
  (`Config/Guide`, `GuideRules`, `client/Guide`). Voile sombre, vrai bouton éclairé, une phrase ; toucher le bouton fait son action. Ordre : Sac, Musée, Atelier,
  Outils, Cadeaux, chacun quand il devient utile (Outils attend que toutes les reliques soient restaurées et leurs
  cartes fermées, 60 s au plus). « Plus tard » après 3 s, fermeture seule après 25 s. Une fois par compte ; jamais après un Rebirth ou les 5 objectifs,
  ni pendant la Nuit des Voleurs ou une Fouille. Un débutant ne voit pas un bouton avant qu'il serve ; Amis et Dynamite à l'objectif 4, quêtes à l'objectif 5.
  La fenêtre du cadeau du jour ne s'ouvre plus seule dans la partie du tutoriel. Téléphone : une seule ligne d'ambiance en haut (Nuit des Voleurs > Tombeau >
  Ferveur > événement, `ScreenFlow`). Chevrons vers le socle de la Gangue de nuit pendant le 1er objectif, puis vers le Gouffre pendant le 2e si le joueur n'a rien en cours.
- 2026-12-31 (demande du propriétaire : le bandeau de la Nuit des Voleurs encombrait l'écran) : 5 min avant (au lieu de 10), l'annonce est un panneau
  au-dessus du Gouffre, rien à l'écran. À 1 min, puis au début : message de 6 s, ensuite une pastille avec le temps. Ni la Nuit ni son annonce ne doivent
  tomber entre le grand compte à rebours et la fin du bonus de minuit : garanti par les horaires, vérifié par un test.
- **Ciel des météorites réparé (2026-12-31)** : un joueur qui ARRIVAIT pendant l'événement gardait la coupole fermée (elle se pose après) ; `MeteorView` attend `StyleCView.domePlaced`. Même défaut pour le ciel du Nouvel An, du 1er au 10 janvier. Les nébuleuses en particules ne s'affichaient plus : remplacées par les aurores, communes aux deux ciels. Ciel ouvert : la Nuit des Voleurs n'assombrit plus (musée presque noir sinon).
- **Fondus et event du Nouvel An (2026-12-31, demandes du propriétaire)** : la nuit tombe, PUIS la coupole se dissout en 1,5 s (avant : l'image des reflets se voyait 2 s) ; à la fin, l'inverse. Le « 2027 » s'en va à 0 h 02 min 45, les fusées à 0 h 11 min 45 ; ensuite, jusqu'au 10 janvier, seulement ciel, aurores et neige (fusées au loin réservées aux comptes à rebours). Message « L'event est lancé ! » : une fois par joueur (`tutorial.seen.ny2027`), après le film ; un débutant l'a avec son bouton Cadeaux. Reste à faire : une vraie fin d'event (message).
- **Décor de l'Heure Dorée (2026-12-31, choix du propriétaire)** : `GoldenHourView`. Lumière dorée en fondu, 8 rayons de la coupole au bord du Gouffre, paillettes et pièces qui tombent ; la coupole reste fermée. Ciel ouvert (Nouvel An, jusqu'au 10 janvier) : seulement la pluie d'or.
- **Faire revenir les joueurs (2026-12-31, validé par le propriétaire)** : (1) favoris proposés une seule fois par compte, après la carte d'une relique Rare ou mieux, jamais pendant le tutoriel (`FavoritePrompt`, mesure `FavoriteAsked`) ; (2) notification Roblox « Gangue de nuit prête », programmée dès la pose (`NightNotifier`), demandée juste après la pose. Les 4 textes (EN, FR, RU, PT) sont créés à la main dans le Creator Hub, leurs identifiants dans `Config/Night.notifications` (vide = éteinte). Paquet officiel de Roblox `ServerScriptService.OpenCloud` (asset 16584168800) : dans la place, pas dans le dépôt.

## 2027-01-01 : Clubs (finis, coupés jusqu'au 10 janvier)

- Choix du propriétaire : nom libre et tag de 3 lettres, ouvert ou sur invitation (le chef décide), création à 2 500 pièces, 3 coffres par semaine (300, 1 500, 5 000 blocs ensemble). Il faut avoir cassé 30 blocs soi-même.
- Le nom ne change jamais et passe par le filtre de Roblox. La bannière (couleur, emblème) vient du nom et du tag : rien à choisir, rien à sauvegarder.
- Pas de nouveau bouton : « Amis » devient « Club », et l'invitation des amis Roblox se fait dans la fenêtre.
- Pas encore essayé : deux joueurs (`tools/studio/duo_club_server.luau`) et les vrais DataStores (coupés dans Studio).
