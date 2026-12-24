# Audit des valeurs : chances, vitrines, Rebirth, pièces, Fragments (2026-11-10)

> **Archive** : décrit le jeu à cette date, avant la refonte du 2026-12-19. Non mis à jour ; voir [l'index](README.md).

Lecture des configs et du code + calculs et simulations (Python, scratchpad). Aucune mesure en jeu. Rien n'a été modifié. Suite de `AUDIT_BOUCLE_2026-11-10.md`, `PROGRESSION_2026-11-10.png` et `AUDIT_VALEURS_2026-11-05.md`.

## 1. Valeurs vérifiées (OK)
- Chances du tapis : 54 + 25 + 12 + 5,5 + 2,5 + 0,8 + 0,17 + 0,03 = **100,00 %**. Chances de la caisse : 53,16 + 25 + 12,3 + 5,7 + 2,7 + 0,9 + 0,2 + 0,04 = **100,00 %**.
- Prix / revenu : ROI 125 / 150 / 183 / 208 / 240 / 280 / 333 / 400 s (conforme au brief).
- Revenu moyen d'une relique : tapis **101,3 /s**, caisse **119,6 /s** (+18 %). 30 % du revenu moyen du tapis vient de la Secrète (0,03 %) : variance énorme.
- Mutations : 5 / 2 / 0,5 / 0,1 % (x2 / x3 / x6 / x10), identiques dans les deux Ailes ; valeur espérée x1,124.
- Pyramides : Classique 7/6/5/4/4/3/2/1 = 32 ; Égypte 5/4/4/3/3/2/2/1 = 24.
- Vitrines : 6 + 2 par Rebirth, plafond 30 atteint au **R12** ; coffres 2 (+3 pass), revenu 50 %.
- Hors ligne : 0,5 h + 0,15 h par Rebirth, plafond 2 h atteint au R10 (conforme).
- Revenu / pièces : plafonds 2^53, montants entiers validés, reste fractionnaire conservé.
- Pass de Saison : 60 x 1 000 XP, plafond 2 000 XP/jour (sources max ~1 650/jour) : un joueur très actif finit en ~36 jours, un joueur occasionnel (~1 000/jour) ne finit pas les 56 jours : voulu ou non, à décider.

## 2. Chiffres préoccupants
1. **Seuils de pièces trop bas après le R1 (simulation).** En ne comptant que les pièces (achat glouton, Légendaires gardées, relique exigée conservée), les niveaux R2 à R10 se font en ~10-25 min chacun, soit ~3 h au total pour le chapitre 1, contre **10,3 h visées** (35 min + 6 min par niveau). Seul le R1 colle (35-45 min). Le rythme réel du chapitre 1 est donc dicté par la chance des reliques exigées (~8 h cumulées à 35 % attrapées d'après `PROGRESSION_2026-11-10.png`), pas par les pièces. Hypothèses fortes : à mesurer en jeu.
2. **Reliques exigées R18-R20** : ~8 h / ~8 h / ~23 h d'attente moyenne (voir `CONSEIL_RELIQUES_EXIGEES_2026-11-10.md`).
3. **Les caisses ne ciblent pas les Ailes débloquées.** `Crates.AnyWing` tire dans toutes les Ailes sans vérifier le niveau de Rebirth (`CrateService` ne contient aucun test d'Aile débloquée) : un joueur au R0 peut recevoir des reliques égyptiennes (revenu compté, Catalogue rempli) et contourner le verrou du Rebirth 10. À confirmer en jeu ; sinon filtrer par Aile débloquée.
4. **Caisse : chance d'une relique précise ≈ 0,05 % pour une Divine** (0,2 % / 4 Divines sur les deux Ailes) soit ~2 000 caisses sans pitié : seules les pitiés fonctionnent (Rare+ toutes les 10 caisses, Divine+ toutes les 150, ciblée 12 / 40).
5. **Débit de Fragments / caisses** : victoire = 40 + 3 x Rebirth Fragments + 1 caisse (120 Fragments) ; plafond 12 caisses garanties/jour. Débit maximal ≈ 12 caisses + 12 x (40 à 100) / 120 ≈ **19-21 caisses/jour** au prix de ~7,6 h de Fouilles/jour (30 min de délai entre deux runs sans ticket) ; un joueur occasionnel (3 runs/jour) fait ~4-5 caisses/jour. Pitié ciblée de 40 caisses : ~2 jours (max), ~8-10 jours (occasionnel).
6. **Revenu : Rebirth faible face aux passes.** Rebirth : x(1 + 0,08 n) = **x2,6 au R20** ; pass Revenu x2 (499 R$) + VIP x1,5 (799 R$) = **x3**, immédiat. Les passes valent plus que 20 Rebirths ; seul le verrou des reliques exigées empêche d'aller trop vite. À surveiller (perception « pay to win »).
7. **Pass Vitrines +6 : valeur qui s'évapore.** Avec +2 par Rebirth et le plafond de 30, le pass n'apporte plus rien dès le R12 (R9 : 24 + 6 = 30). Et passé le R12, les Rebirth ne donnent plus que +8 % de revenu (et un titre).
8. **Rebirth 1 : « cosmétique » = un titre texte** (`title_curator_1`). Aucun titre pour R6, R8, R9, R11, R12, R14, R15... (12 titres pour 30 niveaux).
9. **Pass Vitesse +20 % individuel** : sur le tapis disputé, marcher plus vite donne la priorité d'accès aux reliques (le joueur est déjà 2,2x plus rapide que le tapis : 16 studs/s contre 7,2). C'est un avantage de concurrence, contrairement aux potions de chance qui sont serveur.
10. **Reliques mutées invendables.** `getSellPrice` renvoie nil pour toute relique mutée. Impact simulé faible (R1 : 41 contre 37 min) mais une Commune mutée occupe une vitrine jusqu'au Rebirth ; à garder en tête avec le remplacement à l'achat.
11. **Annonce Divine/Secrète seulement** ; XP de saison : Mythique = Divine = Secrète = 300 (pas de progression).

## 3. Écarts avec le brief (CLAUDE.md)
| Élément | Brief | Code |
|---|---|---|
| Potion de chance 15 min / 1 h | 49 / 149 R$ | **99 / 249 R$** |
| VIP | revenu x1,25 | **x1,5** (décision du 2026-11-05) ; commentaire de `ProductRules` encore « x1,25 » |
| Pass « Fouilles Plus » (349) | prévu | absent de `Config/Products` |
| Tickets de fouille x5 (99), Alarme instantanée (25, max 3/h) | prévus | absents |
| Caisses payantes (99-299), Conservateur Plus, serveur privé, boutique tournante | prévus | absents (Fouilles : caisse en Fragments seulement) |
| Tapis : ~40 s, ~7 visibles | 40 s | 45 s (7,5 visibles) |
| Quêtes (3/jour), événements /30 min, bonus d'amis, classement | prévus | absents |
| Tous les `gamePassId` / `productId` | | = 0 (« Bientôt ») |

## 4. Pistes d'optimisation (par priorité ; décisions structurantes -> /conseil)
1. **Filtrer les caisses par Aile débloquée** (correctif, pas de décision d'économie) et le vérifier en jeu.
2. **Mesurer en Play** (profil vierge, `studioRebirths = 0`) : temps réel du R1, R2, R3 ; remonter les seuils de pièces R2-R10 si la mesure confirme la simulation, ou assumer que la chance des reliques fixe le rythme.
3. **Reliques exigées R18-R19** : voir le conseil (B partiel + pitié ~25).
4. **Valeur des Rebirth après le R12** : relever `maxSlots` (ex. 40) ou un autre gain par niveau (cosmétique, bonus de Codex...). /conseil.
5. **Pass Vitrines +6** : le rendre durable (relever le plafond) ou l'ajuster.
6. **Pass Vitesse** : le garder hors du tapis (ex. vitesse de port / hors-tapis) ou l'accepter. /conseil.
7. **Rebirth 1 plus visible** : récompense autre qu'un titre. /conseil.
8. **Vente des reliques mutées** : autoriser au prix de base (50 %) pour ne pas bloquer une vitrine.
9. **Aligner les prix du brief et du code** (potions, VIP) ou mettre à jour CLAUDE.md.
10. **XP de saison** : différencier Mythique / Divine / Secrète ; décider si un joueur occasionnel doit finir la piste.
