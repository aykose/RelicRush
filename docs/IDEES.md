# Idées à étudier

Idées de l'utilisateur, pas encore décidées. Rien ici n'est dans le jeu. Avant de réaliser une idée structurante, lancer le skill `/conseil` (règle de CLAUDE.md) puis consigner le choix dans `docs/DECISIONS.md`.

## Une seule énorme galerie pour tous les musées (2026-11-08)

**L'idée (de l'utilisateur)** : au lieu de 11 musées séparés disposés en cercle autour de la plaza à ciel ouvert, tout est à l'intérieur d'**un seul grand bâtiment** (une énorme galerie), pour que l'immersion soit maximale.

**Situation actuelle (pour mémoire)** : 11 musées de joueurs + le musée des Services en cercle (rayon 150), tapis en anneau (rayon 55) avec la Faille au centre, le tout dehors sur la plaza. Le décor vit dans la place Studio (Ctrl+S, pas dans git) ; scripts de construction dans `tools/studio/build_*.luau`.

**Questions à trancher avec `/conseil`** :
- Forme du bâtiment : grande rotonde (le cercle actuel devient une salle ronde sous une coupole), ou couloirs et galeries en étoile autour d'un hall central ?
- Les musées gardent-ils leur porte vers le hall (le Grand Hall = plaza couverte) ou deviennent-ils des ailes ouvertes sur le hall ?
- Plafond et lumière : intérieur éclairé (verrières, lustres) ; effet sur la perf mobile, les ombres et l'ambiance (le style « déco costaud » s'y prête bien).
- Vol et défense : les distances et les lignes de vue changent (portées de vol, alarme, caméras) ; à revérifier avec `docs/TEST_VOL.md`.
- Performance : un grand intérieur sans `StreamingEnabled` pèse sur mobile ; prévoir un plan de découpe en salles.
- Les 3D des reliques (aura, plaques) et les plaques des menus restent valables ; le tapis et la Faille restent au centre.
- Les Ailes futures (Abysses, Cosmos) : nouvelles ailes du même bâtiment ou autres bâtiments ?

**Suite possible** : maquette 3D du bâtiment dans Blender (gabarit à l'échelle des musées actuels), puis test de perf dans Studio, avant de toucher à la carte réelle.
