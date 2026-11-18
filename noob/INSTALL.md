# Démarrer un jeu Roblox avec Claude Code : installation et conseils

Guide du débutant, tiré de ce qu'on a fait sur Relic Rush. Fais les étapes dans l'ordre. Compte 1 h pour tout installer.
Si une commande ne marche plus, **suis le README du projet concerné** : les outils changent vite.

---

## 1. Les bases à installer (Windows)

| # | Outil | À quoi ça sert | Où |
|---|---|---|---|
| 1 | **Compte Roblox** + **Creator Hub** | publier le jeu, créer passes et produits | create.roblox.com |
| 2 | **Roblox Studio** | l'éditeur du jeu (carte, tests) | create.roblox.com/landing |
| 3 | **Git** | historique du projet, retour en arrière | git-scm.com |
| 4 | **GitHub** (compte, gratuit) | sauvegarde du code en ligne | github.com |
| 5 | **Node.js 20+** | requis par certains outils/skills | nodejs.org (vérifie : `node -v`) |
| 6 | **Claude Code** | l'agent qui écrit le code dans ton terminal | docs.claude.com (page Claude Code) |
| 7 | **Rokit** | installe Rojo, Selene, StyLua en une commande | github.com/rojo-rbx/rokit |
| 8 | **VS Code** (conseillé) | lire/éditer les fichiers | code.visualstudio.com |
| 9 | **Blender** 5.x (optionnel) | modèles 3D, icônes 3D | blender.org |
| 10 | **Python 3** (optionnel) | scripts d'outils (génération d'images, Blender) | python.org |

### Les 3 outils Roblox installés par Rokit
- **Rojo** : synchronise les fichiers `src/` de ton disque vers Studio. **Les scripts vivent sur le disque (git), pas dans Studio.**
- **Selene** : détecte les erreurs de code (lint).
- **StyLua** : met le code au même format partout.

```
rokit init            # dans le dossier du projet (une fois)
rokit add rojo-rbx/rojo
rokit add Kampfkarren/selene
rokit add JohnnyMorganz/StyLua
rokit install
```
Puis installe le **plugin Rojo** dans Studio (Plugins > Manage Plugins, ou `rojo plugin install`).

---

## 2. Brancher Claude Code à Studio (MCP)

Le MCP est le « câble » qui permet à Claude de lire ta console, voir la carte, placer des objets et lancer un Play.
1. Installe le **MCP Roblox Studio** (le serveur MCP officiel intégré à Studio, ou le plugin de la communauté indiqué dans le README du repo que tu choisis).
2. Dans Studio : **Game Settings > Security > Allow HTTP Requests** activé.
3. Ouvre ton projet dans le terminal : `claude`, puis `/mcp` pour vérifier que le serveur est « connected ».
4. Test : demande « liste mes Studio ouverts et fais une capture ».

**Blender (optionnel)** : installe l'addon Blender MCP, lance le serveur depuis Blender (il doit être **démarré à la main** à chaque session), puis ajoute-le à Claude Code (`/mcp`).

---

## 3. Skills utiles (spécialités que Claude peut charger)

