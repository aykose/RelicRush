# Plan : résoudre les inconvénients de la core loop (2026-11-13)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Point de départ : l'analyse de la boucle (neuf inconvénients) et l'audit `AUDIT_BOUCLE_2026-11-10.md`. **Aucune mesure sur de vrais joueurs ni sur téléphone** : les durées viennent de simulations. Légende d'effort : S = quelques heures, M = environ une journée, L = plusieurs jours.

## Résumé
| # | Inconvénient | État | Action |
|---|---|---|---|
| 1 | Vitrines plafonnées à 20 (les Rebirths en donnent 30) | **RÉSOLU** (2026-11-13) | Musées allongés, 30 positions. Reste à mesurer la performance. |
| 2 | Peu de décisions (retour sur investissement presque plat) | Décision requise | Voir ci-dessous |
| 3 | Musée plein très tôt, zone creuse minutes 5 à 15 | Décision requise | « Acheter et remplacer » recommandé |
| 4 | Gain en restant AFK | Accepté (choix de l'utilisateur) | Mesurer avant d'agir |
| 5 | Le vol ne compte qu'à partir de Rare ; risque de frustration | Décision requise | Mesurer, puis une prime de capture |
| 6 | Peu de contenu (2 Ailes, ~31 h jusqu'au Rebirth 20) | Feuille de route | Voir ci-dessous |
| 7 | Avantage au départ du tapis | Décision requise | Tapis sans point de départ fixe |
| 8 | Friction de déplacement (musée loin du tapis) | Décision requise | Vente depuis un panneau |
| 9 | Monétisation pas branchée, pas d'événements de serveur | Partiellement fait | Guide fait ; événements à décider |

## 1. Vitrines : résolu
`MuseumLayout.capacity` valait 20 (sol plein) alors que `Settings.Museum.maxSlots` = 30. Chaque musée est maintenant allongé de 16 studs vers le fond et compte 30 positions (voir `DECISIONS.md`, « Musées allongés »). Testé en Play : 30 vitrines construites et garnies, aucun chevauchement. **Reste** : 30 reliques de 8 studs par joueur, à mesurer sur un téléphone de bas de gamme (images par seconde, mémoire).

## 2. Peu de décisions
Le retour sur investissement varie de 125 s (Commune) à 400 s (Secrète) : acheter ce qu'on peut payer est presque toujours bon.
- **A. Améliorations payées en pièces** (déjà au brief : lasers, caméras, chien, pièges « améliorables avec des pièces ») : un puits de pièces et un vrai choix (revenu ou défense). *Effort L.*
- **B. Fusion** : 3 reliques de même rareté donnent un tirage de rareté supérieure. Un puits pour les Communes, mais risque d'inflation et d'interaction avec les reliques exigées. *Effort M.*
- **C. Bonus de voisinage en vitrine** (les pièces d'un même set côte à côte rapportent plus) : décision de placement. *Effort M.*
- **Recommandation : A d'abord** (déjà prévu), puis B si la bêta montre un manque de choix.

## 3. Musée plein / zone creuse (minutes 5 à 15)
- **A. « Acheter et remplacer »** : quand le musée est plein et qu'une relique du tapis est meilleure que la plus faible, un bouton propose l'échange en une action (le serveur choisit la plus faible par revenu, vend à 50 %, pose la nouvelle). Pas de course perdue entre vendre et acheter. *Effort M.*
- **B. Départ à 8 vitrines** au lieu de 6 : repousse le problème. Change le rythme du Rebirth 1 (à remesurer). *Effort S.*
- **C. Vente depuis l'écran** (voir 8).
- **Recommandation : A**, avec une confirmation et une option « jamais remplacer une relique exigée ou à mutation ».

## 4. Gain en restant AFK
Choix assumé : les quêtes de revenu et de temps de jeu valident même immobile. À faire : **mesurer** la part de joueurs immobiles en bêta. Si c'est trop, un plafond doux (revenu réduit après 10 min sans action) sans toucher aux quêtes.

## 5. Vol
Le vol n'a d'intérêt qu'à partir de Rare (minutes 15 à 20) ; une relique volée frustre un public tout âge. Garde-fous déjà là : 3 vols par 10 min, protection de 3 min après un vol, aucun vol sur un joueur de moins de 10 min de jeu, matchmaking par niveau.
- **Mesurer d'abord** : taux de vols par heure, nombre de relique récupérées.
- **Prime de capture** : quand la victime étourdit le voleur, elle reçoit quelques minutes de revenu (le défenseur gagne quelque chose). *Effort S, à passer par le conseil.*
- **Option « serveur paisible »** (sans vol), moins de revenu : pour un public plus jeune. *Effort L, abonnement serveur privé du brief.*

## 6. Contenu (feuille de route)
Ordre proposé : **événements de serveur** (S/M, voir 9), **Aile 3 « Préhistoire »** (déjà listée, désactivée, Rebirth 20 : L, de la 3D et ~24 reliques), **Fouilles coop** (MAJ 2), **échange** (MAJ 3, après `PolicyService`), **guildes**. Rappel : l'audit estime ~31 h jusqu'au Rebirth 20.

## 7. Avantage au départ du tapis
Les joueurs s'agglutinent au point de départ pour avoir le premier choix.
- **A. Tapis sans point de départ fixe** : chaque relique apparaît à un angle tiré au hasard et fait un tour complet (anneau fermé à 360°). Plus d'endroit gagnant. *Effort M (formule de position partagée, anneau à reconstruire, balises).*
- **B. Fenêtre de priorité** de 1,5 s pour les joueurs au plus faible revenu. *Effort M, risque de sentiment d'injustice.*
- **Recommandation : A.**

## 8. Friction de déplacement
Les musées sont à environ 150 studs du tapis (agrandis). Vendre ou déplacer demande de maintenir une touche sur le socle.
- **Panneau « Mes reliques »** (dans le Catalogue ou à part) : liste des vitrines et coffres, vendre ou déplacer en maintenant le bouton, depuis n'importe où. Le serveur valide déjà tout (relique cherchée dans la sauvegarde, jamais dans un argument client). *Effort M.* Ouvre aussi la voie à A de la section 3.

## 9. Monétisation et événements
- **Fait** : `docs/GUIDE_PASSES_ET_PRODUITS.md` (6 passes, Pass de Saison, 3 packs, 2 potions, textes, prix, où coller les identifiants). Il manque seulement les identifiants Roblox.
- **Prévus au brief, absents** : Fouilles Plus (349), Alarme instantanée (25), Tickets x5 (99), caisses payantes (contrôle `PolicyService` obligatoire), abonnement, serveur privé, cosmétiques. Chacun est un nouvel achat Robux : conseil avant.
- **Événements de serveur** (toutes les 30 min dans le brief) : **Heure Dorée** (revenu x2, 5 min), **Pluie de météorites** (chance x2, 5 min), **Cambriolage général** (vols sans protection : seulement après avoir mesuré le vol, voir 5). *Effort M pour les deux premiers (bandeau d'annonce, minuteur serveur, multiplicateurs déjà prévus dans `Boosts`).*

## Ordre recommandé
1. Mesure en bêta (chrono du Rebirth 1, vol, performance de 30 vitrines).
2. Acheter et remplacer + panneau « Mes reliques » (3 et 8).
3. Tapis sans point de départ (7).
4. Événements Heure Dorée et météorites (9).
5. Améliorations en pièces (2).
