# Articles en Robux de Relic Rush

Mis à jour le 2026-12-24 d'après `src/shared/Config/Products.luau`, `Config/Season.luau` et les textes EN/FR. Tous les articles ci-dessous
ont leur identifiant Roblox dans le code. Aucun achat réel n'est documenté ici comme testé.

## Game passes (permanents, gardés après un Rebirth)

| id interne | Nom EN | Nom FR | Prix R$ | Effet |
|---|---|---|---|---|
| `slots6` | +6 display cases | +6 vitrines | 299 | 6 vitrines de plus |
| `offline8` | 8 h offline | Hors ligne 8 h | 349 | Revenu hors ligne jusqu'à 8 h |
| `vip` | VIP Curator | Conservateur VIP | 799 | Revenu +50 % et titre doré |
| `speed20` | Swift feet | Pas rapides | 149 | Marche 20 % plus vite (coupé près du tapis) |
| `vaults3` | +3 vaults | +3 coffres | 249 | 3 coffres de plus, jamais volés |
| `bigBackpack` | Big Bag | Sac XL | 199 | 50 % de Gangues en plus dans le sac |
| `restoreSpeed` | Fast Restore | Restauration rapide | 299 | Atelier deux fois plus rapide |
| Pass de Saison | Season 1 Premium Pass | Pass de Saison 1 : Premium | 399 | Piste premium de la saison (`Config/Season`) |

## Produits répétables

| id interne | Nom EN | Nom FR | Prix R$ | Effet |
|---|---|---|---|---|
| `starter` | Starter pack (once) | Pack de départ (une fois) | 49 | 30 min de revenu (15 000 pièces au moins), une fois par compte |
| `coinsS` | Small pack | Petit pack | 99 | 15 min de revenu |
| `coinsM` | Medium pack | Pack moyen | 249 | 45 min de revenu |
| `coinsL` | Large pack | Grand pack | 699 | 150 min de revenu |
| `luck15` | Luck potion 15 min | Potion de chance 15 min | 99 | Chance x2 pour tout le serveur |
| `luck60` | Luck potion 1 h | Potion de chance 1 h | 249 | Chance x2 pour tout le serveur |
| `dynamite` | Dynamite | Dynamite | 199 | Casse 27 blocs du Gouffre |
| `restoreNow` | Instant Restore | Restauration instantanée | 29 | Finit la plus longue restauration |
| `alarmNow` | Instant alarm | Alarme instantanée | 25 | Alarme gratuite tout de suite, 3 par heure au plus |
| `crates1`, `crates3`, `crates5` | 1 / 3 / 5 relic crates | 1 / 3 / 5 caisses | 99 / 199 / 299 | Reliques au hasard, chances affichées avant l'achat |

## Supprimés : à ne pas remettre en vente

- `income2` « Revenus doublés » (2026-11-15) : trop fort. Le pass 2089772469 doit rester hors vente dans le Creator Hub.
- `digsPlus` « Fouilles Plus » et `tickets5` (2026-12-21) : il n'y a plus de tickets ni d'attente. Jamais vendus.

## Règles

- Un **pack** ne verse jamais plus de 25 % du seuil du Rebirth en cours.
- Une **potion** profite à tout le serveur ; les durées s'additionnent, jamais la puissance.
- Les **caisses payantes** et leurs chances passent par `PolicyService` : elles sont masquées et refusées là où la règle l'exige.
- On ne vend jamais d'immunité au vol ni de pioche plus forte.
- Ne jamais changer un `id` interne : c'est la clé de sauvegarde.

## Prix affichés

Le jeu lit le vrai prix chez Roblox côté client (`client/PriceCache`), car la tarification gérée peut le faire varier selon la région.
`priceRobux` est le prix par défaut et le repli d'affichage : le garder égal à celui du Creator Hub.
La tarification gérée est recommandée pour les passes, pas pour les produits répétables pour l'instant.

## Pas dans le jeu

Abonnement Conservateur Plus et boutique tournante de cosmétiques : idées du brief, non construites.
