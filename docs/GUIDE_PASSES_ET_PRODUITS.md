# Guide : créer les game passes et produits Robux de Relic Rush

À suivre dans le **Creator Hub** (create.roblox.com). Tout ce qui est ici vient de `src/shared/Config/Products.luau`, `Config/Season.luau` et `Config/Locale.luau` : le jeu est **déjà prêt** à les vendre, il manque seulement leurs identifiants Roblox. Tant qu'un identifiant vaut `0`, l'article s'affiche « Bientôt » et ne peut pas être acheté.

> Je n'ai **pas** testé d'achat réel : je n'ai pas accès au Creator Hub. Les étapes ci-dessous décrivent l'interface telle qu'elle existait à ma connaissance ; Roblox la change souvent, donc les noms de menus peuvent différer un peu.

## 1. Deux types d'articles, ne pas les confondre

| Type | Pour quoi | Achat | Dans le jeu |
|---|---|---|---|
| **Game pass** | Avantage **permanent** (revenu x2, vitrines…) | Une seule fois par joueur | `gamePassId` |
| **Developer product** (produit développeur) | Achat **répétable** (pack de pièces, potion) | Autant de fois qu'on veut | `productId` |

Roblox garde environ 30 % de chaque vente.

## 2. Avant de commencer
1. L'expérience doit être **publiée** (Studio : Fichier > Publier sur Roblox). C'est déjà le cas (lieu 74264032759267).
2. Prépare une **icône carrée** par article (512 x 512 recommandé). Je peux les générer dans le style du jeu (même méthode que les guides et icônes).
3. Garde ce fichier ouvert : chaque article a son texte à copier-coller.

## 3. Créer un game pass (6 passes + 1 Pass de Saison)
1. Creator Hub > **Creations** > ton expérience > **Monetization** > **Passes**.
2. **Create a Pass** : charge l'icône, colle le **Nom** et la **Description** (voir tableau), enregistre.
3. Ouvre le pass créé, onglet **Sales** : active **Item for sale** et mets le **prix en Robux**.
4. Note l'**identifiant du pass** (nombre dans l'adresse de la page ou dans la liste).
5. Colle-le dans le jeu (voir section 6).

## 4. Créer un produit développeur (3 packs + 2 potions)
1. Même menu : **Monetization** > **Developer Products** (ou « Products »).
2. **Create** : icône, **Nom**, **Description**, **Prix**.
3. Note l'**identifiant du produit** et colle-le dans le jeu.

## 5. Les articles, texte à copier-coller

### Game passes (permanents, conservés après un Rebirth)

| id interne | Nom EN | Nom FR | Prix R$ | Description EN | Description FR |
|---|---|---|---|---|---|
| `income2` | Double income | Revenus doublés | **499** | Every relic earns twice as much. | Chaque relique rapporte deux fois plus. |
| `slots6` | +6 display cases | +6 vitrines | **299** | Six more display cases in your museum. | Six vitrines de plus dans ton musée. |
| `offline8` | 8 h offline | Hors ligne 8 h | **349** | Earn coins for up to 8 hours while away. | Gagne des pièces jusqu'à 8 h d'absence. |
| `vip` | VIP Curator | Conservateur VIP | **799** | Income x1.5 and the golden title. | Revenu x1,5 et le titre doré. |
| `speed20` | Swift feet | Pas rapides | **149** | Walk 20 % faster (not while carrying a stolen relic). | Marche 20 % plus vite (pas en portant une relique volée). |
| `vaults3` | +3 vaults | +3 coffres | **249** | Three more vaults in your vault room (half income, never stolen). | Trois coffres de plus dans ta salle de coffres (revenu 50 %, jamais volés). |
| Pass de Saison (premium) | Season 1 Premium Pass | Pass de Saison 1 : Premium | **399** | Unlocks the premium reward track for the whole 8-week season: exclusive cosmetics, dig tickets and coins. Also unlocks the tiers you already reached. | Débloque la piste de récompenses premium pendant les 8 semaines de la saison : cosmétiques exclusifs, tickets de fouille et pièces. Débloque aussi les paliers déjà atteints. |

