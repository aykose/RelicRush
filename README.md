# Relic Rush

Jeu Roblox (titre de travail) : tycoon passif, PvP léger et collection. Le brief complet est dans `CLAUDE.md`.

## État (2026-12-08)

Le jeu est jouable de bout en bout en Studio ; pas encore testé à 11 joueurs ni sur un vrai téléphone.

En place : tapis partagé et achat validé par le serveur, musées à étages (jusqu'à 36 vitrines), revenu par seconde et hors ligne,
vente et remplacement de reliques, vol avec filet, alarme et améliorations de sécurité, salle de coffres, Rebirth (table par
niveau, reliques exigées), Catalogue, tutoriel, quêtes quotidiennes, récompense de connexion, Pass de Saison, événements de
serveur, Fouilles (une par Aile : Classique et Égypte, avec ennemis et boss), caisses avec pitié et contrôles `PolicyService`,
boutique Robux (passes, packs, produits), matchmaking par niveau de Rebirth, sauvegarde ProfileStore, EN et FR.

Reste à faire : bêta fermée et mesures (rétention, durée du Rebirth 1, performance mobile), Aile 3, Échange et Guildes.

À lire : `docs/ARCHITECTURE.md` (modules, flux d'achat, invariants de sécurité) et `docs/DECISIONS.md` (chaque décision,
les avis du conseil, ce qui ferait changer d'avis). Écarts assumés par rapport au brief : section « Écarts » de `CLAUDE.md`.

## Lancer

1. Installer les outils : `rokit install` (Rojo, selene, StyLua).
2. Dans ce dossier : `rojo serve`, puis dans Studio ouvrir la place et cliquer sur **Connect** dans le plugin Rojo.
3. Activer **Game Settings > Sécurité > Autoriser Studio à accéder aux services API** pour tester la sauvegarde. En Studio, les
   données vont dans le DataStore `PlayerData_v2_Studio_<heure>` (profil vierge à chaque Play : `Settings.Dev.freshStudioProfile`) (jamais dans les vraies sauvegardes).
4. Régler le nombre maximum de joueurs à **11** (Game Settings > Places) : 11 musées de joueurs + 1 musée de Services.
5. Jouer (Play). Pour tester à plusieurs, utiliser l'onglet Test de Studio.

Le décor (tapis en anneau, Faille au centre, 12 musées dont 1 pour les Services) vit dans la place Studio, pas dans git. S'il manque, coller dans la barre de commande de Studio, dans cet ordre : `tools/studio/build_museums.luau` (rayon 150, le dernier musée devient les Services), `tools/studio/build_conveyor.luau` (anneau, rayon 55) puis
`tools/studio/build_portal.luau` (Faille au centre, agrandie). **Ctrl+S ensuite** : le décor n'est pas dans git (Studio ne l'exporte pas depuis un script : sauvegarder aussi une copie de la place).

## Vérifier avant un commit

`bash tools/check.sh` : format (StyLua), lint (selene) et les règles « seul EconomyService écrit les pièces, FragmentService les Fragments, CrateService les caisses ».
Pour qu'il tourne à chaque commit : `git config core.hooksPath tools/hooks` (une fois par clone).

Tests : `tools/studio/run_tests.luau` (plus de 600 vérifications : cohérence des configs, traductions, formules, tirages, économie, carte, Rebirth, tutoriel, matchmaking, boutique).
À exécuter pendant une session Play, côté serveur (par exemple avec l'outil execute_luau en mode Server) : le mode édition garde
les modules en cache et donnerait des résultats périmés.

## Règles de travail

Les scripts se modifient uniquement dans `src/` (Rojo est la source de vérité). Commits petits, un par fonctionnalité. Voir
`CLAUDE.md`.

## Contenu tiers

ProfileStore (Apache 2.0), copie non modifiée : voir `THIRD_PARTY.md`.
