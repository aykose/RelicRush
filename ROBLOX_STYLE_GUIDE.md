# Roblox — Style Guide UI & règles de dev

> **Remplacé pour le STYLE le 2026-12-27 par [docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md)** (couleurs, polices, boutons, icônes, 3D, Ailes). Restent valables ici : les règles non négociables (1), la boutique (4), la méthode des maps (5) et la liste avant publication (7).

> **Dans Relic Rush (2026-12-24)** : le module appelé `UIKit` ci-dessous est `src/client/BaseUI.luau`. Les couleurs, polices et composants réels sont dans le skill `relicrush-ui`. Les textes EN/FR passent par `Config/Locale`. Les images de `design/refs/` ne sont pas dans git.

> À lire **avant** toute création d'UI, de map ou de modèle.
>
> **Les images de `design/refs/` sont une barre de QUALITÉ, pas un modèle de style.**
> Elles viennent d'autres jeux, avec leurs propres thèmes (Halloween, fantasy, pierre, etc.) qui ne correspondent PAS à mon jeu. Ne copie jamais leurs thèmes, décors, couleurs ou sujets.
> Ce qu'il faut en retenir, c'est le **niveau de finition** : contours, relief, dégradés, lisibilité, effets, polish des animations et des modèles 3D. Mes UI et modèles doivent atteindre ce niveau, **dans le thème et la DA propres à mon jeu**.
> Ne produis jamais une UI ou un modèle « générique IA ».

---

## 1. Règles non négociables

1. **Anglais par défaut** pour tout texte joueur. Le français passe par `LocalizationService` (table de traduction), jamais en dur.
2. **Rien ne bouge sans raison** dans le spawn/lobby : pas de baseplate animée, pas de caméra qui tremble. Lobby stable, lisible, joli.
3. **Onboarding dans les 30 premières secondes** : flèche/beam vers le premier objectif, 3 à 5 étapes max, skippable, ne réapparaît pas une fois fini (sauvegardé en DataStore).
4. **Un style unique et cohérent** : toute UI passe par le module de composants (`UIKit`), aucun style one-off.
5. **Mobile first** : la majorité des joueurs Roblox sont sur téléphone. Tester systématiquement dans l'émulateur Device (petit téléphone + tablette).
6. **Validation serveur** de tout achat, récompense ou stat. Le client n'est jamais digne de confiance.

---

## 2. Direction artistique UI

Ce qui suit décrit des **techniques de finition** observées dans les refs, pas un thème. Le thème, l'ambiance et la palette exacte viennent du game design de mon jeu : adapte-les. En cas de doute sur le thème, demande-moi plutôt que de reprendre celui d'une ref.

Niveau visé : chunky, très lisible, relief façon jouet, finition soignée.

### Anatomie d'un élément (bouton, carte, panneau)
- **Contour sombre épais** : `UIStroke`, 3–4 px, couleur = teinte de base très assombrie (pas du noir pur).
- **Dégradé vertical** : `UIGradient`, Rotation 90, clair en haut → saturé en bas.
- **Reflet en haut** : bande blanche semi-transparente (Transparency ~0.7) sur le tiers supérieur.
- **Bande de relief en bas** : 4–6 px d'une teinte plus foncée sous l'élément (effet 3D / bouton enfonçable).
- **Coins arrondis** : `UICorner` 8–16 px (cartes et slots plus ronds, gros panneaux un peu moins).
- **Motif subtil optionnel** : rayures diagonales, halftone ou petits carrés en relief, à 85–92 % de transparence. Jamais sur du texte.

### Texte
- Polices : `Enum.Font.FredokaOne` (par défaut) ou `Enum.Font.LuckiestGuy` (titres). `Enum.Font.Arcade` uniquement pour une variante pixel art assumée.
- Texte blanc ou crème, **toujours avec un contour** : `UIStroke` (ApplyStrokeMode = Contextual) 2–3 px, couleur sombre de la teinte du fond.
- `TextScaled = true` + `UITextSizeConstraint` (MaxTextSize) pour éviter les textes géants sur tablette.
- Courts et percutants : « Spin! », « Best Deal! », « NEW! ».

