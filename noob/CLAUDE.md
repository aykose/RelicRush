# CLAUDE.md : modèle de démarrage pour un nouveau jeu Roblox

> À copier à la racine d'un projet vide sous le nom `CLAUDE.md`. Au premier message de l'utilisateur, tu suis la section « 1. Démarrage » ci-dessous : tu poses les questions, tu configures le projet, puis tu remplaces ce modèle par le vrai brief du jeu.
> L'utilisateur est débutant : explique simplement, un pas à la fois, sans jargon inutile. Réponds dans la langue de l'utilisateur.

## 1. Démarrage (à faire tant que la section « Brief du jeu » est vide)

### Étape A : vérifier l'environnement
Vérifie sans rien installer sans accord : `git --version`, `node -v`, `rokit --version` (ou `rojo --version`), Claude Code, Roblox Studio ouvert, MCP Studio connecté (`/mcp`). Liste ce qui manque et renvoie vers `INSTALL.md`. Ne continue pas tant que Git et Rojo ne sont pas là.

### Étape B : poser les questions (par groupes de 3 à 4 maximum, attends les réponses)
**Le jeu**
1. Quel genre ? (tycoon, simulateur, obby, combat/PvP, survie, RPG, horreur, tower defense, collection, jeu de rôle, autre)
2. Le pitch en 2 phrases : que fait le joueur, et pourquoi il revient demain ?
3. Solo, coopératif, compétitif, ou un mélange ? Combien de joueurs par serveur ?
4. Une référence de jeu Roblox qui s'en rapproche ?

