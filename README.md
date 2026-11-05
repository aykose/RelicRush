# Relic Rush

Jeu Roblox (titre de travail) : tycoon passif, PvP léger et collection. Le brief complet est dans `CLAUDE.md`.

## État

L'étape 1 du MVP est en place : tapis partagé, achat validé par le serveur, musées visibles, revenu par seconde, sauvegarde
(ProfileStore), revenu hors ligne, annonces Divine et Secrète, vente de reliques, bouton Maison, FR et EN.
Pas encore testé avec plusieurs joueurs ni sur un vrai téléphone.

À lire : `docs/ARCHITECTURE.md` (modules, flux d'achat, invariants de sécurité) et `docs/DECISIONS.md` (chaque décision,
les avis du conseil, ce qui ferait changer d'avis, et les décisions à relire).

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

`bash tools/check.sh` : format (StyLua), lint (selene) et la règle « seul EconomyService écrit les pièces ».

Tests : `tools/studio/run_tests.luau` (≈610 vérifications : cohérence des configs, traductions, formules, tirages, économie, carte, Rebirth, tutoriel, matchmaking, boutique).
À exécuter pendant une session Play, côté serveur (par exemple avec l'outil execute_luau en mode Server) : le mode édition garde
les modules en cache et donnerait des résultats périmés.

## Règles de travail

Les scripts se modifient uniquement dans `src/` (Rojo est la source de vérité). Commits petits, un par fonctionnalité. Voir
`CLAUDE.md`.

## Contenu tiers

ProfileStore (Apache 2.0), copie non modifiée : voir `THIRD_PARTY.md`.