### Palette sémantique (la couleur dit la fonction)
Les **rôles** sont à respecter (vert = acheter, rouge = fermer…). Les hex sont des valeurs par défaut : ajuste les teintes pour qu'elles collent à l'ambiance de mon jeu.
| Rôle | Couleur | Hex indicatifs (haut → bas) |
|---|---|---|
| Acheter / confirmer / jouer / prix | Vert | `#9BF04A` → `#3CB83A` |
| Fermer / retour / quitter | Rouge | `#FF6B6B` → `#D93A3A` |
| Navigation / save / load | Bleu | `#5FD3FF` → `#1E8FE0` |
| Titres de section / menu / options | Orange-jaune | `#FFD54A` → `#FF9A1F` |
| Premium / limité / aura | Violet-magenta | `#C86BFF` → `#7A2BE0` |
| Glace / rare | Cyan clair | `#E8FFFF` → `#5FE3F0` |
| Mythique / exclusif | Arc-en-ciel animé | `UIGradient` multicolore avec Offset tweené |

**Raretés** (slots, icônes, cartes) : Common gris → Uncommon vert → Rare bleu → Epic violet → Legendary orange → Mythic arc-en-ciel. Même ordre partout.

---

## 3. Bibliothèque de composants (`UIKit`)

Crée un ModuleScript `ReplicatedStorage/UIKit` qui expose des constructeurs. Chaque composant applique les règles de la section 2.

- **Button** (`variant = "primary" | "danger" | "nav" | "menu" | "premium"`, `size`, `text`, `icon?`). Rectangulaire, texte centré.
- **IconButton** : carré, une icône seule (▶, +, ✕, ☰, ⏸, flèches). Même couleur que le bouton texte associé.
- **PriceButton** : vert, icône Robux + montant. Option `oldPrice` affichée barrée en rouge au-dessus (ancrage de prix).
- **Panel** : cadre principal avec un **onglet titre** qui dépasse en haut (« SHOP »), un bouton ✕ rouge en haut à droite, un contenu en `ScrollingFrame`. Variantes de thème (pierre, bois, Halloween…) via une simple table de couleurs et de décors.
- **SectionHeader** : bandeau orange rayé pleine largeur, gros titre outline (« Bundles! », « Gamepasses »).
- **Card** : image/viewport à gauche ou en haut, nom, courte description, PriceButton. Badges optionnels : `NEW!`, `Popular!`, `Best Deal!`, `LIMITED`.
- **ItemSlot** : carré arrondi glossy. Deux états : *plein* (dégradé vif + vague claire) et *vide* (même cadre, intérieur sombre de la même teinte). Couleur = rareté.
- **AbilityIcon** : cercle avec anneau coloré épais, fond intérieur sombre, symbole cartoon au centre, halo lumineux (`ImageLabel` glow derrière). Overlay de cooldown en remplissage radial ou du bas vers le haut.
- **Timer** : « Ends in 7d 00h 01m 26s », mis à jour chaque seconde côté client à partir d'un timestamp serveur.

### Technique Roblox
- Tailles en **Scale**, pas en Offset. `AnchorPoint = (0.5, 0.5)` pour tout ce qui est centré.
- `UIAspectRatioConstraint` sur boutons, slots et icônes pour qu'ils ne se déforment pas.
- `UIListLayout` / `UIGridLayout` + `UIPadding`, pas de positionnement manuel en grille.
- Images de cadres en **9-slice** (`ScaleType = Slice`, `SliceCenter`) pour qu'elles s'étirent proprement.
- `ScreenGui.ScreenInsets = CoreUISafeInsets` (encoches, boutons système Roblox).
- Zones tactiles d'au moins ~44 px même si le visuel est plus petit.
- Support manette : `Selectable` + `NextSelection*` sur les boutons principaux.

### Animation et feedback (« juice »)
- Survol : scale 1.05 en 0.1 s. Clic : scale 0.92 puis retour en 0.12 s (`UIScale` + TweenService).
- Ouverture de panneau : scale 0.8 → 1, `EasingStyle.Back`, 0.2–0.25 s, avec fond assombri derrière. Fermeture plus rapide (0.15 s).
- Son court sur chaque clic, son distinct pour un achat réussi et pour une erreur.
- Récompenses : chiffres qui « pop », particules dans l'UI, compteur de monnaie qui défile au lieu de sauter.
- Ne jamais animer en boucle un élément qui ne demande pas d'action.

---

## 4. Shop et monétisation

