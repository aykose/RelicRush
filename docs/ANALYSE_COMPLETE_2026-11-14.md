# Analyse complète : boucle de jeu, rétention J1, satisfaction, monétisation (2026-11-14)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Lecture du code et des configs au 2026-11-14 (commit `1e80f84`), des audits du 2026-11-10 et du plan du 2026-11-13. **Aucune mesure sur de vrais joueurs ni sur téléphone** : tous les chiffres sont des estimations de simulation ou mes hypothèses, signalées comme telles. Les ordres de grandeur du secteur Roblox viennent de mes connaissances, non vérifiées par une recherche.

---

## 1. Core loop

### Les cinq boucles
| Échelle | Boucle | État |
|---|---|---|
| 6 s | Une relique apparaît sur le tapis, on la prend avant les autres | Solide, lisible. Pas de retour au moment de l'achat (voir §3). |
| 1-5 min | Acheter, poser, voir le revenu monter | Bonne les 5 premières minutes, puis le musée est plein (6 vitrines). |
| 10-40 min | Atteindre le seuil du Rebirth 1 (700 000) en gardant la relique exigée | Longue zone sans événement visible. |
| Journée | Récompense de connexion, 3 quêtes, Fouilles gratuites, événements de serveur | Présent depuis le 2026-11-13. |
| Semaines | Rebirths, Codex, Ailes, Pass de Saison | Contenu pour ~31 h (R20), puis rien (Aile 3 non faite). |

### Ce qui fonctionne
- Le principe se comprend en une phrase (acheter, poser, gagner des pièces) et ne demande aucune compétence : bon pour le public tout âge.
- Le serveur décide de tout : pas de triche d'économie à craindre.
- Le gain passif et hors ligne, la collection et la rareté sont le modèle commun des jeux du top (voir `ANALYSE_TOP_JEUX_2026-11-10.md`).
- Trois sources de variété déjà là : vol, Fouilles, événements. Les Fouilles sont un vrai contenu de session.

### Inconvénients, état au 2026-11-14
| # | Inconvénient | État |
|---|---|---|
| 1 | Vitrines plafonnées à 20 | Résolu (30). Performance non mesurée. |
| 2 | Peu de décisions : retour sur investissement presque plat (125 à 400 s) | **Ouvert**. |
| 3 | Musée plein très tôt (min 3-5) | **Traité** aujourd'hui (acheter et remplacer, choix manuel). Reste le panneau « Mes reliques » complet. |
| 4 | Gain en restant AFK | Accepté, à mesurer. |
| 5 | Le vol ne compte qu'à partir de Rare | **Ouvert** (mesure, puis prime de capture). |
| 6 | Peu de contenu après le R20 | **Ouvert** (Aile 3). |
| 7 | Avantage au départ du tapis | **Ouvert**. |
| 8 | Friction de déplacement (musée à ~150 studs) | **Ouvert**. |
| 9 | Monétisation et événements | Branchés ; reste le test d'un vrai achat. |

