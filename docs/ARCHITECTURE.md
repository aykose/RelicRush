# Architecture, étape 1 (boucle de jeu)

Rojo est la source de vérité des scripts (`src/`). Le décor (tapis, musées) vit dans la place Studio, pas dans git.

## Carte des fichiers

| Où | Module | Rôle |
| --- | --- | --- |
| `src/shared/Config/` | `Relics`, `Mutations`, `Boosts`, `Settings`, `Locale` | Données et textes EN/FR. Aucune logique (sauf `Locale.get`). |
| `src/shared/` | `ConveyorPath` | Formule de position du tapis (fonction du temps serveur), partagée serveur et client. |
| | `RelicInfo` | Recherche par identifiant, prix, revenu et prix de revente d'une relique (règle unique serveur et client). |
| | `Remotes` | Contrat client/serveur : noms des RemoteEvents, création et accès. |
| | `Format` | Abréviation des nombres pour l'interface (1.25K, 5M). |
| `src/server/` | `init.server.luau` | Bootstrap : crée les Remotes, branche les services, les lance dans l'ordre. |
| `src/server/Services/` | `DataService` | Sauvegarde ProfileStore : verrou de session, autosave 60 s, normalisation au chargement. |
| | `EconomyService` | Seul endroit où `data.coins` change : `spend`, `add`, revenu chaque seconde, hors ligne. |
| | `MuseumService` | Musée préconstruit assigné au joueur, vitrines, attributs des socles, « Maison ». |
| | `RelicFactory` | Tirage serveur : rareté, relique, mutation, boosts de chance. |
| | `ConveyorService` | Tapis : génération, état, validation de l'achat. |
| | `SellService` | Vente d'une relique depuis sa vitrine (50 % du prix de base, jamais mutée ni Légendaire et plus). |
| `src/server/Libs/` | `ProfileStore` | Copie non modifiée (voir `THIRD_PARTY.md`). |
| `src/client/` | `ConveyorView` | Animation locale des reliques du tapis (pool de modèles). |
| | `MuseumView` | Modèles des reliques posées, à partir des attributs des socles, et invite de vente (maintien, touche F). |
| | `BuyUI` | HUD, carte de la relique visée, bouton d'achat, bouton Maison, messages. |

## Flux d'un achat

1. Toutes les 6 s, `ConveyorService` tire une relique (`RelicFactory`) et envoie `RelicSpawned` à tous. L'état serveur est `{id, itemId, mutationId, spawnTime, taken}`.
2. Chaque client anime la relique avec `ConveyorPath` et l'horloge `GetServerTimeNow()`.
3. Le client vise la relique la plus proche à portée (14 studs) et l'affiche dans la carte. Appui sur le bouton ou sur E : `BuyRelic(id)`.
4. Le serveur valide dans l'ordre : argument, cadence, relique existante et non prise, personnage vivant et à portée (+2 de marge), profil, vitrine libre, fonds. Aucun `yield` entre la vérification et la validation : un seul gagnant.
5. `EconomyService.spend`, puis `MuseumService.addRelic` (écrit la sauvegarde et les attributs du socle), puis `RelicTaken` à tous.
6. Les clients voient l'attribut du socle changer et créent le modèle (`MuseumView`).

## Invariants de sécurité

- Le client n'envoie que des intentions (`BuyRelic`, `SellRelic`, `RequestSnapshot`, `GoHome`) ; le serveur répond par `ConveyorSnapshot`, `RelicSpawned`, `RelicTaken`, `Announce`, `Notify`. Jamais de prix, de montant ni de position.
- Seul `EconomyService` écrit `data.coins` (sauf la normalisation au chargement dans `DataService`). `tools/check.sh` le vérifie.
- Les attributs des socles, des musées et du joueur sont écrits par le serveur et jamais relus pour décider. Ils sont publics : aucune information de paiement dedans.
- Un profil qui ne se charge pas expulse le joueur. Une relique n'est jamais supprimée à cause d'une valeur invalide.

## Tester

- `bash tools/check.sh` : format (stylua), lint (selene), invariant des pièces.
- Dans Studio : lancer `rojo serve`, connecter le plugin, puis Play. Les modules purs (`Format`, `RelicFactory`, `EconomyService.offlineEarnings`, `ConveyorPath`) se testent en mode édition avec `execute_luau`. Attention : `require` garde le module en cache, copier le module pour tester une nouvelle version.
- L'accès API de Studio doit être activé (Game Settings, Sécurité) pour tester la sauvegarde ; en Studio, le DataStore est `PlayerData_v1_Studio`.

## Reste à faire pour finir l'étape 1

- Annonces Divine et Secrète : faites (message `Announce`, bandeau coloré côté client).
- Test avec un ami (10 minutes sans explication), puis équilibrage.
- Étape 2 : vol, alarme, filet, vitrines verrouillées, contrôle serveur de la vitesse et de la téléportation du personnage.