Installe-les avec `npx skills add <repo> --skill <nom>`. **Avant chaque install, fais lire le README et les scripts à Claude et demande-lui un résumé de sécurité** (réseau, scripts d'installation, instructions suspectes).

- `sentinelcore/roblox-skills` : `roblox-gui` (interfaces)
- `ohzw/roblox-dev-skills` : `building-maps`, `roblox-design-consultant`
- `nonlooped/roblox-suite` : `roblox-user-interfaces`, `roblox-animation`, `roblox-vfx` (sans son MCP)
- Skills Blender (modélisation, export Roblox, optimisation) si tu fais des modèles 3D

Ne les installe pas tous « au cas où » : chaque skill ajoute du texte à lire à Claude. Garde ceux dont tu as besoin.

---

## 4. Mettre en place le projet

```
mkdir MonJeu
cd MonJeu
git init
```
1. Copie `noob/CLAUDE.md` à la **racine** du projet, sous le nom `CLAUDE.md`.
2. Lance `claude` dans le dossier. Au premier message, Claude te pose des questions (type de jeu, public, monétisation...) et construit tout le reste.
3. Crée un dépôt GitHub **privé** et pousse : `git remote add origin <url>`, `git push -u origin main`.
4. `.gitignore` conseillé : `*.rbxlx`, `*.rbxl`, `*.lock`, `sourcemap.json`, `__pycache__/`.

### Arborescence type
```
src/server     -> scripts serveur (ServerScriptService)
src/client     -> scripts client (StarterPlayerScripts)
src/shared     -> modules partagés + Config/ (données du jeu)
tools/         -> scripts d'aide (vérif, outils Studio, Blender)
docs/          -> décisions, architecture, audits
CLAUDE.md      -> les règles que Claude suit à chaque session
```
Dossier `.claude/agents` : tes relecteurs (anti-triche, performance...). Dossier `.claude/skills` : les skills installés.

---

## 5. La façon de travailler qui a marché

1. **Un CLAUDE.md complet** : pitch, règles non négociables, économie, roadmap. C'est la mémoire du projet.
2. **Un module à la fois**, expliqué avant le suivant. Tu comprends ce que Claude écrit.
3. **Commits petits et fréquents**, un par fonctionnalité. Tu peux toujours revenir en arrière.
4. **Rojo = source de vérité** : on ne modifie jamais un script dans Studio. Studio sert à la carte, aux objets, aux tests.
5. **Données dans des modules de config** (reliques, prix, niveaux...), jamais en dur dans la logique. Ajouter du contenu = ajouter des lignes.
6. **Le serveur décide de tout** (argent, achats, récompenses). Le client envoie des intentions et affiche l'état. Sinon, les tricheurs te ruinent l'économie.
7. **Sauvegarde sérieuse** : ProfileStore (verrou de session), autosave 60 s, sauvegarde à la sortie. Ne jamais perdre l'objet d'un joueur.
8. **Mobile d'abord** : la majorité des joueurs Roblox sont sur téléphone. Teste dans l'émulateur d'appareil de Studio.
9. **Textes en table de traduction** dès le départ (EN + ta langue). Rajouter après coûte très cher.
10. **Avant toute grosse décision** (économie, prix, nouvel achat Robux) : demande plusieurs avis contrastés (optimiste, pessimiste, pragmatique, rentabilité, performance) avant de trancher. C'est le skill `conseil` de Relic Rush.
11. **Relecture anti-triche** après chaque changement qui touche l'argent, les achats ou les Remotes.
12. **Un script de vérification** (`tools/check.sh` : format + lint + règles maison) avant chaque commit, et une suite de tests lancée en Play côté serveur.
13. **Un profil vierge à chaque test** en Studio (DataStore différent à chaque Play), sinon tu testes avec ton ancien progrès.
14. **Vérifie le rendu des interfaces en Play** avec une capture d'écran, pas seulement le code.

---

## 6. Pièges rencontrés (évite-les)

- **Rojo n'exporte pas la carte** : décor, modèles et objets placés vivent dans la place Studio. **Ctrl+S souvent**, et garde une copie du fichier de place.
- Ne **modifie pas de script via le MCP** : Rojo écraserait tout au prochain sync.
- Blender MCP : le serveur doit être lancé à la main dans Blender.
- Importer des images : un petit serveur local (`python -m http.server`) puis l'outil d'upload, ou l'upload manuel au Creator Hub.
- UI : `NumberSequence` limité à 20 points ; `UIGridLayout` ne centre pas la dernière ligne (utilise `UIListLayout` avec Wraps) ; trop d'`UIStroke`/`UIGradient` ralentit les téléphones (vise moins de 300 instances par écran).
- Un identifiant d'asset de mauvais type (`Asset type does not match requested type` en console) = mauvais id d'image/mesh/son.
- Les tests en Studio ne reproduisent pas un vrai serveur multijoueur : teste aussi avec l'onglet **Test** (plusieurs clients) puis une vraie **bêta fermée**.
- Si un joueur est déconnecté : note le **code d'erreur** (ex. 277, 279, 268) et regarde la console développeur du serveur ; c'est la première info à chercher.
- Les achats Robux : crée passes et produits au Creator Hub, colle les identifiants dans un module de config, **valide les reçus côté serveur** (`ProcessReceipt`).
- Caisses payantes (loot boxes) : affiche toutes les chances (somme 100 %) et vérifie `PolicyService` selon les pays.
- Anti-grief : si ton jeu a du PvP, limite les attaques, donne des protections de départ, ne vends **jamais** l'immunité.

---

## 7. Avant de publier : checklist

- [ ] Sauvegarde testée (quitter, revenir, rien de perdu)
- [ ] Aucun achat/gain modifiable par le client
- [ ] Testé sur téléphone réel, pas seulement l'émulateur
- [ ] Textes traduits, aucun texte en dur
- [ ] Onboarding dans les 30 premières secondes
- [ ] Icône, miniatures, description, âge/questionnaire de maturité remplis
- [ ] Bêta fermée (Discord) avec 10+ testeurs, bugs triés
- [ ] Performance : pas de boucle lourde par image, objets en trop supprimés (`StreamingEnabled` à étudier pour les grandes cartes)
