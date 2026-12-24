# Relic Rush

> **Dépôt de présentation.** Relic Rush est mon jeu Roblox. Ce dépôt montre comment je le construis avec l'IA. Il n'est pas prévu pour
> être réutilisé : ce n'est ni un modèle, ni une bibliothèque, et la carte du jeu n'est pas dans git.

Je conçois et je dirige le jeu ; **Claude Code écrit le code** et pilote Roblox Studio et Blender. Mon travail : décider quoi construire,
donner un cadre à l'IA, tester en jeu, refuser ce qui n'est pas bon et recommencer.

Le résultat depuis fin octobre 2026 : plus de 500 commits, près de 50 000 lignes de Luau et un jeu jouable de bout en bout, en préparation
de sa bêta fermée.

## Mon setup IA

| Brique | Outil | À quoi elle me sert | État |
| --- | --- | --- | --- |
| Agent principal | Claude Code | Écrire le code, lancer les tests, relire, tenir la documentation | Utilisé tous les jours |
| Moteur de jeu | MCP Roblox Studio | Lire l'état du jeu, lancer une partie, faire des captures, construire le décor | Utilisé tous les jours |
| 3D | MCP Blender + scripts Python | Modéliser les reliques, monstres, décors et icônes, puis les exporter | Utilisé |
| Méthodes | 23 skills | Donner à l'agent une méthode par métier (interface, 3D, animation, carte) | Utilisé |
| Avis et contrôle | 7 sous-agents | Débattre des décisions, chercher dans le code, chasser les failles de triche | Utilisé |
| Mémoire | Vault Obsidian | Garder décisions, préférences et état du projet d'une session à l'autre | Utilisé tous les jours |
| Images | IA d'image en ligne | Améliorer des captures du jeu pour les miniatures | Utilisé |
| Vidéo locale | ComfyUI + Wan 2.2 5B | Animer les miniatures sur ma carte graphique | Testé, abandonné |
| Modèle local | Ollama + Qwen3 | Confier les petites tâches à un modèle chez moi | Prévu |

## Comment je travaille avec

```
Mon idée ──► /conseil : 5 avis ──► Je choisis ──► L'agent code ──► Tests + partie dans Studio ──► Je joue et je corrige
                                                       ▲                                                  │
                                                       └──────────────────────────────────────────────────┘
```

### 1. Un cadre écrit avant le code

- [`CLAUDE.md`](CLAUDE.md) contient le brief et les règles que l'agent lit à chaque session : le serveur décide de tout, les données sont
  dans des fichiers de configuration, le téléphone passe d'abord.
- [`ROBLOX_STYLE_GUIDE.md`](ROBLOX_STYLE_GUIDE.md) fixe le niveau de finition. Il gagne sur les skills en cas de conflit.
- [`docs/DECISIONS.md`](docs/DECISIONS.md) garde chaque décision et sa raison, pour ne pas refaire deux fois le même débat.

### 2. Des sous-agents avec un rôle précis

Ils sont dans [`.claude/agents/`](.claude/agents).

- **Le conseil** : avant une décision importante, le skill `/conseil` lance cinq avis en parallèle (optimiste, pessimiste, pragmatique,
  performance, rentabilité). J'ai une synthèse, puis **c'est moi qui tranche** : l'agent ne code rien avant.
- **L'explorateur** : un petit modèle rapide, en lecture seule, qui cherche dans le code.
- **Le relecteur anti-triche** : il relit ce qui touche aux pièces, aux achats, aux vols et aux sauvegardes, sans pouvoir modifier le code.

### 3. Des skills par métier

Un skill est une méthode que l'agent charge au bon moment. Ils sont dans [`.claude/skills/`](.claude/skills).

