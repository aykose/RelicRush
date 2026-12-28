# Idées à étudier

> **État au 2026-12-24** : la rotonde est construite ; ses chiffres ci-dessous datent du 2026-11-08. L'éclairage a été refait depuis (`Config/Look`, `DECISIONS.md`).

Idées de l'utilisateur, pas encore décidées. Rien ici n'est dans le jeu. Avant de réaliser une idée structurante, lancer le skill `/conseil` (règle de CLAUDE.md) puis consigner le choix dans `docs/DECISIONS.md`.

## Enfermer toute la carte dans une grande galerie (2026-11-08, précisé par l'utilisateur) : FAIT, forme choisie = rotonde

**L'idée (de l'utilisateur)** : la disposition NE CHANGE PAS (11 musées + le musée des Services en cercle, tapis en anneau et Faille au centre). On ajoute une **enveloppe** : un grand bâtiment couvert, avec des décors, qui remplace le ciel. Le joueur ne voit plus le ciel, tout se passe à l'intérieur d'une immense galerie, pour une immersion maximale.

**Situation actuelle** : tout est en plein air sur la plaza (musées au rayon 150, tapis au rayon 55). Le décor vit dans la place Studio (Ctrl+S, pas dans git) ; scripts de construction dans `tools/studio/build_*.luau`.

**Ce que ça demande (à confirmer)** :
- Un mur d'enceinte continu au-delà du cercle des musées, un plafond ou une coupole au-dessus de tout, et un sol de hall (marbre, motif de la plaza).
- Éclairage intérieur à la place du ciel : lustres, verrières ou ciel peint, ambiance « déco costaud » (nuit, or, turquoise).
- Décors : colonnes, arches, frises, bannières, statues, plantes ; pièces modulaires modélisées dans Blender (mur, colonne, arche, élément de coupole), comme le guide le demande pour les bâtiments.
- Vérifier : la caméra du joueur ne traverse pas le plafond, le saut ne dépasse pas les murs, les portées de vol et d'alarme sont inchangées (les distances ne bougent pas).
- Performance mobile : surtout des pièces modulaires répétées ; surveiller le nombre de pièces et d'ombres.

**Pas besoin de `/conseil` pour le principe** (aucun système ne change), mais le style (rotonde ou grand hall rectangulaire, hauteur, coupole) mérite une maquette avant de construire.

**Suite possible** : maquette 3D de l'enveloppe dans Blender à l'échelle de la carte, puis test dans Studio (perf et lumière), puis décors.

**Réalisé (2026-11-08), refait en « musée classique en bois »** : `tools/studio/build_rotunda.luau` (à exécuter en mode Édition, idempotent) construit `Workspace.Rotunda`. Le premier jet (bleu nuit et or) a été jugé « très moche » par l'utilisateur ; refait en bois chaud avec un beau lustre et des rappels de musée Art déco.
- **Coque** : mur d'enceinte de rayon 215 et 58 de haut (boiseries de noyer et panneaux de chêne en bas, papier peint bordeaux au-dessus, chaise de laiton, corniche à gradins), 12 colonnes de bois cannelées à chapiteaux de laiton, 12 hautes fenêtres ambrées en plein cintre derrière les musées avec soleil de laiton, éventails déco au-dessus des colonnes, frise de carreaux verts et laiton.
- **Dôme** : caissons de noyer et de chêne, nervures de laiton, verrières ambrées dans les cinq anneaux du haut, lanterne et calotte de laiton (sommet à 119, lanterne jusqu'à 132).
- **Sol** : parquet en bandes concentriques avec filets de laiton, 24 rayons déco, couronne de lames autour du tapis.
- **Lustre** : chaîne, moyeu, trois couronnes à bras courbes, 54 bougies, 48 pendeloques de cristal, une PointLight chaude.
- **Rappels de musée** : 24 tableaux à cadre doré avec cartel et lampe, 24 appliques, 12 statues sur piédestaux de marbre (modèles de reliques Classiques et Égypte, textures d'atlas) entourées de plantes taillées et de bancs de velours, cordon de velours autour de la Faille, grande enseigne « RELIC RUSH · MUSÉE DES RELIQUES » côté spawn, plaques « Sign » des musées en bois avec cadre de laiton.
- **Musées** rhabillés (briques lilas → boiseries de chêne, sols en parquet, socles de marbre ivoire, laiton) ; faisceaux du tapis réduits (1,4 x 44, transparence 0,72) ; lumière chaude (ClockTime 15,5, ambiance brune, ColorCorrection, Bloom léger).
- **Chiffres** : ≈ 2 900 pièces dans la rotonde (toutes ancrées ; collision seulement pour les murs et colonnes), plus 48 pièces de cadres de plaques.
- **À faire** : Ctrl+S (le décor et l'éclairage vivent dans la place) ; mesurer la performance sur un vrai téléphone (si besoin : regrouper en unions, retirer les cannelures ou réduire le dôme) ; les toiles des tableaux sont des aplats simples (peintures plus riches plus tard) ; ciel étoilé dans l'oculus.

**v3 (2026-11-08)** : plafond relevé (mur 120, sommet du dôme ~189) pour laisser la place d'empiler des musées en étages ; 2 100 pièces au lieu de 2 900 ; couches du parquet espacées (anti z-fighting) ; ciel du skybox retiré (plus de bleu entre les dalles). Ctrl+S requis.
**Suite v3 (2026-11-08)** : 24 tableaux peints (7 images générées par `tools/art/gen_paintings.py`, décalques sur toiles, cadres ×1,9 à y=42) ; 12 bannières de velours sur les colonnes ; verrières en verre ambre doux ; sous-couche sombre du dôme ; enseigne d'entrée agrandie (×1,7, y=66). Environ 2 300 pièces au total, aucune ombre portée. Non testé en Play.

## Le Musée inversé (2026-12-28, idée de l'utilisateur) : seulement quand le jeu aura une vraie communauté

Gardé exprès comme grande nouveauté pour un jeu qui a percé (choix du propriétaire).
Une zone où tout est à l'envers, difficile à débloquer : la physique change, les reliques nulles donnent des choses énormes et les meilleures presque rien.
**Intérêt** : redonne une valeur aux reliques Communes, que tout le monde vend. **À trancher** : comment on y entre, ce qu'on y gagne, et comment éviter que les Communes deviennent la seule bonne stratégie. Lancer `/conseil` avant.