### Nouveaux constats de cette analyse
1. **Durée réelle du chapitre 1 probablement trop courte ou dictée par le hasard.** Simulation : R2 à R10 en 10-25 min chacun pour les pièces, contre 10,3 h visées ; le vrai rythme vient de la chance sur les reliques exigées. Risque des deux côtés : trop rapide (le contenu s'épuise) ou bloqué par le hasard (frustration). À mesurer avant tout réglage.
2. **Le revenu hors ligne est faible au début** : 0,5 h au R0 (+0,15 h par Rebirth). Un joueur qui revient le lendemain récupère au plus 30 minutes de revenu, soit peu de chose face au sentiment de « mon musée a travaillé pour moi ». C'est le crochet de retour le plus naturel du genre et il est bridé au moment où il compterait le plus (J1 à J3).
3. **Pas de second axe de progression** entre deux Rebirths (vitesse, zones, améliorations). Les jeux du top en ont un.
4. **Le Rebirth 1 reste peu spectaculaire** : +8 %, +2 vitrines, un titre texte, et une remise à zéro des pièces. C'est le premier grand tournant du jeu.
5. **Le tutoriel est maintenant plus court (7 étapes) mais plus long en temps** : la Faille d'entraînement ajoute un vrai combat (estimation 3 à 5 minutes) avant la fin du tutoriel. Bonne idée pour montrer le contenu phare, mais c'est du temps où le revenu passif n'a pas encore été « senti ».

---

## 2. Rétention du jour 1 (D1)

### Parcours d'un nouveau joueur (estimation)
| Minute | Ce qu'il vit | Risque d'abandon |
|---|---|---|
| 0-1 | Carte de bienvenue, relique offerte déjà posée, 500 pièces | Faible |
| 1-3 | Premier achat sur le tapis, premier revenu visible | **Moyen** : doit comprendre la distance, la zone d'achat, le bouton |
| 3-5 | Vol d'entraînement (+500 pièces, relique du socle livrée au musée) | Faible à moyen |
| 5-8 | Musée plein (6 vitrines) : « acheter et remplacer » ou vendre | **Élevé** : première friction |
| 8-13 | Faille d'entraînement | Moyen : le combat est nouveau pour un joueur « tycoon » |
| 13 | Récompense du jour s'ouvre, fin du tutoriel | Bon moment pour un cadeau |
| 15-30 | Zone creuse : revenu 20 à 200/s, la plupart des reliques inabordables | **Élevé** |
| 33-45 | Rebirth 1 | Seuls ceux qui restent jusque-là le voient |

### Ce qui pousse à revenir demain (présent)
- **Jour 2 de la connexion = 1 caisse + 1 ticket** : le meilleur crochet du jeu, et il est visible dès le premier jour (bouton cadeau et fenêtre).
- 3 quêtes quotidiennes avec un ticket bonus.
- Revenu hors ligne (bridé à 30 min, voir plus haut).
- Une Faille gratuite par jour, événements de serveur (toutes les 30 min), Pass de Saison (XP).

### Ce qui manque pour D1
- **Aucune promesse de demain annoncée en fin de session** (« reviens demain pour une caisse » est seulement dans la fenêtre du jour 2, que le joueur ne voit qu'à son retour).
- **Aucune demande d'abonnement aux notifications ou de « favori »** de la part du jeu (levier Roblox classique).
- **Pas d'objectif court visible en permanence** pendant la zone creuse (min 15-30) : la barre « il manque X » existe, mais pas de « prochain objectif : ta première Rare dans ~4 min ».
- **Pas de lien social immédiat** : le bonus d'amis existe, mais rien n'invite un ami.

### Estimation (hypothèse, à mesurer)
- Ordre de grandeur du secteur (connaissances) : une D1 moyenne sur Roblox autour de 15 à 25 %, un bon jeu au-dessus de 30 %.
- Estimation pour Relic Rush **dans son état actuel** : **15 à 22 %**. Raisons : base solide (principe clair, cadeau de J2), mais première friction forte (musée plein) et zone creuse avant le Rebirth 1.
- Estimation **après les correctifs de la section 6** (retour d'achat, objectifs courts, hors ligne J1, annonce du lendemain) : **22 à 32 %**.
- À mesurer en bêta : part des joueurs qui finissent le tutoriel, qui atteignent le Rebirth 1, qui ouvrent la récompense du jour 2.

---

## 3. Satisfaction (ce qui rend le joueur content)

### Inventaire des moments de joie
Note = intensité estimée du ressenti actuel, de 1 à 5. « Retour » = ce que le jeu montre ou fait entendre.

| Moment | Retour actuel | Note | Ce qui manque |
|---|---|---|---|
| Acheter une relique du tapis | La relique disparaît du tapis. **Aucun message, son ni effet pour l'acheteur** (le code n'envoie qu'un signal aux autres clients) | **1-2** | Le moment central du jeu est silencieux. Son d'achat, relique qui vole vers la vitrine, « +X/s » flottant. |
| Premier revenu / pièces qui montent | Compteur et « +6/s » | 2 | Petits « +pièces » qui s'envolent de la vitrine. |
| Relique rare ou mutée obtenue | Libellé de rareté, couleur ; annonce serveur pour Divine et Secrète seulement | 2-3 | Effet et son croissants selon la rareté, message au joueur : « Mutation Arc-en-ciel ! x10 ». |
| Ouverture de caisse | Roulette et écran de résultat | **4** | Bon moment. Vérifier le son. |
| Récompense du jour | Fenêtre colorée, jours 2 et 7 mis en valeur, reflet | 3-4 | Son, et un petit défilé à la réclamation. |
| Quête terminée | Message « Récompense de quête réclamée » | 2-3 | Pastille déjà là ; ajouter son et effet. |
| Retour après absence | Écran « Bon retour » au-delà de 1 000 pièces | 3 | Plafond bas au début ; pas de « compte à rebours » avant le retour. |
| Vol réussi / voleur attrapé | Messages « Tu l'as ! », « Voleur attrapé ! » | 3 | Son et effet ; c'est un moment d'émotion fort pour les deux joueurs. |
| Victoire en Fouilles | Écran de fin, caisse | 3-4 | Correct. |
| **Rebirth** | **Un message** « Rebirth terminé ! Ton revenu est boosté pour toujours » | **2** | C'est le plus grand tournant du jeu et il n'a pas de mise en scène : pas de son, pas d'écran de célébration, pas de récapitulatif (« +8 %, +2 vitrines, ton titre »). |
| Compléter un set du Codex (+5 %) | Le bonus apparaît dans le Catalogue | 2 | Aucune notification quand il tombe. |
| Fin du tutoriel | Message « Bien joué » après chaque étape | 3 | Bon rythme ; la fin pourrait marquer plus (cadeau). |

**Constat principal : le jeu a un seul son (`click`).** Il n'existe aucun son d'achat, de récompense, de rareté, de Rebirth ou de victoire. Pour un public qui joue au téléphone, souvent avec le son coupé, les effets visuels comptent encore plus ; mais ceux-ci aussi sont absents au moment le plus important, l'achat.

### Moments de frustration (à réduire)
| Moment | Pourquoi | Gravité |
|---|---|---|
| Musée plein | Plus rien à faire de l'argent au bout de 5 min ; corrigé en partie | Haute (en partie traitée) |
| Se faire voler | Perte nette, public tout âge ; garde-fous déjà en place | Moyenne |
| « Trop loin » à cause du lag | Message d'erreur trompeur (M6 de l'audit) | Moyenne |
| Reliques exigées au hasard (R18-R20 : 8 à 23 h d'attente moyenne) | Découragement tardif | Haute à long terme |
| Zone creuse min 15-30 | Peu de choix, tapis presque inabordable | Haute |
| Une relique mutée invendable | Une vitrine bloquée jusqu'au Rebirth | Faible |
| Perdre un combat de Faille | Aucune récompense en défaite | Faible |

### Messages de félicitation : ce qui existe et ce qui manque
- Existent : fin de chaque étape du tutoriel, vol réussi, relique livrée, quête, jour, victoire.
- Manquent : **achat réussi**, **mutation obtenue**, **premier de chaque rareté** (une fois par compte, « Première Légendaire ! »), **palier de revenu** (« 100 pièces/s ! »), **set du Codex complété**, **Rebirth** (écran dédié), **série de jours consécutifs**, **nouvelle meilleure relique du musée**.
- Règle de dosage : un message court pour les petits gains (toast), un écran pour les rares (Rebirth, première Divine, set complet).

---

## 4. Monétisation

### Ce qui est en place (prix lus chez Roblox)
Passes : Revenu x2 (499), Vitrines +6 (299), Hors ligne 8 h (349), VIP x1,5 (799), Vitesse +20 % (149), Coffres +3 (249), Pass de Saison premium (399). Produits : packs de pièces S/M/L (99/249/699), potions de chance 15 min et 1 h (99/249). Plafond de pack à 25 % du seuil du Rebirth. Jamais d'immunité au vol, aucune caisse payante.

### Points forts
- Aucune vente d'immunité, pas de loterie payante : propre vis-à-vis du public jeune et des règles de la plateforme.
- Potions de chance partagées par tout le serveur (effet social, pas d'avantage individuel).
- Prix régionaux gérés par Roblox (à activer sur les 7 passes).

### Problèmes
1. **Les passes de revenu valent plus que 20 Rebirths** : x2 (499) et VIP x1,5 (799) donnent x3 tout de suite, contre x2,6 au R20 par les Rebirths. Risque de perception « payer pour gagner » et de dévalorisation de la progression. Mais c'est aussi ce qui se vend le mieux : arbitrage à faire, pas à fuir.
2. **Le pass Vitrines +6 perd sa valeur au R9-R12** (plafond de 30). Il se vend bien au début puis devient un regret d'achat.
3. **Le pass Vitesse +20 % donne un avantage sur le tapis disputé** (le joueur est déjà 2,2 fois plus rapide que le tapis). Contraire à l'esprit des potions de serveur.
4. **Aucun achat d'entrée de gamme avant le jour 3** : le plus petit achat est à 99 R$. Rien de moins de 50 R$, pas d'offre de départ (« pack débutant »).
5. **Aucune offre limitée dans le temps** (boutique tournante, pack saisonnier, bonus de premier achat), alors qu'elles sont le levier habituel de conversion.
6. **Absents du brief** : Fouilles Plus (349), Alarme instantanée (25, max 3/h), Tickets x5 (99), caisses payantes (99-299, chances affichées, `PolicyService` obligatoire), abonnement Conservateur Plus (449/mois), serveur privé, cosmétiques et boutique tournante. Chacun est un nouvel achat : /conseil avant.
7. **Écarts avec le brief** : potions à 99/249 au lieu de 49/149, VIP à x1,5 au lieu de x1,25.
8. **Le créateur possède tous les passes** : les tests d'équilibrage et d'achat doivent se faire avec un compte secondaire.
9. **Le Pass de Saison** : un joueur très actif finit en ~36 jours, un occasionnel (~1 000 XP/jour) ne finit pas les 56 jours. À décider : est-ce voulu ?

### Estimation (hypothèse, à mesurer)
- Ordres de grandeur du secteur (connaissances) : 1 à 3 % de payeurs parmi les joueurs actifs, achat moyen de 3 à 8 $ par payeur.
- Avec l'offre actuelle, je m'attends au bas de la fourchette, car **l'achat est décidé quand le joueur est bloqué ou impatient** (musée plein, zone creuse) et que le jeu ne le propose pas à ces moments-là : la boutique est un écran, pas une réponse à un besoin.
- Leviers les plus probables, par ordre d'impact attendu : (1) pack de pièces et potion proposés **au moment de la frustration** (musée plein, relique abordable manquée de peu) ; (2) offre de départ unique à bas prix ; (3) caisses payantes avec chances affichées ; (4) offres saisonnières.

---

## 5. Cohérence entre les quatre domaines

| Lien | Constat |
|---|---|
| Satisfaction ↔ monétisation | L'achat Robux est lui aussi silencieux (« Merci pour ton achat » seulement). Un achat doit être un des plus beaux moments du jeu. |
| Boucle ↔ rétention | La zone creuse min 15-30 est à la fois le plus gros risque de D1 et le meilleur moment pour proposer un objectif ou un achat. |
| Rétention ↔ monétisation | Le jour 2 (caisse + ticket) est le meilleur crochet : une offre « bonus du jour 2 » ou l'ouverture de la caisse en grand rentabiliserait le retour. |
| Boucle ↔ satisfaction | Le seul vrai « wow » (caisse) est secondaire dans la boucle ; le moment principal (acheter) est le moins célébré. |

---

## 6. Priorités proposées
Effort : S = quelques heures, M = environ une journée, L = plusieurs jours. « /conseil » = décision structurante, à passer par le conseil.

| # | Action | Effet visé | Effort | Décision |
|---|---|---|---|---|
| 1 | **Retour au moment de l'achat** : son, relique qui vole vers la vitrine, « +X/s » flottant, message pour les reliques mutées et rares | Satisfaction, D1 | M | Non (correctif d'interface) |
| 2 | **Sons du jeu** : achat, rareté, récompense, quête, Rebirth, victoire (une dizaine de sons, volumes dans `Config/Sounds`) | Satisfaction | M | Non |
| 3 | **Écran de célébration du Rebirth** avec récapitulatif | Rétention, satisfaction | M | /conseil (récompense du R1) |
| 4 | **Messages de « premières fois »** (première Rare, Épique…, première mutation, set du Codex, palier de revenu) | Satisfaction, objectifs courts | M | Non |
| 5 | **Objectif court permanent** (« prochaine relique abordable », « première Rare dans ~X min ») | Zone creuse, D1 | M | Non |
| 6 | **Hors ligne plus généreux les premiers jours** (ex. 2 h dès le R0, ou bonus de premier retour) | D1 à D3 | S | /conseil (économie) |
| 7 | **Annonce du lendemain** en fin de première session (« Reviens demain : une caisse t'attend ») + invitation à suivre le jeu | D1 | S | Non |
| 8 | **Offres au moment de la frustration** (musée plein, relique manquée de peu) et **offre de départ unique** à bas prix | Monétisation | M | /conseil (nouvel achat) |
| 9 | **Panneau « Mes reliques »** (vendre ou déplacer sans marcher) | Friction, #8 | M | Déjà décidé en partie |
| 10 | **Mesurer** (voir §7) avant de toucher aux seuils de Rebirth | Tout | S | Non |
| 11 | Tapis sans point de départ fixe, améliorations payées en pièces | Équité, décisions | L | /conseil |
| 12 | Quêtes de fin de parcours pour les reliques exigées R18-R20 | Long terme | M | /conseil |
| 13 | Pass Vitesse hors tapis, Pass Vitrines durable | Équité, valeur des passes | S à M | /conseil |

Ordre conseillé : **1, 2, 7, 4, 5** (tout est local, peu risqué, gros effet sur le ressenti), puis **3, 6, 8** (décisions), puis les gros chantiers.

---

## 7. À mesurer en bêta (avant d'ajuster des chiffres)
- Part de joueurs qui terminent le tutoriel, y compris la Faille d'entraînement ; durée médiane.
- Part qui atteint le musée plein, et durée avant qu'ils quittent ensuite.
- Temps réel du Rebirth 1, 2 et 3 ; part des joueurs qui atteignent le R1 dans la première session.
- Retour au jour 2 (ouvrent-ils la caisse du jour 2 ?), jour 7.
- Vols par heure, reliques récupérées, plaintes.
- Images par seconde et mémoire avec 30 vitrines sur téléphone bas de gamme.
- Conversion : part de payeurs, premier achat (quand, quoi), effet des offres au moment de la frustration.
- Comportement AFK : part des joueurs immobiles.

Ces mesures demandent un petit système de statistiques côté serveur (événements anonymes, sans donnée personnelle) : à décider.
