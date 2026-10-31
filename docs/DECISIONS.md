# Journal des décisions

Décisions structurantes prises pendant le développement. Chaque entrée : le choix, pourquoi, et ce qui
ferait changer d'avis. Les décisions marquées « solo » ont été prises par Claude pendant une session
autonome (2026-10-31) après un /conseil, et sont à relire par le propriétaire du projet.

## Validées par le propriétaire

- **Sauvegarde** : ProfileStore (copie non modifiée, `THIRD_PARTY.md`). Format versionné, items et mutations
  par identifiant (rareté et revenu recalculés depuis la config).
- **Architecture du tapis : option B.** Le serveur ne garde que `{id, relique, spawnTime}` ; la position est une
  fonction du temps serveur (`ConveyorPath`), chaque client anime ses modèles. Achat vérifié par la même formule.
  Garde-fous : horloge `GetServerTimeNow`, achat atomique, tolérance bornée, vitesse constante à l'étape 1.
- **Contrat client/serveur** : `BuyRelic` (client vers serveur) ; `ConveyorSnapshot`, `RelicSpawned`, `RelicTaken`,
  `Notify` (serveur vers client) ; pièces et revenu en attributs du joueur. Ajout de `RequestSnapshot` (le
  snapshot poussé à l'arrivée se perdrait).
- **Boosts de chance** : trois types (rareté, mutation, global), additifs, plafond ×5, la rareté ne multiplie que
  Rare et au-dessus. Mutations d'événement Gelée et Citrouille : 3 %, ×4.
- Refus d'achat si musée plein, 500 pièces de départ, revenu hors ligne dès l'étape 1.

## Solo (à relire)

### Interaction d'achat : bouton fixe « Acheter » + carte de la relique visée (option B)

- **Conseil** : les 5 avis (optimiste, pessimiste, pragmatique, performance, rentabilité) recommandent B à l'unanimité.
  A (ProximityPrompt par relique) : prompts qui se chevauchent à ~7 reliques, mauvais pour un pouce. C (toucher le
  modèle) : cibles petites et mobiles, ratés fréquents.
- **Choix** : un bouton en bas au centre (loin du bouton de saut mobile), au-dessus une carte avec nom, rareté, prix,
  revenu de la relique visée. Touche E sur PC. Le client vise la relique la plus proche dans `buyRange` (14 studs).
- **Garde-fous retenus du conseil** : le client envoie l'identifiant de la relique AFFICHÉE (pas « la plus proche » au
  moment du tap) ; hystérésis de 0,3 s pour que la carte ne saute pas ; debounce client 0,25 s ; le serveur revalide
  tout avec une marge de latence de +2 studs (`buyTolerance`) ; refus localisés (déjà prise, trop loin, fonds).
- **Ce qui ferait changer d'avis** : en bêta, si le taux de refus « déjà prise » dépasse ~2 % ou si les joueurs
  se plaignent de la visée entre deux reliques proches, ajouter un sélecteur de cible ou un ProximityPrompt de repli.

### Relecture anti-triche de ConveyorService : ce qui est corrigé, accepté ou reporté

- **Corrigé** : boucle de génération protégée par `pcall` et garde `started` ; refus par défaut si la distance est `NaN` ;
  remboursement journalisé ; `Remotes.create` sans doublon et `Remotes.get` avec délai maximal.
- **Accepté (choix solo)** : `Coins` et `IncomePerSecond` restent des attributs du joueur, donc visibles de tous. Les pièces
  ne sont pas volables, et les reliques en vitrine (donc le revenu) sont de toute façon visibles. Si ça change (vol de pièces),
  passer par un message privé.
- **Reporté à l'étape 2 (vol et anti-exploit)** : le serveur ne contrôle pas la téléportation ni la vitesse du personnage, la
  position vient du client. À ajouter avec les vols : échantillonnage de la position côté serveur et plafond de déplacement.