Détail utile (ne pas le cacher dans la description si tu veux être transparent) : les passes de revenu **se multiplient entre eux** (x2 puis VIP x1,5 donnent x3). Le « Conservateur VIP » n'offre **aucune protection** contre le vol : ne jamais en vendre.

### Produits répétables

| id interne | Nom EN | Nom FR | Prix R$ | Description EN | Description FR |
|---|---|---|---|---|---|
| `coinsS` | Small coin pack | Petit pack de pièces | **99** | Instantly get 15 minutes of your current income (at least 5,000 coins). | Reçois tout de suite 15 minutes de ton revenu actuel (au moins 5 000 pièces). |
| `coinsM` | Medium coin pack | Pack de pièces moyen | **249** | Instantly get 45 minutes of your current income (at least 20,000 coins). | Reçois tout de suite 45 minutes de ton revenu actuel (au moins 20 000 pièces). |
| `coinsL` | Large coin pack | Grand pack de pièces | **699** | Instantly get 150 minutes of your current income (at least 60,000 coins). | Reçois tout de suite 150 minutes de ton revenu actuel (au moins 60 000 pièces). |
| `luck15` | Luck potion 15 min | Potion de chance 15 min | **99** | Doubles the rarity luck of the conveyor for EVERYONE on the server for 15 minutes. | Double la chance de rareté du tapis pour TOUT LE SERVEUR pendant 15 minutes. |
| `luck60` | Luck potion 1 h | Potion de chance 1 h | **249** | Doubles the rarity luck of the conveyor for EVERYONE on the server for 1 hour. | Double la chance de rareté du tapis pour TOUT LE SERVEUR pendant 1 heure. |

