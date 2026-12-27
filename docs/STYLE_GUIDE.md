# Fiche de style de Relic Rush (UI, icônes, 3D, Ailes)

**La seule fiche à suivre**, écrite le 2026-12-27 à partir de l'interface validée par le propriétaire. Elle remplace le style de `ROBLOX_STYLE_GUIDE.md` et
du skill `relicrush-ui` (leurs règles techniques restent valables). Les vraies valeurs sont dans le code cité : en cas d'écart, le code gagne.

1. [L'idée](#1-lidée) · 2. [Interface](#2-interface) · 3. [Icônes](#3-icônes) · 4. [Modèles 3D](#4-modèles-3d) · 5. [Une Aile](#5-le-style-dune-aile) ·
6. [Créer une Aile](#6-créer-une-aile-dans-lordre) · 7. [Avant de dire « fini »](#7-avant-de-dire--fini-)

---

## 1. L'idée

**« Velours et or »** : un vieux musée chic, en version jouet. Velours bordeaux, cadres dorés, gros boutons ronds, images 3D brillantes.

- **Le musée ne change jamais de style.** Menus, HUD et boutique sont en velours et or partout, même au fond de l'Égypte.
- **Ce qui change avec l'Aile** : le Gouffre, le Tombeau, la Fouille et les reliques.
- **L'image parle d'abord**, le texte confirme en deux ou trois mots.

### Ce que le propriétaire aime, et refuse

| Oui | Non |
| --- | --- |
| Peu de texte, une image par idée | Cacher une information utile : **simple ne veut pas dire cacher** |
| En Fouille : textes et images posés sur le jeu | Une fenêtre de menu juste recolorée |
| Un seul message à la fois | **« Pop sur pop »** : un message qui répète un bandeau, une fenêtre sur une autre |
| Dire ce qu'on gagne, puis ce qu'il faut, puis ce qu'on perd | Une récompense vide (« +8 % c'est pas assez ») |
| Des boutons qui gardent leur place | Des boutons qui sautent, clignotent ou apparaissent pour rien |

Un nouveau bouton permanent à l'écran se demande toujours avant.

---

## 2. Interface

### Couleurs (`BaseUI.Colors`)

On choisit par **rôle**, jamais une couleur en dur dans un écran.

| Rôle | Nom | Hex |
| --- | --- | --- |
| Fond de fenêtre, velours (haut → bas) | `ClassicUI.Theme.bodyLight` → `PARCH` | `#7D2233` → `#54121F` |
| Carte posée dessus | `PARCH_LIGHT` | `#641A28` |
| Creux, rail de barre | `PARCH_DARK` | `#2E0810` |
| Or : cadres, filets, remplissages | `GOLD` | `#E8B64C` |
| Or clair / or sombre (dégradé) | `BRASS_LIGHT` / `BRASS_DARK` | `#FFE194` / `#8A5516` |
| Contour de tout | `OUTLINE` | `#2A0A10` (jamais du noir pur) |
| Texte principal / secondaire | `TEXT` / `INK_SOFT` | `#FFF4D8` / `#EACEBC` |
| Légende, petit titre | `SEPIA` | `#F4CC80` |
| Texte posé sur de l'or | `INK` | `#3A1C08` |
| Positif / alerte | `FOREST` / `BORDEAUX_LIGHT` | `#6EB878` / `#F06858` |

Les couleurs de **rareté** viennent toujours de `Config/Relics` (`RelicInfo.getRarity(id).color`).

### Texte

- Une seule police : **Fredoka One**.
- Texte posé sur le jeu : blanc ou or, avec un contour sombre (`DigKit.text`).
- Titre : 1 à 3 mots. Description : deux lignes au plus, environ 30 lettres.
- Une fenêtre est réduite sur téléphone (environ 0,65) : **jamais moins de 16** en taille de texte pour une description.
- Un nom long rétrécit avec `BaseUI.fit`, il n'est jamais coupé par « … ».
- EN et FR obligatoires (`Config/LocaleRefonte`). Le français est environ 20 % plus long : c'est lui qu'on teste.

### Boutons (`BaseUI.skinButton(bouton, sorte)`)

| Sorte | Couleur | Quand |
| --- | --- | --- |
| `vert` | vert sapin | acheter, confirmer, prendre |
| `laiton` | or | action principale, onglet choisi |
| `velours` | rouge | quitter, danger |
| `bleu` | bleu marine | action secondaire : retour, ranger, inviter |
| `noyer` | bois | action neutre |
| `violet` | prune | spécial, rare |
| `bois` | brun éteint | indisponible, possédé, onglet pas choisi |

- Forme : gélule (arrondi 22 px), contour sombre, dégradé, tranche plus foncée en bas. L'animation et le son sont inclus.
- Boutons du jeu (Sac, Outils, Musée…) : **médaillon rond cerclé d'or**, nom dessous (`BaseUI.roundButton`).
- Au doigt : 44 px au minimum à l'écran.

### Quel composant pour quoi

| Besoin | Composant |
| --- | --- |
| Fenêtre de menu | `ClassicUI.window` : velours, cadre doré, titre en gélule d'or avec une grande icône à gauche, croix rouge ronde |
| Carte d'article ou de récompense | `ClassicUI.card`, étiquette `ClassicUI.tag` ; mise en valeur (losanges, étincelles) pour **une seule** carte par écran |
| Bandeau avec un compte à rebours | celui de `TombUI` : image à gauche, titre doré, détail blanc, temps à droite, dans `ScreenFlow.stack` |
| Fenêtre qui s'ouvre toute seule | passer par la file de `ScreenFlow`, jamais directement |
| Texte, image ou barre pendant une Fouille | `DigKit.stage`, `DigKit.text`, `DigKit.bar` : sans cadre |
| Bouton posé dans le monde (« Entrer », « Prendre ») | `DigPromptUI` : gros bouton rond aux couleurs de l'Aile |

### Mise en page et mouvement

- Téléphone d'abord : iPhone couché, 750 × 381. Rien sous le joystick, le bouton de saut ou la barre Roblox.
- Bandeaux en haut au centre, boutons sur les côtés, **le milieu de l'écran reste libre**.
- Bouton du monde : à hauteur des yeux. Au fond d'un puits la caméra est serrée, un bouton trop haut sort de l'écran.
- Ouverture d'une fenêtre : petit rebond de 0,2 s. Un changement : un seul « pop ». Jamais d'animation en boucle sur ce qui n'attend rien.
- `BaseUI.hideInExpedition(gui)` pour tout ce qui ne sert pas pendant une Fouille.

---

## 3. Icônes

**Le style** : petit objet 3D en plastique brillant ou en or, vu de face et un peu de haut, lumière chaude, **contour sombre épais**, fond transparent.

- Un seul objet par icône, reconnaissable à 30 px. Pas de texte dedans, pas de détail fin.
- 2 ou 3 couleurs : or, plus une couleur de peinture (rouge, vert, bleu marine, cuir).
- **Une image = un sens.** Deux articles voisins n'ont jamais la même image.
- Dans le code, toujours `Icons.get("nom")` ; les identifiants sont dans `Config/Icons`.

| Sens | Icône | Sens | Icône |
| --- | --- | --- | --- |
| Pièces, revenu | `coin` | Atelier, restaurer | `brush` |
| Sac, Boutique | `bag` | Relique brute | `gangue` |
| Creuser, outils | `pick` | Fragments | `gem` |
| Musée | `museum` | Caisse / caisse au choix | `chest` / `chest_choice` |
| Durée, hors ligne | `clock` | Cadeau | `gift` |
| Vitrine | `frame` | Potion, chance | `flask` |
| Alarme, sécurité | `bell` | VIP, Saison | `crown` |
| Fermé, scellé | `lock` | Vitesse, énergie | `bolt` |
| Amis / joueur | `friends` / `person` | Catalogue, quêtes | `book` |
| Rebirth | `rebirth` | Fait | `check` |

`star` sert de secours seulement : si on la choisit, c'est qu'il manque une icône.

**En créer une**

1. Écrire une fonction dans `tools/blender/ui_icons_v2.py` (ou `ui_icons_digs.py` pour une Aile) : quelques formes simples, bords arrondis.
2. Rendu : `blender -b --factory-startup -P tools/blender/ui_icons_v2.py -- nom`.
3. Contour : `python tools/blender/ui_icons_v2_outline.py nom` (sort en 256 px).
4. La montrer au propriétaire, **demander avant de l'envoyer** sur Roblox, puis ajouter l'identifiant dans `Config/Icons`.

Dépannage : la bibliothèque Stud-UI (variantes « 1st Outline », déjà sur Roblox). `clock`, `sword`, `shoe` et `teleporter` en viennent.

---

## 4. Modèles 3D

- **Gros, simple, jouet** : silhouette reconnaissable de loin, détails grossis, peu de pièces.
- 3 à 5 couleurs **unies** par objet, prises dans la palette de son Aile. Pas de texture réaliste, pas de dégradé, pas de texte.
- D'une Aile à l'autre, seuls **la palette, les matières et les motifs** changent. La taille et le niveau de détail restent les mêmes.
- La rareté se lit à l'aura et à la plaque, pas à la couleur de l'objet.

| Type | Triangles visés | Maximum |
| --- | --- | --- |
| Relique | 1 500 à 3 000 | 4 000 |
| Cosmétique | 2 000 à 4 000 | 5 000 |
| Monstre, boss | 5 000 à 8 000 | 10 000 |
| Pièce de décor | 2 000 à 5 000 | 6 000 |

- Tout est fait dans Blender par script (`tools/blender`), sans Meshy. Reliques : `relics4_from_parts.py`, puis `relics4_to_luau.py` ; décor `decor_*.py` ;
  monstres `monsters_*.py` (bras séparés, pour l'animation).
- Repères : pivot au centre du dessous, avant = -Z dans Roblox. Décor : 1 unité Blender = 1 stud. Relique : plus grande dimension = 1.
- Couleurs par un atlas de palette (une petite image de cases de couleur) posé en `TextureID`, sans teinte.
- Noms : `TYPE_MONDE_NUM_nom`, par exemple `REL_EGY_007_scarabee` (types `REL`, `MON`, `BLD`, `ENV`, `COS` ; mondes `CLA`, `EGY`, `AZT`, `PRE`, `HUB`).
- Tableaux : un cadre 3D et une peinture 2D du domaine public sur la toile.
- Piège : `decor_egy.py` et `monsters_egy.py` pointent encore vers l'ancien dossier `D:/dev/RelicRush`, à corriger avant de les relancer.

---

## 5. Le style d'une Aile

Une Aile tient en **une phrase, une forme, trois couleurs**. On les choisit avant de modéliser.

| | Classique | Égypte | Aztèque (**proposition**) | Préhistoire (**proposition**) |
| --- | --- | --- | --- | --- |
| Phrase | les réserves d'un vieux musée | un tombeau rempli d'or | un temple avalé par la jungle | une grotte au temps des dinosaures |
| Forme des boutons | rond, comme un sceau | pierre carrée, coins ronds | pierre à pans coupés | galet irrégulier |
| Dominante | bordeaux `#7A1E2A`, ivoire `#F2E6D0` | or `#D9A227` | vert jade `#3CA078`, pierre `#787D6E` | os `#E9DCC0`, roche `#6B5A4A` |
| Second | vert sombre `#3E5A3A` | lapis `#1F4FA0` | rouge sang `#C82832` | fougère `#4F7A3A` |
| Accent | or, **en filets seulement** | turquoise `#2FB5A8`, cornaline `#C0402A` | or `#FFBE28` | ambre `#F0962D` |
| Motifs | moulures, losanges, velours | rayures, disque solaire, ailes | serpent, escaliers, plumes | empreintes, fougères, os |
| Gouffre, de haut en bas | terre, argile, pierre, grès, obsidienne, cristal | sable, calcaire, grès, granit, lapis, or | jungle, terre rouge, pierre, jade, basalte, or | humus, boue, calcaire, charbon, lave figée, ambre |
| Noyau | magenta | turquoise | rouge sang | à choisir, visible de loin |
| Lumière, poussière | chaude, poussière grise | dorée, sable qui coule | verte, lucioles | orange, cendres |
| Tombeau | Les Réserves du musée | Le Tombeau des Pharaons | Le Temple du Serpent | à nommer |
| Gardien | Conservateur Fantôme | Anubis | à créer | à créer |
| Relique à morceaux | Le Tableau | Le Sarcophage d'or | à créer | à créer |

Les colonnes Aztèque et Préhistoire sont **à valider par le propriétaire**. Le Gouffre, la lumière et le Noyau aztèques sont déjà dans `Config/Pit`.

**Pour que ça marche**

- **Reconnaissable en une seconde** : une capture en noir et blanc doit encore dire quelle Aile c'est (la forme), la couleur ensuite.
- **Pas deux Ailes avec la même dominante.** L'or est à l'Égypte ; ailleurs il reste un accent.
- Le Noyau a la couleur la plus vive, absente des autres couches.
- Le contour des textes prend une teinte très sombre de l'Aile, jamais du noir.
- La place des boutons, la carte et l'écran de fin sont **identiques** partout : on change l'habillage, pas les habitudes du joueur.

---

## 6. Créer une Aile, dans l'ordre

1. **La fiche** : remplir une colonne du tableau ci-dessus, plus une planche d'images. Validation du propriétaire.
2. **Les icônes de Fouille** (4) : pouvoir (arme), esquive (chaussure), boss, relique à morceaux. Validation avant l'envoi.
3. **Les modèles** : reliques, décor du Gouffre et de la Fouille, porte, monstres, gardien.
4. **Les données** : tout est en tables, les écrans n'ont rien à changer.

| Fichier (`src/shared/Config`) | Ce qu'on ajoute |
| --- | --- |
| `Wings` | la ligne de l'Aile : ordre, Rebirth demandé, `enabled` |
| `Relics`, `RelicModels` | les reliques et leurs maillages |
| `Mutations` | 4 mutations à elle, mêmes chances et multiplicateurs que les autres Ailes |
| `Pit.Sites` | couches, couleurs, matières, sons, décor, porte, lumière, poussière |
| `Pit.WingAltar.emblems` | la relique qui flotte sur l'autel des Ailes |
| `DigLooks` | l'habillage de la Fouille : 4 icônes, boutons, contour, dos des cartes, carte |
| `Digs`, `Labyrinth`, `Combat` | la Fouille : arènes, vagues, gardien, relique à morceaux |
| Un kit de décor, comme `ClassicDecor` ; `EnemyModels` | les pièces 3D et les monstres |
| `SecretWing`, `Rebirth`, `Crates` | relique secrète, chapitre de Rebirth, caisse si besoin |
| `Sounds`, `Locale` et `LocaleRefonte` | sons, et tous les noms en EN et FR |

5. **Les arènes** : 3 par Fouille, dans la place Studio (`Workspace.Labyrinths`).
6. **L'essai** dans Studio, avec les commandes de test `pitSite("Aztec")`, puis `openTomb` : porte, entrée, victoire, défaite, sortie.
7. `enabled = true` seulement quand tout est validé.

---

## 7. Avant de dire « fini »

- [ ] Vu en Play sur l'iPhone simulé, en français, avec de vraies données dedans
- [ ] Rien n'est coupé, rien ne se chevauche, aucun texte minuscule
- [ ] Un seul message à la fois
- [ ] Deux images voisines ne sont pas les mêmes
- [ ] Clavier, doigt et manette : le bon bouton est affiché
- [ ] `bash tools/check.sh`, tests Lune et suite Studio sans erreur
- [ ] Captures montrées au propriétaire, et ce qui n'a pas été vérifié est dit
