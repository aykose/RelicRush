# Architecture de Relic Rush

Mis à jour le 2026-12-24, après la refonte. Les scripts vivent dans `src/` (Rojo est la source de vérité). Le décor (musées, tapis, Gouffre,
guichets) vit dans la place Studio, pas dans git.

## Principe

Le client envoie des **intentions**, le serveur **vérifie et décide**, puis le client **affiche**. Le contrat entre les deux est la liste
des RemoteEvents de `src/shared/Remotes.luau` : aucun nom n'est écrit en dur ailleurs.

| Dossier | Rôle |
| --- | --- |
| `src/shared/Config/` | Données, réglages et textes EN/FR. Aucune logique de jeu. |
| `src/shared/*Rules.luau` | Règles pures, partagées par le serveur (qui décide) et le client (qui affiche), testables hors de Studio |
| `src/server/Services/` | Un service par domaine |
| `src/server/init.server.luau` | Démarrage : crée les Remotes, branche (`init`) puis lance (`start`) les services dans l'ordre |
| `src/server/Libs/` | `ProfileStore`, copie non modifiée (voir `THIRD_PARTY.md`) |
| `src/client/` | Écrans (`*UI`) et affichage du monde (`*View`), avec le kit commun `BaseUI` |
| `src/first/` | Écran de chargement |

## Services par domaine

| Domaine | Services | Règles et données |
| --- | --- | --- |
| Données | `DataService` (ProfileStore, verrou de session, autosave 60 s) | `Settings.Data`, `PitData` |
| Monnaies | `EconomyService` (pièces), `FragmentService` (Fragments), `CrateService` (caisses) | `CrateRules`, `Config/Crates` |
| Gouffre et Atelier | `PitService` | `PitRules`, `ToolRules`, `RestoreRules`, `PitData`, `SeededRandom`, `Config/Pit`, `Tools`, `Restore` |
| Tombeau et Fouilles | `ExpeditionLobbyService`, `ExpeditionService`, `LabyrinthService`, `RewardService` | `ExpeditionRules`, `DigRules`, `LabyrinthRules`, `Config/Digs`, `Labyrinth` |
| Combat | `CombatService`, `EnemyService`, `BossAI`, `HealthService` | `CombatRules`, `Config/Combat` |
| Musée | `MuseumService`, `MuseumFacade`, `ReserveService`, `VaultService`, `SellService` | `MuseumLayout`, `FacadeRules`, `ReserveRules`, `VaultRules` |
| Tapis (Bazar) et Marché | `ConveyorService`, `RelicFactory`, `MarketService`, `TradeService` | `ConveyorPath`, `TradeRules`, `Config/Relics`, `Mutations`, `Social2` |
| Vol et défense | `StealService`, `StealRules`, `AlarmService`, `DefenseService` | `HeistRules`, `AlarmRules`, `DefenseRules` |
| Mouvement | `MovementService` (vitesse), `MovementGuard` (anti-téléportation) | `Settings` |
| Progression | `RebirthService`, `SeasonService`, `QuestService`, `DailyService`, `PlayGiftService`, `CodeService`, `SecretService`, `TutorialService`, `TutorialDummyService` | `RebirthRules`, `WingRules`, `CodexRules`, `SeasonRules`, `QuestRules`, `DailyRules`, `CodeRules`, `SecretRules` |
| Social | `FriendService`, `ReferralService`, `MatchmakingService` | `SocialRules`, `ReferralRules`, `MatchmakingRules` |
| Événements | `EventService`, `BoostService` | `Config/Events`, `Boosts` |
| Boutique et conformité | `MonetizationService`, `PolicyService` | `ProductRules`, `PolicyRules`, `Config/Products` |
| Mesures | `AnalyticsHub` | service d'analyse intégré de Roblox |

Clubs : `ClubRules` (règles), `ClubStore` (DataStores), `ClubService` (serveur), `ClubUI` et `ClubBanner` (écran) ; coupés par `Features.clubs`.

## Flux principal : du bloc à la vitrine

1. Le serveur tire une **graine**. Serveur et client en déduisent la même grille de blocs (`PitRules`, `SeededRandom`) : il suffit
   d'envoyer la graine et la liste des blocs cassés (`PitState`, `PitBroken`).
