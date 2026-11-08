# Idées à étudier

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

**Réalisé (2026-11-08, « vas-y rotonde »)** : `tools/studio/build_rotunda.luau` (à exécuter en mode Édition, idempotent) construit `Workspace.Rotunda` : mur d'enceinte de rayon 215 et de 58 de haut (soubassement d'or, frise turquoise, corniche d'or), 12 colonnes de marbre entre les musées (à 15°, 45°...), 12 fenêtres lumineuses turquoise derrière chaque musée, 24 bannières de cornaline, dôme à caissons bleu nuit avec nervures d'or et oculus (sommet à 119), lustre central et une PointLight. Éclairage intérieur réglé (ambiance bleu nuit, atmosphère coupée). 1 585 pièces, toutes ancrées ; seuls le mur et les colonnes ont une collision. Vérifié en Play (vue joueur) et en Édition (vue intérieure). **À faire** : Ctrl+S (le décor et l'éclairage vivent dans la place) ; surveiller la perf mobile (1 585 pièces, à regrouper en unions ou à réduire si besoin) ; décors supplémentaires (statues, plantes, sol de hall en marbre, ciel étoilé dans l'oculus).