Structure de référence (de haut en bas) :
1. **Offre du moment** : boost temporaire (ex. Server Luck x2 pendant 15 min) ou offre saisonnière avec timer.
2. **Bundles** : plusieurs items (« Item1 + Item2 + Item3 »), prix barré + prix réel, badge NEW!/LIMITED.
3. **Roue / tirage** (optionnel) : packs 1 / 3 / 5 / 10 spins, le plus gros marqué « Best Deal! », **chances affichées**.
4. **Gamepasses** : avantages permanents (+ emplacements de pets, 2x Luck, 2x Attack Speed…).
5. **Monnaie** : 3 packs, celui du milieu « Popular! », le plus gros « Best Deal! » avec bonus visible (« +2500 BONUS! »).

Règles :
- Pour tout item payant aléatoire (roue, œufs), **affiche les probabilités** : c'est exigé par Roblox.
- Prix récupérés via `MarketplaceService:GetProductInfo`, jamais codés en dur dans l'UI.
- Dev products : `ProcessReceipt` côté serveur, idempotent (vérifier le `PurchaseId` déjà traité), retour `PurchaseGranted` seulement après sauvegarde.
- Gamepasses : `UserOwnsGamePassAsync` au join + écoute de `PromptGamePassPurchaseFinished`.
- Événements saisonniers (Halloween, Noël…) = **reskin du même Panel** (couleurs, décors, items exclusifs), pas une nouvelle UI.
- Le jeu doit rester fun sans payer : le payant accélère ou personnalise, il ne débloque pas le cœur du jeu.

---

## 5. Maps

Workflow itératif via le MCP Roblox Studio :
1. Clarifier la demande (style, échelle, zones, usage : lobby, arène, hub).
2. **Blockout** grossier (volumes, circulation, spawn, points d'intérêt).
3. Passes de détail **une zone à la fois** (« améliore les maisons », « ajoute de la végétation »).
4. Valider (géométrie, collisions, chutes dans le vide) puis playtest.
5. Construire dans un dossier de brouillon (`Workspace/MapDrafts`) avant de remplacer la map réelle.

Règles : style low-poly/cartoon cohérent avec l'UI, lobby compact où tout est visible depuis le spawn (shop, portails, classement), éclairage soigné (`Lighting` + `Atmosphere`), pas de parts inutiles (perf mobile).

---

## 6. Modèles 3D et effets

- Les refs montrent des boss très aboutis (silhouette forte, détails, accents lumineux, effets d'ability). C'est le **niveau de qualité** visé, pas leurs designs ni leurs thèmes : les créatures et objets doivent sortir de l'univers de mon jeu.
- Critères de qualité : silhouette reconnaissable de loin, détails secondaires (pointes, plaques, accessoires), proportions cartoon assumées, aucune forme « boîte posée » non retravaillée.
- Modèles **voxel / low-poly** construits en Parts ou MeshParts, palette limitée par modèle (3–4 couleurs + 1 couleur d'accent lumineuse, Neon).
- Chaque personnage/boss a des états : **Idle, Move, Ability**. Prévois-les dès la conception.
- Effets dans un **kit réutilisable** séparé du modèle : `ParticleEmitter`, `Beam`, `Trail`, anneaux, shockwave, tourbillon. Un effet = un module qu'on peut attacher à n'importe quel modèle.
- Garder un œil sur le nombre de parts et de particules (mobile).

---

## 7. Avant publication

- [ ] Icône du jeu + 3 à 5 **thumbnails** attractives (personnage, action, couleurs vives, texte court)
- [ ] Titre et description en anglais, avec mots-clés du genre
- [ ] Tutoriel testé par quelqu'un qui ne connaît pas le jeu
- [ ] UI testée sur petit téléphone, tablette, PC et manette
- [ ] Aucun texte en dur hors anglais ; traductions FR dans la table de localisation
- [ ] Achats testés en Studio (succès, annulation, déconnexion pendant l'achat)
- [ ] Sauvegarde des données vérifiée (leave/rejoin, serveur qui s'arrête)

---

## 8. Méthode de travail attendue

- Avant une UI : relire les sections 2–3, puis annoncer en une ligne les composants `UIKit` utilisés.
- Après une UI ou un modèle : faire une capture et la comparer aux refs **sur la qualité uniquement** (finition, relief, lisibilité, détails, effets). Si c'est en dessous, itérer avant de dire que c'est fini. Vérifier aussi que rien n'a été repris du thème d'une ref.
- Proposer des petites itérations plutôt qu'une refonte complète.
- Si un besoin n'est pas couvert par `UIKit`, ajouter un composant au module plutôt que de bricoler localement.
