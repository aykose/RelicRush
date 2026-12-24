# Retours de jeu du 2026-12-22 : récapitulatif et plan d'attaque

> **État au 2026-12-24** : phases 1 à 7 faites (Réserve, choix de l'Aile, guichet des caisses, Marché, musée qui grandit). Aussi faits : codes cadeaux, dynamite achetable, Aile Secrète. Les mentions « DÉCIDÉ » ci-dessous datent du 2026-12-22. Reste : Aile Musique, protection contre l'AFK.

Source : le fichier « gros bonus quand tu complete a 100%.txt » (24 points) et une capture d'écran (8 points) du propriétaire,
avec ses réponses dans la conversation du 2026-12-22. Légende : FAIT, DÉCIDÉ (à construire), À PRÉCISER (question ouverte), PLUS TARD.

## 1. Récapitulatif point par point

| # | Retour | Sa réponse / décision | État |
| --- | --- | --- | --- |
| 1 | Gros bonus quand on complète une Aile à 100 % | à définir (quoi, combien) | PLUS TARD |
| 2 | Utilisation des pièces | « c'est bon » | rien à faire |
| 3 | Musée / Rebirth / base | le musée commence à 1 étage et grandit (murs ET toit) avec les étages | DÉCIDÉ (phase 7) |
| 4 | Bug téléphone au hub | un ami sur mobile : marcher sur les guichets ne faisait rien | FAIT (b563712) |
| 5 | Vider son sac | supprimer ; les Gangues restent dans le sac, bouton « tout raffiner » | DÉCIDÉ (phase 2) |
| 6 | Gérer le musée plein | Réserve | DÉCIDÉ (phase 2) |
| 7 | Quand se révèle la relique d'une Gangue | à la trouvaille on ne voit que la TAILLE (petite = Commune/Peu commune, moyenne = Rare/Épique, grande = Légendaire/Mythique, énorme = Divine/Secrète) ; rareté et relique révélées à la fin du raffinage | répondu |
| 8 | Vendre : tout doit être vendable | vendre ET remplacer n'importe quelle relique, toute rareté et mutation | remplacer FAIT ; vente déjà ouverte, à revérifier |
| 9 | Aura pour les reliques mutées | oui | DÉCIDÉ (phase 1) |
| 10 | % de chance des mutations | 5 % / 2 % / 0,5 % / 0,1 % (x2 / x3 / x6 / x10), par Aile | répondu |
| 11 | Comment acheter des caisses | 7e guichet « Caisses » au hub ; prix un peu plus bas | prix FAIT (100 Fragments) ; guichet DÉCIDÉ (phase 5) |
| 12 | Boutons du filet mal placés | à replacer | DÉCIDÉ (phase 1) |
| 13 | Bouton « quitter la Fouille » mal expliqué | à rendre clair | DÉCIDÉ (phase 1) |
| 14 | Baisser le prix des caisses | « oui un peu » : 120 -> 100 Fragments | FAIT |
| 15 | Cibler une Aile | sélecteur PERSONNEL de l'Aile du butin du Gouffre, 1 changement par heure | DÉCIDÉ (phase 4) |
| 16 | Vendre une relique en réserve | oui (Réserve) | DÉCIDÉ (phase 2) |
| 17 | Réserve illimitée de Gangues/reliques + Bazar | voir phase 2 (vision complète) | DÉCIDÉ (phase 2) |
| 18 | Bug Noyau : on traverse le bloc du haut | casque invisible dans le Gouffre | FAIT (2125c74) |
| 19 | Pas d'auto-clicker | le serveur limite déjà la cadence ; reste l'AFK | À PRÉCISER (phase 8) |
| 20 | Bouton Maison un peu plus haut | oui | DÉCIDÉ (phase 1) |
| 21 | Portail 3x3 | la porte du Tombeau fait 3 x 3 blocs (12 studs), comme le puits | FAIT |
| 22 | Objectif « Rebirth dispo » alors qu'il manque une relique | bug | DÉCIDÉ (phase 1) |
| 23 | Moins de coups pour un bloc du Noyau | 45 coups (au lieu de 60) | FAIT (Tombeau vers 20 à 24 min) |
| 24 | Téléphone : bouger la caméra casse un bloc | bug | DÉCIDÉ (phase 1) |
| 25 | Coffre : pas de délai entre deux déplacements de reliques | ajouter un délai | DÉCIDÉ (phase 1) |
| 26 | Musée et reliques trop lumineux | baisser | DÉCIDÉ (phase 1) |
| C1 | Objet Commun rare (shiny, ou dur à trouver) | idée | PLUS TARD |
| C2 | « Ne pas se faire out » | son ami expulsé après quelques minutes AFK : le jeu n'expulse jamais ; Roblox (20 min) ou téléphone en veille | ABANDONNÉ (choix du propriétaire) |
| C3 | Afficher les petites Gangues | voir le contenu du sac : combien de petites, moyennes, grandes, énormes Gangues | DÉCIDÉ (phase 1) |
| C4 | Dynamite achetable | idée | PLUS TARD |
| C5 | Aile Musique | idée de nouvelle Aile | PLUS TARD |
| C6 | Remplacer une relique exposée par n'importe laquelle | = point 8 et échange musée <-> Réserve | FAIT en partie ; reste phase 2 |
| C7 | Acheter les reliques du tapis et les mettre en Réserve | = achat musée plein : remplacer OU Réserve | DÉCIDÉ (phase 2) |
| C8 | Codes promo | codes limités (Discord, concours) : docs/CODES.md | FAIT |

Autres décisions du jour : Bazar gardé entre 50 % et 300 % de la valeur ; l'Atelier garde sa file d'attente ; la Réserve compte pour le
Codex mais pas pour les reliques exigées au Rebirth ; le Rebirth s'applique aussi à la Réserve ; reliques gardées au Rebirth : R1 à R4
Épique et plus, R5 et après Légendaire et plus ; remise à zéro de tous les profils (PlayerData_v3, c1cf7b2, à publier).

## 2. Plan d'attaque

Chaque phase finit par : tests Lune (+ nouveaux tests), check.sh, Play (bureau + simulateur iPhone 16 Pro pour toute UI, skill
relicrush-ui), DECISIONS.md, note du vault, puis un commit à valider.

### Phase 0 : déjà fait
Hub sur téléphone, Noyau à 45 coups, caisse à 100 Fragments, remplacer toute relique, traversée du Noyau, remise à zéro des profils.

### Phase 1 : bugs et petits réglages (une session)
1. Téléphone : bouger la caméra ne doit plus taper un bloc (PitView : un glissement du doigt n'est pas un coup ; seul un appui sans
   déplacement, ou maintenu sur place, creuse).
2. Objectif « Rebirth dispo » : n'afficher « dispo » que si les pièces ET les reliques exigées sont là (même règle que RebirthRules.evaluate).
3. Coffre : un délai court entre deux déplacements de reliques (serveur VaultService + bouton grisé côté client).
4. Interface : bouton Maison plus haut, boutons du filet replacés, bouton « Quitter la Fouille » avec un texte clair et une confirmation.
5. Lumière : musée et reliques moins lumineux (réglages d'éclairage du musée et des vitrines).
6. Aura des reliques mutées : un effet discret à la couleur de la mutation (déjà dans Config/Mutations).
7. Contenu du sac : toucher « Sac 3/5 » ouvre le détail par taille de Gangue (petites, moyennes, grandes, énormes), avec leur icône.
   Seule la taille est montrée (la rareté reste secrète jusqu'au raffinage, PitData.publicView).

### Phase 2 : la Réserve (le gros morceau, en 4 étapes commitées une par une)
Vision du propriétaire : Gangues gardées dans le sac, bouton « tout raffiner » qui les met dans la file de l'Atelier ; une relique raffinée
va au musée, ou dans la Réserve si le musée est plein ; Réserve sans limite pratique, sans revenu, jamais volable ; à tout moment,
échanger une relique du musée et une de la Réserve, toute rareté et mutation ; acheter (tapis ou Bazar) musée plein = « remplacer » ou
« mettre en Réserve » ; vendre depuis la Réserve ; mettre en vente au Bazar depuis la Réserve.
- 2a. Données et serveur : une Réserve unique dans la sauvegarde (on y fusionne la petite réserve actuelle des caisses), avec une limite
  technique large (taille de la sauvegarde) ; règles pures dans un module partagé (ReserveRules) + tests Lune ; actions serveur : exposer
  (échange avec une vitrine), vendre, mettre au Bazar ; chaque action sans yield, rien ne se perd ni ne se duplique.
- 2b. Entrées dans la Réserve : relique raffinée musée plein, achat sur le tapis musée plein (« mettre en Réserve »), achat au Bazar,
  caisses, Fouilles. Le sac : suppression du dépôt « vider son sac », bouton « tout raffiner ».
- 2c. Règles liées : Codex (compte la Réserve), Rebirth (reset de la Réserve avec la même règle que le musée, phase 3), vol (jamais).
- 2d. Interface : fenêtre « Réserve » (grille, tri par rareté, actions Exposer / Vendre / Bazar), choix « remplacer ou Réserve » à l'achat,
  iPhone compris.

### Phase 3 : Rebirth par paliers
Settings.Rebirth : table « à partir de tel niveau, on garde telle rareté » (R1 à R4 : Épique+, R5 et après : Légendaire+) ; RebirthRules,
écran du Rebirth (ce qui sera gardé), Réserve comprise ; tests.

### Phase 4 : sélecteur d'Aile du Gouffre
Choix personnel parmi les Ailes débloquées (par défaut : la meilleure), sauvegardé, 1 changement par heure (contrôlé par le serveur) ;
le butin, les prix et les reliques du joueur suivent ce choix ; le décor du Gouffre reste celui du serveur. Petit panneau dans l'UI du Gouffre.

### Phase 5 : 7e guichet « Caisses »
Construire le guichet dans le modèle MenuHub (Studio, même style que les 6 autres), entrée dans PlatesView qui ouvre la Boutique sur
l'onglet Caisses.

### Phase 6 : Bazar
Il est écrit mais désactivé (Settings.Features.market = false) : brancher la Réserve, tester à deux joueurs (Studio, serveur local à 2),
puis l'activer.

### Phase 7 : musée qui grandit
Le bâtiment commence à 1 étage ; murs et toit montent à chaque étage débloqué (MuseumService construit déjà les dalles et escaliers).
Travail de construction dans Studio + serveur.

### Phase 8 : à préciser ou plus tard
Bonus 100 % d'une Aile, objet Commun rare (shiny), dynamite achetable, Aile Musique, codes promo, anti-AFK / auto-clicker, petites
portail 3x3, expulsion de l'ami (message exact).
