# Détail des Rebirths : chapitres Musée (1-10) et Égypte (11-20)

Généré depuis `Config/Rebirth`, `Settings.Rebirth` et `Config/Cosmetics` (2026-11-04). Valeurs PROVISOIRES, à régler avec la bêta.

- **Un seul compteur global** de Rebirth ; le chapitre est une étiquette (Musée = niveaux 1-10, Égypte = 11-20, Antiquité = 21-30 « bientôt »).
- **Pièces** : seuil = revenu moyen visé x durée visée du chapitre. Musée : 35 min +6 min par niveau. Égypte : 70 min +8 min par niveau (les durées repartent plus bas à chaque chapitre). Les pièces repartent à zéro.
- **Revenu** : multiplicateur permanent après ce Rebirth (+8 % par niveau). **Vitrines** : +2 par niveau, plafond 30 (atteint au niveau 12).
- **Reliques exigées** : jamais consommées, protégées du reset, à posséder en vitrine ou coffre. Musée : « une relique de cette rareté ou mieux » (en attendant l'Aile de base). Égypte : reliques précises.
- **Fin de chapitre** (10 et 20) : set de 8 reliques différentes d'Égypte + titre. Le niveau 20 offre la **Relique du Conservateur** (Secrète spéciale, mutation x8) et débloque l'**Aile Antiquité**.

| Niveau | Chapitre | Pièces | Durée visée | Revenu | Vitrines | Récompenses | Reliques exigées |
|---|---|---|---|---|---|---|---|
| 1 | Musée | 1 M | 35 min | x1,08 | 8 | Titre Conservateur I | 1 relique Rare ou mieux |
| 2 | Musée | 1,7 M | 41 min | x1,16 | 10 | Titre Conservateur II | 1 relique Rare ou mieux + 1 relique Rare ou mieux |
| 3 | Musée | 2,8 M | 47 min | x1,24 | 12 | Titre Conservateur III | 1 relique Épique ou mieux |
| 4 | Musée | 4,4 M | 53 min | x1,32 | 14 | Titre Archiviste | 1 relique Rare ou mieux + 1 relique Épique ou mieux |
| 5 | Musée | 7,1 M | 59 min | x1,40 | 16 | Titre Expert | 1 relique Épique ou mieux + 1 relique Épique ou mieux |
| 6 | Musée | 11 M | 1 h 05 | x1,48 | 18 | — | 1 relique Légendaire ou mieux |
| 7 | Musée | 17 M | 1 h 11 | x1,56 | 20 | Titre Conservateur en chef | 1 relique Épique ou mieux + 1 relique Légendaire ou mieux |
| 8 | Musée | 27 M | 1 h 17 | x1,64 | 22 | — | 1 relique Légendaire ou mieux + 1 relique Légendaire ou mieux |
| 9 | Musée | 42 M | 1 h 23 | x1,72 | 24 | — | 1 relique Mythique ou mieux |
| 10 | Musée | 64 M | 1 h 29 | x1,80 | 26 | Titre Directeur du musée | 1 relique Légendaire ou mieux + 1 relique Mythique ou mieux + set de 8 reliques d'Égypte |
| 11 | Égypte | 67 M | 1 h 10 | x1,88 | 28 | — | Sceptre Was (Épique) |
| 12 | Égypte | 95 M | 1 h 18 | x1,96 | 30 | — | Sceptre Was (Épique) + Pectoral au scarabée ailé (Épique) |
| 13 | Égypte | 130 M | 1 h 26 | x2,04 | 30 | Titre Grand collectionneur | Masque de Toutânkhamon (Légendaire) |
| 14 | Égypte | 190 M | 1 h 34 | x2,12 | 30 | — | Crosse et fléau royaux (Épique) + Sarcophage d'or (Légendaire) |
| 15 | Égypte | 260 M | 1 h 42 | x2,20 | 30 | — | Masque de Toutânkhamon (Légendaire) + Buste de Néfertiti (Légendaire) |
| 16 | Égypte | 350 M | 1 h 50 | x2,28 | 30 | Titre Maître des reliques | Couronne Pschent (Mythique) |
| 17 | Égypte | 480 M | 1 h 58 | x2,36 | 30 | — | Sarcophage d'or (Légendaire) + Barque solaire de Khéops (Mythique) |
| 18 | Égypte | 650 M | 2 h 06 | x2,44 | 30 | — | Couronne Pschent (Mythique) + Barque solaire de Khéops (Mythique) + Œil de Râ (Divine) ; dont 1 mutée(s) |
| 19 | Égypte | 880 M | 2 h 14 | x2,52 | 30 | — | Barque solaire de Khéops (Mythique) + Œil de Râ (Divine) + Plume de Maât (Divine) ; dont 1 mutée(s) |
| 20 | Égypte | 1,2 Mrd | 2 h 22 | x2,60 | 30 | Titre Gardien du temps ; Aile Antiquité ; Relique du Conservateur (Secrète spéciale, mutation x8) | Livre de Thot (Secrète) + Œil de Râ (Divine) + Plume de Maât (Divine) + set de 8 reliques d'Égypte ; dont 2 mutée(s) |

## Notes
- Après le niveau 20, l'écran affiche « Prochain Rebirth : bientôt » tant que le chapitre suivant n'a pas de lignes (arrive avec l'Aile Antiquité).
- Le chapitre Musée sera refait avec des reliques précises de l'Aile de base quand elle existera.
- Titres au-delà du niveau 20 (25, 30) prévus mais inutilisés pour l'instant.
- Les durées visées sont des cibles à MESURER en bêta ; ajuster d'abord `Settings.Rebirth.incomeBonus`, puis les lignes de la table.
