# Conseil sur les valeurs et les concepts (2026-11-05)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Six avis (équilibre des valeurs, combats, concepts, performance, anti-triche des récompenses, opportunités) + calculs à la main. Lecture du code et des configs ; **aucune mesure en jeu**. Rien n'est corrigé : voici les constats et les corrections proposées.

## Valeurs vérifiées (OK)
- Raretés : chances = 100 %, revenus et prix identiques au brief, ROI 125 / 150 / 183 / 208 / 240 / 280 / 333 / 400 s ; revenu moyen d'une relique du tapis 101,3 /s (valeur 31 570).
- Mutations : Classique = Égypte (5 % x2, 2 % x3, 0,5 % x6, 0,1 % x10) = valeur espérée x1,124 ; relique spéciale (chance x8) = 60,8 % mutée, x1,99 en moyenne.
- Fragments : un seul puits (caisse à 120) ; victoire 40 + coffres 15 + 1 caisse garantie ; pas d'inflation (Divine en caisse ~125 caisses = 8 à 30 jours).
- Performance des combats : sûr (8 ennemis max par groupe, 10 Hz, ~8 Ko/s par joueur).
- Anti-triche des récompenses : aucune faille critique (tirages serveur, journal des expéditions, plafonds de saison, esquive vérifiée).

## À corriger (par priorité)
| # | Constat | Correction proposée |
|---|---|---|
| 1 | **Combat solo trop dur** : 600 de dégâts bruts pour 100 PV, aucune régénération, annonce du scarabée (0,3 s) inesquivable ; victoire estimée ~15 % solo, ~90 % à 4 | PV 140, annonce 0,5 s, recharge d'esquive 1,0 s, +40 % de PV à chaque salle vaincue, boss solo 1 000 PV, échelle +75 % par joueur (au lieu de +60 %) ; cible ~50 % solo / ~80 % équipe |
| 2 | **Pitié ciblée trop généreuse** : une Divine/Secrète exigée coûte ~13 caisses au lieu de ~125 (ou 4 000) ; et vendre une relique exigée la fait redonner | `afterCrates` selon la rareté (12 jusqu'à Mythique, 40 pour Divine/Secrète) ; ne l'appliquer qu'UNE fois par niveau de Rebirth (la vente reste permise, avec le message de prévention) |
| 3 | **Récompenses sans participation** : un membre sans personnage au départ ou resté dans la salle de départ touche la victoire entière | Exiger une participation minimale (dégâts infligés ou présence en salle de combat) ; défaite payée seulement après 90 s dans la run |
| 4 | **Plafond quotidien contourné** : caisse convertie en 120 Fragments sans compter dans les 12 par jour ; au-delà du plafond une victoire donne encore 40-55 Fragments | Compter la conversion dans `dayCount` ; 20 Fragments au-delà du plafond ; quitter après 60 s = 5 Fragments |
| 5 | **Caisse trop forte vs tapis** : +30 % de revenu moyen (132 /s contre 101), la Secrète pèse 38 % du revenu de la caisse | Mythique 1 -> 0,9, Secrète 0,05 -> 0,04, Commune 53,05 -> 53,16 (revenu ~120 /s, +18 %) |
| 6 | **Rebirth 20 : mutation sans pitié** (21 % d'en avoir une parmi les 3 reliques exigées) | Pitié de mutation, ou baisser l'exigence |
| 7 | Anciennes valeurs `Settings.Rebirth.baseThreshold` (1 M) et `thresholdFactor` (2,5) contredisent `Config/Rebirth` | Supprimer ou aligner |
| 8 | Fouilles : valent 38 % du tapis au Rebirth 1 mais ~1 % au Rebirth 10 (Fragments sans autre usage) | Faire monter la récompense avec le Rebirth, ou donner un second usage aux Fragments |
| 9 | Paquets d'ennemis verbeux ; décor des 3 labyrinthes (~1 000 pièces) | Index de type au lieu du nom (-40 %), StreamingEnabled |

## Concepts : avis du pragmatique (à trancher par toi)
- **Garder** : boucle tapis-achat-revenu, tutoriel, Codex. **Simplifier** : vol (bêta = vol + filet + alarme + protection), boutique (3-4 articles), Rebirth (afficher UN objectif lisible).
- **Reporter à la bêta** (déjà construits, à ne pas activer d'abord) : Fouilles + Fragments, caisses, Pass de Saison, VIP.
- Problèmes de concept : trop de systèmes avant d'avoir prouvé la boucle ; Rebirth complexe pour un enfant ; grands nombres illisibles (afficher des abréviations et un « temps avant achat ») ; peu de plaisir immédiat (annonces, effets) ; pas d'objectif à 10 h hors Rebirth (quêtes, événements, amis).

## Idées « fun » (optimiste, sans risque d'économie en premier)
Annonce et effet pour les mutations rares ; barre de pitié visible (« Rare garantie dans N caisses ») ; titres pour les « premières fois » ; ensuite : série de connexion, paliers du Codex, série de victoires aux Fouilles, cérémonie de boss. Règle : bonus de Fragments sous ~15 % des gains hebdomadaires.