| Famille | Nombre | Exemples |
| --- | --- | --- |
| Faits pour ce projet | 2 | `conseil` (décider), `relicrush-ui` (style, zones de l'écran, contrôle obligatoire sur iPhone simulé) |
| Roblox | 8 | Interface, cartes, animation, effets visuels |
| Blender | 13 | Low poly, image vers 3D, UV, textures, export, contrôle qualité |

Les skills Roblox et Blender viennent de la communauté. Je fais relire leur contenu et leurs scripts avant de les installer. Les règles
maison, elles, viennent des bugs rencontrés : quand une erreur revient, elle devient une règle.

### 4. Des MCP pour agir dans les vrais outils

Les serveurs MCP relient l'agent aux logiciels ouverts sur mon PC. Il ne se contente pas d'écrire du code : il voit le résultat.

- **Roblox Studio** : lancer une partie, lire la console, jouer un parcours, faire une capture, simuler un téléphone.
- **Blender** : exécuter un script, regarder le rendu, corriger, exporter. Les scripts sont gardés dans
  [`tools/blender/`](tools/blender), donc un modèle peut être refait.

Limite que j'impose : les scripts du jeu se modifient seulement dans `src/`, jamais directement dans Studio. Git garde ainsi tout l'historique.

### 5. Une mémoire entre les sessions

Un agent oublie tout à la fin d'une session. Je relie donc sa mémoire à mon vault Obsidian : il y note les décisions, mes préférences, ce
qui a raté et où on s'est arrêté, puis il le relit au démarrage. Ma configuration et ces notes sont synchronisées par git, dans des dépôts privés.

### 6. L'IA locale

- **ComfyUI** : j'ai animé mes miniatures avec Wan 2.2 5B, sur une RTX 5070 de 12 Go. Le résultat n'était pas assez bon : la vidéo de
  présentation est donc filmée dans le vrai jeu.
- **Ollama et Qwen3** (prévu, rien n'est encore construit) : un PC dédié avec une RTX 3060 pour les tâches simples, comme résumer ou ranger des
  notes. But : garder Claude pour ce qui demande du jugement.

### 7. Des garde-fous, parce que l'IA se trompe

- **Tests** : une centaine de tests hors de Studio avec Lune, et plus de 800 vérifications dans Studio.
- **Contrôle automatique avant commit** : format, lint, et une règle qui bloque tout code écrivant une monnaie hors de son service.
- **Simulations** : l'économie, les combats et la fréquence du Tombeau sont simulés avant d'être réglés.
- **Validation humaine** : je joue, je donne mes retours, et rien n'est poussé sans mon accord.

## Ce que j'en retiens

- Le cadre compte plus que le prompt : sans règles écrites, chaque écran a son propre style.
- Une IA qui voit son résultat (capture, partie lancée) corrige des défauts invisibles dans le code.
- Des avis opposés aident plus qu'une seule réponse sûre d'elle.
- Il faut savoir jeter : la vidéo générée, plusieurs versions des reliques et la première boucle de jeu y sont passées.

## Le jeu en bref

**Creuse le Gouffre, déterre des reliques, restaure-les, expose-les dans ton musée.** Jusqu'à 11 joueurs par serveur, en anglais et en
français, sur téléphone, ordinateur et manette.

- **Le Gouffre** : une fouille partagée par tout le serveur, avec un Tombeau à explorer en équipe.
- **Le musée** : jusqu'à 6 étages, dont les reliques exposées rapportent des pièces.
- **La Nuit des Voleurs** : 4 minutes par heure pendant lesquelles on peut voler les autres musées.
- **Deux Ailes jouables**, Classique et Égypte, un marché entre joueurs et des Rebirths.

Le code suit une règle simple : le client demande, le serveur vérifie et décide. Détails dans
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) ; les autres documents sont classés dans [`docs/README.md`](docs/README.md).

## Droits

Le jeu, son code et ses modèles sont à moi, et aucune licence de réutilisation n'est donnée. Les éléments tiers gardent leur propre
licence : voir [`THIRD_PARTY.md`](THIRD_PARTY.md).
