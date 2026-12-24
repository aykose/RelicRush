# Analyse des top jeux Roblox et lien avec Relic Rush (2026-11-10)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Sources : recherches web du 2026-11-10 (GGAID, RoWatcher, player.one, guides de joueurs). **Les compteurs de joueurs diffèrent d'un site à l'autre** (Fish It : 268 K selon RoWatcher contre 74,9 K selon GGAID ; Grow a Garden : 117 K contre 17,1 K) : ordres de grandeur seulement. Les guides de joueurs sont souvent des sites d'affiliation. Ce qui est marqué « (mes connaissances) » n'a pas été vérifié par cette recherche.

## Top du moment (GGAID, joueurs simultanés)
1 Steal An Egg 1,5 M · 2 Brookhaven RP 214 K · 3 99 Nights in the Forest 162 K · 4 Blox Fruits 154 K · 5 Adopt Me! 147 K · 6 Rivals 126 K · 7 Murder Mystery 2 114 K · 8 Ride A Pet 110 K · 9 Break and Steal an Egg 99 K · 10 Steal a Brainrot 91 K · 11 Dandy's World 83 K · 12 Fish It! 75 K · 13 +1 Speed Keyboard Escape 72 K · 14 Jujutsu Shenanigans 71 K · 15 Anime Dice 61 K.

## Boucles analysées
| Jeu | Boucle | Forces | Source |
|---|---|---|---|
| Steal An Egg | prendre un œuf dans un nid gardé, le ramener à sa base, le faire éclore (minuteur, parfois des heures), le pet rapporte des pièces/s ; mutations qui multiplient le revenu ; vol possible entre joueurs ; tapis roulant d'entraînement de vitesse pour atteindre les biomes suivants ; événements et boss | objectif compris en quelques secondes ; conflit social ; multiplicateur « nuit » qui raccourcit les minuteurs ; second axe de progression (vitesse) | guides, player.one |
| Steal a Brainrot | acheter des personnages (tapis), revenu dans le temps, vol entre joueurs, Rebirth | boucle presque identique à Relic Rush ; pic de 25,4 M (oct. 2025) puis ~90 K : dépendance à une mode (mème), événements record | presse, GGAID |
| Grow a Garden | planter/récolter, croissance hors ligne, mutations jusqu'à x150, rareté des graines, événements, échanges entre joueurs | hors ligne ; événements ; mutations cumulables ; lancé simple puis enrichi par phases | RoWatcher, analyses |
| Fish It! | lancer, pêcher, vendre, acheter cannes/appâts/bateau pour de nouvelles îles ; stats Luck/Speed/Weight ; mutations ; événements ; machine de buff de serveur ; cannes de fin de jeu débloquées par longues quêtes | rareté jusqu'au « 1 sur 25 M » (sources faibles) ; progression de fin de jeu par QUÊTES plutôt que par le hasard seul ; échanges informels | guides, RoWatcher |
| Adopt Me!, Blox Fruits, 99 Nights, MM2, Rivals, Brookhaven (mes connaissances) | élevage de pets + échanges + connexions quotidiennes ; grind + fruits aléatoires + PvP ; survie coopérative ; jeux sociaux/compétitifs | échanges, coopération et jeu social = longévité | non vérifié |

Modèle commun : entrée sans compétence, gain passif (y compris hors ligne), collection + rareté + mutations (« encore une rare »), événements fréquents, gains accélérés par passes/potions. **Trois jeux du top 10 sont des jeux de « vol »** (Steal An Egg, Break and Steal an Egg, Steal a Brainrot). **Les jeux viraux s'effondrent** (Steal a Brainrot et Grow a Garden ont perdu plus de 99 % de leur pic selon les sources).

## Ce qui colle à Relic Rush
| Idée | Pourquoi | Effort | Décision |
|---|---|---|---|
| Événements de serveur fréquents (Heure Dorée, météorites, buffs communautaires type « machine » de Fish It) | tous les top jeux en vivent ; `BoostService` existe | moyen | /conseil |
| Voleur PNJ / gardien (Steal An Egg : le gardien reprend l'œuf) | donne de l'action dès les 10 premières minutes, sans autre joueur (serveurs peu remplis) | moyen | /conseil |
| Quêtes comme porte de fin de parcours (Fish It) | autre réponse au problème des reliques exigées R18-R20 que « hasard / pitié / achat » | moyen | à ajouter au conseil (option E) |
| Objectif en une phrase, tutoriel court | Steal An Egg se comprend en secondes ; le tutoriel actuel a 11 étapes | faible | /conseil |
| Second axe de progression (vitesse, zones) | Steal An Egg ; donne un but entre deux Rebirth | moyen | à étudier |
| Minuteurs et accélérateurs (éclosion, « nuit ») | gain passif visible, source de monétisation par accélération | élevé | à étudier |
| Échange entre joueurs | moteur de longévité (Adopt Me, Grow a Garden) ; attention à la duplication (un exploit a touché Grow a Garden) | élevé | MAJ 3 prévue, verrou serveur indispensable |
| Coopération (99 Nights) | confirme l'intérêt des Fouilles à 4 | déjà fait | garder |
| Lancer simple puis enrichir (Grow a Garden) | Relic Rush a construit beaucoup (Fouilles, caisses, saison) avant de prouver la boucle | – | réduire le périmètre de la bêta |
| Thème mème / licence | peu durable | – | éviter ; le thème musée/art est durable mais sans « crochet » viral |

## Avertissements
- Prévoir une cadence de contenu avant le lancement : sans elle, les chiffres des jeux viraux montrent un déclin rapide.
- Éviter de copier la boucle de Steal a Brainrot à l'identique : elle est saturée de clones.