2. Le joueur frappe : le client envoie `PitHit(x, y, z)`. Le serveur vérifie la case, son exposition, la portée, la cadence et le niveau de pioche.
3. Au dernier coup, le serveur tire le butin avec un **vrai hasard**, jamais avec la graine, que les clients connaissent. Les pièces passent
   par `EconomyService`, les Fragments par `FragmentService`.
4. Une **Gangue** peut tomber dans le sac. Sa relique est déjà tirée et sauvegardée, mais le client ne reçoit que sa **taille**
   (`PitData.publicView`) : la rareté reste secrète.
5. Au musée, la Gangue passe à l'Atelier (`PitDeposit`). À la fin de la restauration, la relique va en vitrine, ou dans la Réserve si le
   musée est plein, et `RestoreReveal` lance la révélation.
6. `EconomyService` verse le revenu des vitrines chaque seconde.

## Tombeau

Quand assez de blocs du Noyau sont cassés (seuil selon le nombre de joueurs), ou au plus tard après 1 h, la porte s'ouvre 4 minutes. Les
équipes de 4 au plus partent de la porte vers un labyrinthe. Ensuite, le Gouffre se rebouche avec une nouvelle graine. Réglages : `Pit.Tomb`.

## Achat sur le tapis

1. `ConveyorService` tire une relique (`RelicFactory`) toutes les 20 s (`bazaarSpawnInterval`) et envoie `RelicSpawned`. Le serveur ne
   garde que l'identifiant et l'heure de départ : la position est une fonction du temps (`ConveyorPath`), que chaque client anime lui-même.
2. Le client envoie `BuyRelic(id)`. Le serveur valide la demande, la cadence, la relique, la portée, la place et les fonds.
3. Il n'y a **aucun `yield`** entre la vérification et la validation : il y a donc un seul gagnant.

## Vol

Le vol n'est permis que pendant la **Nuit des Voleurs** (`HeistRules` : 4 minutes par heure, à hh:30 UTC). Pendant tout le vol, la relique
**reste dans la sauvegarde de la victime** ; elle ne change de propriétaire qu'à la livraison. Une déconnexion ne perd donc rien.

## Règles de sécurité

- Le client n'envoie jamais un gain, un résultat ou une position à croire. Quand il propose une valeur (prix au Marché, offre d'échange,
  case à frapper), le serveur la contrôle.
- Une seule porte par monnaie : `EconomyService`, `FragmentService`, `CrateService`. `tools/check.sh` le vérifie avant chaque commit ; la
  seule exception est la normalisation au chargement dans `DataService`.
- Les attributs des socles, des musées et du joueur sont publics : le serveur les écrit et ne les relit pas pour décider.
- Un profil qui ne se charge pas expulse le joueur. Une relique n'est jamais supprimée à cause d'une valeur invalide.
- Les reçus d'achat Robux sont traités une seule fois. Les caisses payantes affichent leurs chances et passent par `PolicyService`.

## Interrupteurs

`Settings.Features` active ou coupe un système sans toucher au code.

| Interrupteur | Valeur | Effet |
| --- | --- | --- |
| `pit`, `expeditions`, `heistNight`, `referral`, `market`, `secretWing`, `codes` | `true` | Système actif |
| `trade` | `false` | Échange direct codé et testé à deux clients, pas encore ouvert |
| `riftEntry` | `false` | L'ancienne entrée des Fouilles par la Faille est fermée : on passe par le Tombeau |

`Settings.Dev` ne sert que dans Studio, par exemple pour partir d'un profil vierge à chaque partie.

## Tests

| Outil | Portée |
| --- | --- |
| `tools/check.sh` | Format, lint, règle des monnaies |
| `tools/lune/run_tests.luau` | Règles pures, hors de Studio |
| `tools/lune/sim_*.luau` | Simulations de l'économie, du Tombeau et des combats |
| `tools/studio/run_tests.luau` | Suite complète, pendant une partie, côté serveur |
| `tools/studio/duo_*.luau` | Marché, échange et vol avec deux clients |
