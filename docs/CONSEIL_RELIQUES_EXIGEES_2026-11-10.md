# Conseil : reliques exigées en fin de parcours (2026-11-10)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

**Décision** : aux Rebirth 18, 19 et 20, la relique PRÉCISE exigée (Divine `egypt_eye_ra`, Divine `egypt_feather_maat`, Secrète `egypt_book_thoth`) met ~8 h / ~8 h / ~23 h à tomber sur le tapis disputé (35 % attrapées), pour des niveaux visés à ~2,3-2,5 h. Les caisses (pitié ciblée 40, 12 caisses garanties/jour) ne rattrapent qu'en jours. Rien n'est décidé, rien n'est codé : en attente du choix de l'utilisateur.

**Options** : A) pitié ciblée plus rapide et/ou plafond de caisses plus haut ; B) baisser l'exigence (Divine/Secrète exacte -> « une Divine ou mieux » via `rarities`) ; C) rendre ces reliques achetables (Fragments, boutique tournante, échange MAJ 3) ; D) ne rien changer et allonger les durées visées.

Remarque : les cinq avis ont raisonné sur l'énoncé de la décision sans relire les fichiers.

| Avis | A pitié/plafond | B « Divine ou mieux » | C achetable | D statu quo |
|---|---|---|---|---|
| Optimiste | 3e | **1er** (avec A, pitié ~20) | 2e | 4e |
| Pessimiste | 2e (pitié seule, sans toucher au plafond) | **1er** (avec garde-fou : Aile courante) | 3e (après l'échange) | 4e |
| Pragmatique | 2e | **1er** pour R18-R19, R20 garde sa Secrète précise, pitié ~25 | 4e | 3e |
| Performance | 4e (plus de Fouilles = plus de combats) | **1er** | 2e | 3e |
| Rentabilité | **1er** (pitié visible ~15-20 caisses, avec C-Fragments en dernier recours) | 3e (dévalue les Divines et les potions) | 2e | 4e |

Points de risque relevés :
- le plafond de 12 caisses/jour est un frein anti-grind et d'usure (tout public) : le monter est risqué ;
- C n'a pas de sens avant l'échange (MAJ 3, `IsPaidItemTradingAllowed`) ; jamais de Fragments contre Robux ;
- D n'arrange rien : c'est la queue de la distribution (la variance) qui fait fuir, pas la moyenne ;
- `rarities` n'est pas lié à une Aile : une Divine Classique contournerait le chapitre Égypte (garde-fou à prévoir) ;
- sauvegarder le compteur de pitié (déjà dans `data.loot.pity`) et simuler le 95e / 99e percentile avant de livrer.

**Recommandation** : B partiel (R18 et R19 en « Divine d'Égypte ou mieux », R20 garde sa Secrète exacte) + pitié ciblée Divine/Secrète ramenée de 40 à ~25 caisses, sans toucher au plafond quotidien ; C après la MAJ 3.

**Ce qui ferait changer d'avis** : un Monte Carlo qui montre un 99e percentile encore > 3 jours après B ; des données de bêta montrant que presque personne n'atteint R18 avant plusieurs semaines (sujet alors secondaire) ; la volonté de garder la « chasse » de la relique précise comme fantasme (alors A + pitié visible).

## CORRECTION (2026-11-10, après relecture des données)
La recommandation ci-dessus (B partiel sur R18 et R19) est **presque sans effet**, et le calcul « attente par niveau » du graphique surestime le problème :
- L'Égypte n'a que **2 Divines** (`egypt_eye_ra`, `egypt_feather_maat`) et **1 Secrète** (`egypt_book_thoth`). Le R20 exige LES TROIS, précisément. « Une Divine ou mieux » aux R18/R19 ne fait que déplacer l'attente vers le R20 : il faudra de toute façon posséder les trois.
- Les Divines et la Secrète sont **gardées à vie** (Légendaire et plus) et peuvent être achetées dès le Rebirth 10 : la chasse se fait en PARALLÈLE pendant R11 à R20 (~18 h visées), pas niveau par niveau. Avec 35 % des reliques attrapées : probabilité d'avoir chaque Divine à temps ~90 %, la Secrète ~55 %, les trois ~44 %. Les ~55 % restants attendent en moyenne ~23 h de plus (la Secrète domine).
- Le vrai point dur est donc **la Secrète du R20** (et, dans une moindre mesure, les deux Divines), pas les R18/R19.
Options révisées à trancher : (1) pitié ciblée plus rapide pour Divine/Secrète (40 -> ~25), sans changer les exigences ; (2) relâcher le R20 (« une Secrète de n'importe quelle Aile », la Mona Lisa étant achetable dès le Rebirth 0) ; (3) retirer une des trois reliques du R20 ; (4) chaîne de quêtes déterministe pour la Secrète (option E de l'analyse des top jeux). Aucune n'est appliquée : décision en attente.
