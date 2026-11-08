# Idées à étudier

Idées de l'utilisateur, pas encore décidées. Rien ici n'est dans le jeu. Avant de réaliser une idée structurante, lancer le skill `/conseil` (règle de CLAUDE.md) puis consigner le choix dans `docs/DECISIONS.md`.

## Enfermer toute la carte dans une grande galerie (2026-11-08, précisé par l'utilisateur)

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
