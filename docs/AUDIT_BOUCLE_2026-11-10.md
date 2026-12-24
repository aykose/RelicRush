# Audit de la boucle de jeu : 10 premières minutes (2026-11-10)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Lecture du code + simulation (achat glouton, 6 vitrines, 40 parties par scénario). Aucune mesure en jeu, aucun test téléphone. Rien n'a été modifié. Graphique de progression : `PROGRESSION_2026-11-10.png`.

## Chronologie estimée (joueur attentif)
| Minute | Revenu/s | Pièces | État |
|---|---|---|---|
| 0-1 | 2 → 6 | 500 | bienvenue, cadeau (8 s), 1re Commune |
| 1-2 | ~8 | +500 | vol d'entraînement (+500) |
| 5 | ~20 | ~1 100 | musée plein, tutoriel presque fini |
| 10 | ~60 | ~2 100 | premières Peu communes |
| 15 | ~200 | ~21 000 | première Rare |
| 30 | ~700 | ~285 000 | |
| R1 | | | 33 min (attention totale), 37 min (60 %), 43 min (30 %) |
Limite : la simulation compte les coffres comme capacité d'achat ; en vrai `findFreeSlot` ne compte que les 6 vitrines, donc les chronos réels sont probablement un peu plus lents.

## À garder
Autorité serveur (achat atomique, garde de mouvement, cadences, validation des arguments) ; cadeau et récompense du vol uniques par compte ; tutoriel validé serveur avec mémoire des événements précoces ; vol d'entraînement = +500 pièces ; barre « il manque X » ; protections anti-grief ; hors ligne plafonné par Rebirth ; tout en config.

## Problèmes
### Haute priorité
- **H1** Musée plein (~min 3) : `err.museumFull`, aucun remplacement. Il faut marcher au musée (rayon 150 vs 55), maintenir F 1,5 s, revenir. Piste : « Acheter et remplacer la plus faible » (serveur choisit, vente à 50 %). /conseil.
- **H2** Zone morte min 5-15 : revenu 20 → 60/s, >75 % du tapis inabordable, plus d'objectif. Absents du code alors que prévus au brief : quêtes quotidiennes, événements serveur (météorites / Heure Dorée / Cambriolage), bonus d'amis, classement hebdomadaire. Piste : Heure Dorée + météorites (BoostService existe), puis amis.
- **H3** Rebirth 1 : +8 % et +2 vitrines seulement, reset à 500 pièces. Risque de décrochage. Piste : récompense visible immédiate. /conseil.
- **H4** Astuces « maintiens F / R » : sur téléphone ce sont des prompts tactiles. Texte à corriger.
- **H5** Tailles tactiles : bouton d'achat 220x56 x UIScale 0,62 ≈ 136x35 px (< 44 px) ; toast de largeur `1 - 472 px` (≈168 px sur 640 px). À tester sur vrai téléphone.

### Moyenne
- **M1** Tutoriel : 11 étapes, 7 de « tourisme » ; « Passer » ne saute qu'une étape ; cadeau = minuteur fixe 8 s. Piste : 4-5 étapes + astuces contextuelles (`Tutorial.Hints`) + « Tout passer ». /conseil.
- **M2** Avantage positionnel au départ du tapis (premier choix sur chaque relique). À observer en bêta.
- **M3** Le gain hors ligne (~108 000 pièces après 10 min de jeu et 30 min d'absence, soit 4x la première session) n'est annoncé que par un toast de 2,5 s. Piste : écran « Bon retour ».
- **M4** Le vol n'a d'intérêt qu'à partir de reliques Rare+ (min 15-20) : le PvP est invisible les 10 premières minutes.
- **M5** Chronos de simulation optimistes (voir limite ci-dessus).
- **M6** Achat refusé par lag affiché « trop loin ».

### Basse / nettoyage
- `Settings.Dev.studioRebirths = 10` et `studioTickets = 9999` : pour tester un nouveau joueur, les remettre à 0.
- Commentaires périmés : `Settings.Rebirth` (« 1 000 000 puis x2,5, +25 % »), en-tête de `Relics.luau` (« Aile 1 : l'ÉGYPTE »), `Settings.UI.menuMode` (mode « buttons » hérité).
- Monétisation non branchée : tous les `gamePassId` / `productId` = 0 (« Bientôt »).

## Progression long terme (ajout, voir graphique)
- Durées visées : R10 à ~10 h, R20 à ~31 h.
- Vitrines au maximum (30) dès le R12 : ensuite chaque Rebirth ne donne que +8 %.
- Revenu moyen exigé : 333/s (R1) → 145 000/s (R20), alors que le multiplicateur ne vaut que x2,6 : la croissance vient uniquement de la rareté des reliques.
- **Le hasard des reliques exigées dépasse la durée visée aux niveaux 18-20** : attente moyenne de la relique exigée sur le tapis ≈ 8 h (R18, R19) et ≈ 23 h (R20, Secrète `egypt_book_thoth`) à 35 % de reliques attrapées, pour des niveaux visés à ~2,3-2,5 h. Les caisses (pitié ciblée 40 caisses, plafond 12 caisses garanties/jour) ne rattrapent qu'en jours.

## Plan proposé
1. Test téléphone (tailles, toast, textes) · 2. Textes F/R · 3. `studioRebirths = 0` · 4. Tutoriel réduit (/conseil) · 5. Acheter et remplacer (/conseil) · 6. Écran « Bon retour » · 7. Événements serveur (/conseil) · 8. Récompense du R1 (/conseil) · 9. Amis puis quêtes (/conseil) · 10. Nettoyage des commentaires.