Règles du jeu à connaître :
- Un **pack** ne verse jamais plus de **25 % du seuil du Rebirth en cours** (un pack ne fait pas sauter un niveau). À dire dans la description si tu veux éviter les réclamations.
- Une **potion** profite à tous les joueurs du serveur (c'est voulu : l'acheteur n'a aucun avantage de concurrence) et ses durées **s'additionnent** (jamais la puissance).
- Valeur par Robux : petit pack 6,6 R$/min, moyen 5,5, grand 4,7 (le plus intéressant est le grand).

## 6. Où coller les identifiants dans le jeu

| Article | Fichier | Champ |
|---|---|---|
| 6 game passes | `src/shared/Config/Products.luau`, tableau `Products.Passes` | `gamePassId = 0` -> ton nombre |
| 3 packs de pièces | `Products.luau`, tableau `Products.CoinPacks` | `productId = 0` -> ton nombre |
| 2 potions | `Products.luau`, tableau `Products.Potions` | `productId = 0` -> ton nombre |
| Pass de Saison premium | `src/shared/Config/Season.luau`, `Season.Current` | `premiumGamePassId = 0` -> ton nombre |

Ne change jamais un `id` interne (`income2`, `vip`…) : c'est la clé de sauvegarde. Le **prix** du jeu (`priceRobux`) est affiché seulement ; le vrai prix est celui du Creator Hub. Garde les deux identiques.

Ensuite, dis-moi les identifiants et je les colle, je lance les tests et je relis l'anti-triche.

## 7. Vérifier avant de publier
- Dans la boutique du jeu, chaque article doit afficher son prix (plus « Bientôt »).
- Après un achat de test : le passe apparaît « POSSÉDÉ », l'effet est actif (par exemple le revenu), et il **reste après un Rebirth**.
- Un produit répétable est versé **une seule fois** même si la connexion saute (le jeu note chaque reçu avant de répondre à Roblox).
- Je n'ai pas testé ce que fait un achat lancé depuis Studio : vérifie dans la documentation Roblox ou teste d'abord avec un article peu cher.

## 8. Dans le brief mais PAS encore dans le jeu (ne rien créer pour l'instant)
Ces articles sont listés dans `CLAUDE.md` mais n'existent pas dans le code. Chacun demande une décision (nouvel achat Robux) avant de le créer :
- Game pass **Fouilles Plus** (349 R$).
- Produit **Alarme instantanée** (25 R$, 3 par heure au maximum).
- Produit **Tickets de fouille x5** (99 R$).
- **Caisses payantes** (99 à 299 R$) : demandent aussi le contrôle `PolicyService` avant l'achat.
- **Abonnement Conservateur Plus** (449 R$/mois) et **serveur privé** (200 R$/mois).
- **Cosmétiques** (49 à 999 R$) avec boutique tournante.

Note : le brief donnait les potions à 49 et 149 R$ ; le jeu les a passées à **99 et 249 R$** (décision d'équilibrage). Les textes ci-dessus suivent le jeu.

## 9. Tarification gérée (Managed Pricing) et langues

### Faut-il activer la tarification gérée ?
Roblox regroupe sous ce nom le **prix régional** (un joueur d'une autre région paie entre 30 % et 100 % du prix par défaut, jamais plus) et l'**optimisation des prix** (tests automatiques d'autres prix, seulement au-dessus d'environ 60 000 transactions sur 30 jours). Sources : [Managed pricing](https://create.roblox.com/docs/en-us/production/monetization/managed-pricing), [Regional pricing](https://create.roblox.com/docs/en-us/production/monetization/regional-pricing), [Price optimization](https://create.roblox.com/docs/en-us/production/monetization/price-optimization).

Recommandation :
1. **Game passes (6 + Pass de Saison) : oui, activer**, maintenant que le jeu lit le vrai prix (`client/PriceCache`, branché dans la boutique et le Pass de Saison). Le prix que tu as mis (par exemple 399) devient le **prix par défaut = le plafond** ; les autres régions paient moins. Sur la page du pass, regarde la liste « Top Pays / Régions » avant d'enregistrer. Tu peux désactiver à tout moment.
2. **Produits répétables (packs, potions) : pas pour l'instant.** Roblox demande d'abord de rendre les prix dynamiques et d'appeler `GetUsersPriceLevelsAsync` (sert à autoriser les dons et échanges selon le niveau de prix). Rien ne se transfère dans le jeu aujourd'hui ; on le branchera avec l'échange (MAJ 3).
3. **Optimisation des prix : ne rien faire** tant que tu n'as pas le volume. Pendant un test, les prix des articles testés ne se modifient plus.
4. Un joueur qui utilise un VPN paie le prix par défaut. Le calcul de la région ne correspond pas toujours à celle du compte.

Points non vérifiés : la doc ne dit pas clairement si lire le prix côté serveur donne le prix du joueur (le jeu le lit donc côté client), ni quel nom exact de fonction elle préfère (`GetProductInfo` et `GetProductInfoAsync` existent tous les deux dans Studio). Contrôle avec l'outil **Dynamic Price Check** (Monetization > Managed Pricing, jusqu'à 5 comptes de test) : si le prix affiché dans la boutique change quand l'outil change le prix, l'affichage est bien dynamique.

Dans le jeu, `priceRobux` (`Config/Products.luau`, `Config/Season.luau`) est maintenant le **prix par défaut de référence et le repli d'affichage** si la lecture chez Roblox échoue. Garde-le égal au prix par défaut du Creator Hub.

### Langues
- Les textes **dans le jeu** (noms, descriptions, boutons de la boutique) sont déjà en anglais et en français : ils viennent de `Config/Locale.luau` selon la langue du joueur. Rien à faire dans le Creator Hub pour ça.
- Le **nom et la description saisis dans le Creator Hub** ne servent qu'à la fenêtre d'achat de Roblox. Si tu les as mis en anglais, un joueur français verra l'anglais dans cette fenêtre. Je ne peux pas les changer depuis le jeu : ils vivent chez Roblox. Cherche sur la page de chaque pass une section de traduction (« Localisation ») pour ajouter le français ; je n'ai pas vérifié son emplacement exact.
