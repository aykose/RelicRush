# STYLE_GUIDE : assets 3D (Blender vers Roblox)

> **En vigueur (2026-12-24)** : tout est modélisé dans Blender par script ou par MCP (section 6). **Meshy n'est pas utilisé** : ses réglages, prompts et étapes sont gardés pour mémoire. Les palettes, motifs, budgets et noms restent valables. Dernières reliques : `assets/relics4` à `relics6`.

Ce fichier fait référence pour **toute** génération d'asset 3D du jeu.
Claude Code doit le relire avant chaque création de modèle.

---

## 1. Règles communes (tous les mondes)

### Style de base
- **Low poly à facettes**, flat shading : chaque face a une couleur unie, sans dégradé ni bruit de texture.
- Proportions **légèrement stylisées** : silhouettes simples et lisibles, détails grossis plutôt que fins.
- Lisibilité d'abord : l'objet doit rester reconnaissable à petite taille (vitrine, icône d'inventaire).
- 3 à 5 couleurs par objet maximum, toutes tirées de la palette du monde.
- Ne faire varier entre les mondes **que la palette, les matériaux et les motifs**. La forme, le niveau de détail et l'échelle restent communs.

### Budgets de triangles (après remesh)
| Catégorie | Cible | Max |
|---|---|---|
| Relique | 1 500 – 3 000 | 4 000 |
| Cosmétique | 2 000 – 4 000 | 5 000 |
| Monstre (riggé) | 5 000 – 8 000 | 10 000 |
| Bâtiment (par pièce modulaire) | 2 000 – 5 000 | 6 000 |
| Portail / tapis | 3 000 – 6 000 | 8 000 |

La limite dure de Roblox est de 20 000 triangles par MeshPart. Ne jamais s'en approcher.

### Textures et matériaux
- Résolution : 1024 px par défaut, 512 px pour les petites reliques et cosmétiques.
- Métal (or, bronze) : à régler dans Roblox via `SurfaceAppearance` (Metalness/Roughness), pas dans la texture.
- Gemmes : couleur unie et vive, facettes visibles, une facette claire pour le reflet.

### Réglages Meshy
- **Itération** : Meshy 6 Lite (10 crédits), sans texture, pour valider la forme.
- **Final** : Image to 3D avec Meshy 7.1 + Texture.
- Toujours passer par **Remesh** (gratuit) avec la cible de triangles du tableau ci-dessus.
- Monstres : Rigging + Animation dans Meshy (gratuit).
- Export : **FBX** pour Roblox Studio.
- Télécharger les modèles immédiatement : la rétention API est de 3 jours.
- Noter la version du modèle Meshy utilisée dans le log en bas de ce fichier. Si Meshy change de version, refaire un test sur 2 reliques existantes avant de continuer.

### Conventions techniques
- Pivot : centre de la base de l'objet, axe Y vers le haut.
- Échelle : taille réelle en studs, à fixer dans Roblox (référence : un avatar fait ~5 studs).
- Nommage : `<TYPE>_<MONDE>_<NUM>_<nom>`
  - Types : `REL` (relique), `COS` (cosmétique), `MON` (monstre), `BLD` (bâtiment), `ENV` (portail, tapis, décor)
  - Mondes : `EGY` (Égypte), `CLA` (Classique), `HUB` (hall commun)
  - Exemple : `REL_EGY_007_scarabee`, `BLD_CLA_002_mur_arche`
- Bâtiments : toujours en **pièces modulaires** (mur, toit, porte, colonne, angle), jamais en bloc monolithique.

### Template de prompt commun (en anglais, Meshy le comprend mieux)
```
low poly stylized {OBJET}, flat shaded faceted surfaces, solid colors per face,
simple readable silhouette, slightly exaggerated proportions, game asset for Roblox,
{PALETTE DU MONDE}, {MOTIFS DU MONDE}, clean geometry, centered, no base, no background
```
À éviter dans les résultats : textures photo-réalistes, bruit, rayures fines, dégradés, texte, détails trop fins.

---

## 2. Monde Égypte — « Or et lapis »

**Principe** : l'or est **dominant**, le lapis-lazuli est la couleur secondaire, la turquoise et la cornaline sont des accents.

### Palette
| Rôle | Couleur | Hex |
|---|---|---|
| Or clair (face éclairée) | Or | `#F5C84C` |
| Or moyen | Or | `#D9A227` |
| Or sombre (face à l'ombre) | Or | `#A87714` |
| Secondaire | Lapis | `#1F4FA0` |
| Secondaire sombre | Lapis profond | `#163A78` |
| Accent | Turquoise | `#2FB5A8` |
| Accent | Cornaline | `#C0402A` |
| Détails (yeux, traits) | Noir | `#1E1410` |

### Motifs et détails
- Bandes horizontales alternées or et lapis (némès, colliers, bracelets).
- Gemmes en losange : cornaline ou lapis, au centre des objets.
- Ailes et plumes découpées en grandes facettes triangulaires.
- Uræus (cobra) et disques solaires comme ornements de tête.

### Prompt du monde
```
PALETTE : dominant polished gold, lapis lazuli blue secondary, turquoise and carnelian red accents
MOTIFS  : ancient Egyptian style, alternating gold and blue stripes, diamond-shaped gems, hieroglyph-free
```

---

## 3. Monde Classique — « Or et bordeaux »

**Principe** : le bordeaux, le vert sombre et l'ivoire **dominent**. L'or n'est qu'un **accent** (cadres, filets, ornements).
Ne jamais faire un objet majoritairement doré.

### Palette
| Rôle | Couleur | Hex |
|---|---|---|
| Dominante | Bordeaux | `#7A1E2A` |
| Dominante claire | Bordeaux clair | `#9A2E3A` |
| Dominante | Vert sombre | `#3E5A3A` |
| Matière | Ivoire / marbre clair | `#F2E6D0` |
| Matière ombrée | Marbre ombré | `#D8C8AA` |
| Matière sombre | Marbre profond | `#BCA884` |
| Accent | Or vieilli | `#D9A227` |
| Accent clair | Or reflet | `#F0C44E` |
| Bois / cuir | Brun | `#3A2416` |

### Motifs et détails
- Moulures et filets dorés sur les bords, jamais de grandes surfaces d'or.
- Petits ornements en losange aux angles et aux points cardinaux.
- Laurier et volutes discrets sur les bustes et objets nobles.
- Velours bordeaux pour les socles, coussins et écrins.

### Règle spéciale : les tableaux
- La toile **n'est pas générée par Meshy**. Il faut générer 2-3 modèles de cadres réutilisables (ovale, rectangulaire, orné).
- La peinture est appliquée comme texture 2D (`Decal` ou `SurfaceAppearance`) sur la toile.
- On utilise des œuvres du domaine public (Léonard de Vinci, Raphaël, Botticelli…), éventuellement simplifiées pour coller au style.
- Le **clair-obscur** est autorisé uniquement dans les peintures elles-mêmes, pas dans les objets 3D.

### Prompt du monde
```
PALETTE : burgundy red, dark green and ivory marble dominant, antique gold used only as thin accents and trims
MOTIFS  : Italian Renaissance style, gilded moldings, small diamond ornaments, laurel and scroll details, velvet
```

---

## 4. Workflow de génération (checklist)

1. Relire ce fichier et choisir le prompt du monde.
2. *(Recommandé)* Générer une image de concept, puis passer en Image to 3D. C'est plus cohérent que Text to 3D.
3. Itérer en **Meshy 6 Lite** jusqu'à ce que la forme soit validée.
4. Lancer la version finale en Meshy 7.1 + Texture.
5. Remesh vers la cible de triangles.
6. Vérifier : palette respectée, silhouette lisible, pas de détails parasites.
7. Exporter en FBX, nommer selon la convention et ranger dans `assets/<MONDE>/<TYPE>/`.
8. Importer dans Roblox Studio, ajouter la `SurfaceAppearance` (métal, gemmes) et vérifier l'échelle à côté d'un avatar.
9. Ajouter une ligne au log ci-dessous.

---

## 5. Log des générations

| Date | Asset | Monde | Modèle Meshy | Triangles | Notes |
|---|---|---|---|---|---|
| 2026-11-08 | 24 reliques (REL_EGY_001 à 024) | Égypte | Blender (script, sans Meshy) | 840 à 3 150 | `tools/blender/relics_egy.py` ; atlas `assets/EGY/palette_EGY.png` |
| 2026-11-08 | 14 reliques + 3 cadres + 3 toiles (REL_CLA_001 à 038) | Classique | Blender (script, sans Meshy) | 530 à 3 420 (cadres 1 400 à 3 100, toiles 2 à 32) | `tools/blender/relics_cla.py` ; atlas `assets/CLA/palette_CLA.png` |


---

## 6. Variante « Blender seul » (sans Meshy), en vigueur depuis le 2026-11-08

Les reliques sont modélisées par script Python dans Blender (kit : `tools/blender/relic_kit2.py` ; Égypte : `relics_egy.py` ; Classique : `relics_cla.py`). Mêmes règles de style que ci-dessus, avec ces précisions :

- **Couleurs** : chaque face reçoit un UV au centre de sa couleur dans un **atlas de palette** (`assets/<MONDE>/palette_<MONDE>.png`, 128 x 128, grille 4 x 4). Dans Roblox : téléverser l'atlas du monde et le poser en `MeshPart.TextureID` (aucune couleur à régler). Les familles à trois tons (or, ivoire, bordeaux, lapis) sont ombrées par face selon l'orientation : clair, moyen, sombre.
- **Tableaux** : 3 cadres (`cadre_rect`, `cadre_ovale`, `cadre_orne`) et 3 toiles planes à UV 0-1 (`toile_*`) normalisées comme leur cadre ; la peinture 2D se pose en `TextureID` sur la toile. Choix du cadre par tableau : `PAINTING_FRAME` dans `relics_cla.py`.
- **Normalisation** : la plus grande dimension vaut 1, pivot au centre du dessous, axe Z (Blender) vers le haut devient Y vers le haut dans Roblox ; l'échelle réelle se fixe dans Roblox. Tout est triangulé avant l'export (le compteur est exact).
- **Export** : un FBX par modèle (`assets/<MONDE>/REL/REL_<MONDE>_<NUM>_<nom>.fbx`) et un FBX combiné `_all_<MONDE>.fbx` pour un seul téléversement. Nommage : numéro = ordre dans `Config/Relics` pour les objets ; 033 et plus pour les cadres, 036 et plus pour les toiles.
- **Budget** : relique 1 500 à 3 000 visés, 4 000 maximum. Quelques objets simples restent entre 530 et 1 000 triangles (tyet, livre des morts, pinceau, fusain, chevalet) : à enrichir si besoin.
- **Intégration au jeu (faite le 2026-11-08)** : les deux FBX combinés sont des Models Roblox (Égypte 111952237735045, Classique 71392421040074) ; les atlas sont téléversés (EGY 111786410239352, CLA 109002814199274) ; `Config/RelicModels` liste les 41 maillages (+ 3 toiles) avec leur atlas ; `ModelView` pose la texture du monde SANS teinte et ajoute une **aura très légère** (halo `106228008021591`) à la couleur de la rareté : c'est elle, avec la plaque de nom, qui montre la rareté (le contour `Highlight` est limité à ~31 éléments, trop peu). Les 18 tableaux utilisent un des 3 cadres + une toile ivoire (la peinture 2D reste à poser en `TextureID` sur la toile). Anciens modèles v1 : `assets/3d/relics` et `tools/blender/relics_batch*.py`, plus utilisés.