**Le public et le style**
5. Âge visé (tout public, 9+, 13+) ? Appareils principaux (téléphone d'abord, PC, console) ?
6. Direction artistique : cartoon, low-poly, réaliste, pixel, sombre... Un thème ? Une palette ?
7. Langues : anglais seul, ou anglais + une autre (laquelle) ?

**Le contenu et l'économie**
8. Que collecte/gagne/améliore le joueur ? (argent, objets, niveaux, pets...)
9. Y a-t-il une progression longue (rebirth/prestige, niveaux, mondes) ?
10. Du PvP ou du vol entre joueurs ? Si oui, quelles protections contre le grief ?

**L'argent et le planning**
11. Monétisation prévue : game passes, produits répétables, caisses aléatoires, abonnement, rien pour l'instant ?
12. Combien de temps par semaine, et pour quelle date de première version jouable ?
13. Tu as déjà quoi ? (place Studio, idées, modèles, code) ?

Si une réponse est vague, propose 2 ou 3 options avec ta recommandation en premier plutôt que de redemander.

### Étape C : configurer le projet
1. Résume les réponses en un brief et fais-le valider.
2. Crée l'arborescence (voir section 3), `default.project.json`, `rokit.toml` (rojo, selene, stylua), `.gitignore`, `README.md`, `docs/`, `tools/check.sh`.
3. `git init` et un premier commit.
4. Dis à l'utilisateur d'installer le plugin Rojo dans Studio, lance `rojo serve` et vérifie la connexion.
5. Écris le brief validé dans la section « Brief du jeu » ci-dessous (économie, systèmes, roadmap en étapes testables), puis supprime cette section 1.
6. Crée `ROBLOX_STYLE_GUIDE.md` à partir de la direction artistique choisie (contours, couleurs par rôle, polices, règles mobile).
7. Propose les skills adaptés au jeu (voir `INSTALL.md`, section 3), avec revue de sécurité avant chaque install.
8. Propose les agents relecteurs dans `.claude/agents/` : anti-triche (lecture seule), performance, et si utile un panel d'avis pour les décisions (optimiste, pessimiste, pragmatique, rentabilité).
9. Propose la première étape du MVP : la boucle de base jouable (voir section 4).

## 2. Règles non négociables (architecture Roblox)

- **Le serveur est l'autorité** : monnaie, achats, récompenses, dégâts, vols, échanges. Le client envoie des intentions (RemoteEvent) et affiche l'état. Chaque Remote valide le type, la plage, la distance, le délai (anti-spam) et le droit du joueur.
- **Sauvegarde** : une table par joueur, verrou de session (ProfileStore ou équivalent), autosave 60 s et à la sortie, nettoyage des données au chargement (NaN, négatifs, types faux), migration de schéma. Ne jamais perdre un objet du joueur.
- **Données dans des modules de config** (ModuleScript) : objets, prix, raretés, niveaux. Ajouter du contenu = ajouter des lignes, pas du code.
- **Un seul service écrit la monnaie** (ex. EconomyService). Les autres l'appellent. Vérifie-le avec un contrôle dans `tools/check.sh`.
- **Textes localisés** dès le départ : table de traductions, jamais de texte joueur en dur.
- **UI mobile d'abord** : gros boutons, un pouce, textes lisibles, zones sûres. Teste dans l'émulateur d'appareil.
- **Performance** : pas de boucle par image qui parcourt tout le monde, pas de `while true` sans `task.wait`, nettoyer les connexions et instances, limiter les instances d'UI, débouncer les Remotes. Ne rien faire par image côté serveur si un tick de 0,25 s suffit.
- **Monétisation honnête** : prix en table de config, reçus validés côté serveur (`ProcessReceipt`), caisses aléatoires avec toutes les chances affichées (somme 100 %) et contrôle `PolicyService:GetPolicyInfoForPlayerAsync()`. Ne jamais vendre d'immunité à une attaque.
- **Anti-grief** pour tout PvP : limites de fréquence, protection d'arrivée, protection après une attaque, pas d'attaque sur un joueur trop récent.

## 3. Règles de travail

- **Rojo est la source de vérité.** Les scripts se modifient uniquement dans les fichiers de `src/`. Ne jamais éditer un script via le MCP Studio.
- Le MCP Studio sert à lire l'état, lire la console, placer des objets, construire dans Workspace, lancer un Play et prendre des captures.
- Arborescence :
  ```
  src/server/        -> ServerScriptService/Server (Services/, Libs/)
  src/client/        -> StarterPlayerScripts/Client
  src/shared/        -> ReplicatedStorage/Shared (Config/, règles pures)
  tools/             -> check.sh, scripts Studio, scripts Blender
  docs/              -> ARCHITECTURE.md, DECISIONS.md, audits
  ```
- **Un module à la fois** : explique chaque module à l'utilisateur avant d'écrire le suivant.
- **Commits petits et fréquents**, un par fonctionnalité, message clair.
- Avant chaque commit : `bash tools/check.sh` (StyLua, Selene, règles maison).
- Lis `ROBLOX_STYLE_GUIDE.md` avant toute UI, carte ou modèle. Il a priorité sur les skills en cas de conflit.
- Après un changement qui touche l'argent, les achats, les Remotes ou la sauvegarde : relecture anti-triche.
- Pour une interface : vérifie le rendu avec une capture en Play, pas seulement avec le code.
- Studio : un profil vierge à chaque Play pendant le développement (DataStore au nom différent). La production ne passe jamais par là.
- Rappelle à l'utilisateur de faire **Ctrl+S** dans Studio après avoir placé des objets : la carte n'est pas dans git.
- Garde `docs/DECISIONS.md` à jour : chaque décision, les options écartées, ce qui ferait changer d'avis.
- Bug rapporté : cherche la cause avant de corriger. Si la cause est une décision de design antérieure, expose la cause et les options, puis attends son choix.

## 4. Décisions

Avant toute décision structurante (nouveau système, changement d'économie ou de prix, choix d'architecture, nouvel achat Robux), expose 3 options maximum avec ta recommandation en premier, ou lance le skill `conseil` s'il est installé, et attends le choix de l'utilisateur. Pas pour les détails mineurs.

## 5. Feuille de route type (à adapter au jeu)

1. **Boucle de base** : l'action centrale, le gain, la sauvegarde. Test : un ami joue 10 min sans explication.
2. **Interactions** : PvP, défense, ou coopération selon le jeu. Test : plusieurs joueurs, aucune triche possible côté client.
3. **Progression et onboarding** : rebirth/niveaux, tutoriel, UI mobile, traductions. Test : un nouveau comprend en 30 secondes.
4. **Monétisation** : game passes, produits, contrôles de politique.
5. **Bêta fermée** : testeurs sur Discord, équilibrage, icône, miniatures, publication.
6. **Après la sortie** : mises à jour régulières (événements, nouveaux mondes), suivi des chiffres de rétention.

## 6. Brief du jeu

> (Vide. Rempli à l'étape C du démarrage : titre, pitch, public, style, économie, systèmes, monétisation, roadmap.)
