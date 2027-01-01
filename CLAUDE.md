# Relic Rush : brief pour Claude Code

Jeu Roblox (titre de travail). Tycoon passif + PvP léger + collection. Mobile d'abord, tout public, EN + FR.
Tu travailles dans Roblox Studio via le MCP. Écris du Luau propre, les données dans des modules de config, jamais en dur dans la logique.

## Pitch

Creuse le Gouffre, déterre des reliques, restaure-les, expose-les dans ton musée : elles rapportent des pièces par seconde, qui paient de meilleurs outils. Rebirth pour un bonus permanent, nouvelles Ailes (mondes) par MAJ.

## État actuel (2026-12-24) : cette section PRIME sur le reste du brief

Le jeu a été refondu le 2026-12-19 (`docs/REFONTE_2026-12-19.md`). Les sections « Serveur et carte » à « Première demande » ci-dessous sont le brief d'ORIGINE, gardé pour l'intention. Les vraies valeurs sont dans `src/shared/Config/`.
- **Cœur du jeu** : le Gouffre (fouille partagée) et l'Atelier de restauration. Le tapis est devenu le Bazar : une offre toutes les 20 s.
- **Fouilles** : on y entre seulement par le Tombeau, au fond du Gouffre. Plus de portail, de tickets, d'attente ni de pass « Fouilles Plus ».
- **Vol** : seulement pendant la Nuit des Voleurs, 4 min par heure (hh:30 UTC).
- **Musée** : jusqu'à 6 étages et 36 vitrines, plus une Réserve sans revenu, jamais volée.
- **Rebirth** : on garde Épique et plus du Rebirth 1 au 4, Légendaire et plus ensuite.
- **Mutations** : par Aile (`Config/Mutations`), mêmes chances et multiplicateurs que le brief.
- **Ailes** : Classique et Égypte jouables, Aile Secrète ; la 3e reste à faire.
- **Marché** actif ; **échange direct** codé mais coupé ; **Clubs** codés mais coupés (`Features.clubs`, 10 janvier).
- **Où lire** : `docs/README.md` dit quels documents sont à jour et lesquels sont des archives.

## Règles non négociables (architecture)

- Tout est validé côté serveur : pièces, achats, vols, échanges, Rebirth. Le client n'envoie que des intentions (RemoteEvent) et reçoit l'état.
- Sauvegarde : une table par joueur, verrou de session (pattern ProfileStore ou équivalent), autosave toutes les 60 s et à la sortie. Ne jamais perdre une relique.
- Reliques, mutations, Ailes, produits = tables de données (ModuleScript). Ajouter une Aile = ajouter des lignes.
- UI mobile d'abord : gros boutons, un pouce, textes lisibles.
- Textes localisés EN/FR dès le départ (table de traductions, pas de string en dur).
- Caisses payantes : afficher toutes les issues avec leurs chances réelles (somme 100 %) avant achat. Appeler `PolicyService:GetPolicyInfoForPlayerAsync()` ; si `ArePaidRandomItemsRestricted`, proposer un achat direct au prix de la valeur attendue ou une version gratuite. Si `IsPaidItemTradingAllowed` est faux, bloquer l'échange des objets payants.

## Serveur et carte

- 11 joueurs max. Plaza centrale (Grand Hall) : tapis roulant en anneau avec le Portail des Fouilles en son centre. Les Services du musée (Boutique, Catalogue, Pass de Saison, Autel de Rebirth, plus tard borne d'Échange) sont dans le 12e musée, transformé en lieu de services.
- 12 musées en cercle (11 pour les joueurs, 1 pour les Services). Chacun des 11 : porte vers la plaza, 6 vitrines au départ (max 30), panneau de sécurité, salle de coffres (vitrines verrouillées).
- Spawn du joueur dans son musée, 90 s de protection à l'arrivée. Bouton « Maison » pour se téléporter.
- Matchmaking par niveau de Rebirth.

## Tapis et reliques

Une relique toutes les 6 s au début du tapis, ~40 s de trajet (~7 visibles). Premier à acheter la prend. Annonce serveur pour Divine et Secrète.

| Rareté | Chance | Revenu/s | Prix | ROI |
| --- | --- | --- | --- | --- |
| Commune | 54 % | 2 | 250 | 125 s |
| Peu commune | 25 % | 8 | 1 200 | 150 s |
| Rare | 12 % | 30 | 5 500 | 183 s |
| Épique | 5,5 % | 120 | 25 000 | 208 s |
| Légendaire | 2,5 % | 500 | 120 000 | 240 s |
| Mythique | 0,8 % | 2 500 | 700 000 | 280 s |
| Divine | 0,17 % | 15 000 | 5 000 000 | 333 s |
| Secrète | 0,03 % | 100 000 | 40 000 000 | 400 s |

Mutations (indépendantes de la rareté) : Dorée 5 % (×2), Maudite 2 % (×3), Du Vide 0,5 % (×6), Arc-en-ciel 0,1 % (×10). Mutations d'événement annuelles (Gelée, Citrouille). Les chances sont modifiables par des boosts de chance (affichés en chiffres).

Revenu hors ligne : plafond 2 h (8 h avec le pass).

## Vol et défense

- Vitrine ouverte : revenu 100 %, volable. Vitrine verrouillée : revenu 50 %, jamais volable.
- Vol : maintenir 3 s devant une vitrine ouverte sans alarme active. Le voleur porte la relique (vitesse -20 %) et a 90 s pour la ramener à son musée.
- Défense : la victime est prévenue et a un filet. Toucher le voleur rend la relique et l'étourdit 3 s. Lasers, caméras (silhouette du voleur), chien de garde, pièges au sol, améliorables avec des pièces.
- Anti-grief : max 3 vols par voleur toutes les 10 min ; 3 min de protection après avoir été volé ; aucun vol sur un joueur avec moins de 10 min de jeu cumulées.
- Alarme : bouclier de 60 s, prix proportionnel au revenu, recharge gratuite toutes les 20 min.

## Rebirth

Seuil : 700 000 pièces au Rebirth 1, puis une table par niveau (Config/Rebirth, durées visées par chapitre) ; chaque niveau exige aussi des reliques précises, gardées. Chaque Rebirth : +8 % de revenu permanent, +2 vitrines, un cosmétique. Reset des pièces et des reliques jusqu'à Épique ; on garde Légendaire et plus, le Codex et les cosmétiques.

## Systèmes sociaux et rétention

- Bonus d'amis : +10 % de revenu par ami présent dans le serveur, max +50 %.
- Événements serveur toutes les 30 min : pluie de météorites (chance ×2, 5 min), Heure Dorée (revenu ×2), Cambriolage général (vols sans délai de protection).
- Codex : chaque set de 8 reliques = +5 % de revenu permanent.
- Quêtes : 3 quotidiennes, récompense de connexion sur 7 jours, classement hebdomadaire.
- Échange 1 contre 1 (MAJ 3) : confirmation retardée de 5 s, historique, pas d'échange de pièces.
- Guildes de 30 max avec objectif hebdomadaire.

## Monétisation (prix de départ, en Robux)

Game passes : Revenu ×2 (499), Vitrines +6 (299), Coffres +3 (249), Hors ligne 8 h (349), Vitesse +20 % (149), Fouilles Plus (349), VIP (799, revenu ×1,25).
Produits répétables : Potion de chance 15 min / 1 h (49 / 149), Alarme instantanée (25, max 3 par heure), Pack de pièces S/M/L (99 / 249 / 699, montant en minutes de revenu), Tickets de fouille ×5 (99).
Caisses de reliques (99 à 299, chances affichées). Pass de Saison premium (399, 60 paliers, saisons de 8 semaines). Abonnement Conservateur Plus (449 par mois). Serveur privé (200 par mois). Cosmétiques (49 à 999) avec boutique tournante hebdomadaire.
Ne jamais vendre d'immunité au vol.

## MVP (8 semaines), dans cet ordre

1. Boucle : tapis, achat, vitrine, revenu par seconde, sauvegarde. Test : un ami joue 10 min sans explication.
2. Musée complet : vol, alarme, filet, vitrines verrouillées, sécurité de base. Test : vol et défense à 11 joueurs, sans triche possible côté client.
3. Rebirth, tutoriel (première relique offerte, premier vol guidé), UI mobile, FR/EN. Test : Rebirth 1 atteint en 30 à 40 min.
4. Game passes, produits, caisses avec chances, contrôles `PolicyService`.
5. Bêta fermée (Discord), équilibrage, icône et miniatures.

Hors MVP : Fouilles coop (MAJ 2), Échange et Guildes (MAJ 3), Aile 2 « Abysses » (mois 3), Aile 3 « Cosmos » (mois 6).

## Fouilles (MAJ 2, pour mémoire)

Expéditions de 4 joueurs, 8 min : creuser (mini-jeu), courtes vagues, boss Gardien. Récompenses : Fragments et Caisses. 1 gratuite par jour, puis cooldown de 30 min ou ticket.

## Première demande à Claude Code

Crée l'arborescence du projet (ServerScriptService, ReplicatedStorage/Config, StarterGui), les modules de config (Relics, Mutations, Wings, Products), et le prototype de l'étape 1 : tapis, achat serveur-autoritaire, vitrines, revenu par seconde et sauvegarde. Explique-moi chaque module avant d'écrire le suivant.

## Règles de travail
- Lis `docs/STYLE_GUIDE.md` avant toute UI, icône, map, modèle ou nouvelle Aile : c'est LA fiche de style (2026-12-27), prioritaire sur `ROBLOX_STYLE_GUIDE.md` et les skills.
- Avant TOUTE UI (écran, bouton, bandeau, icône, texte affiché), charge le skill `relicrush-ui` pour ses règles techniques et suis sa checklist jusqu'au bout (Play + simulateur iPhone). Les autres skills d'UI du dossier ne sont que des références.
- Les scripts se modifient uniquement dans les fichiers de src/ (Rojo est la source de vérité). Ne jamais éditer un script via le MCP Studio.
- Le MCP Studio sert à lire l'état, lire la console, placer des objets et construire dans Workspace.
- Blender (MCP) sert aux modèles ; exporter en FBX ou GLB, puis importer dans Studio.
- Commits git petits et fréquents, un par fonctionnalité.

## Décisions
Avant toute décision structurante (nouveau système, changement d'économie ou de prix, choix d'architecture, nouvel achat Robux), lance le skill /conseil et attends mon choix. Pas pour les détails mineurs.

## Écarts assumés par rapport au brief (détail et raisons dans docs/DECISIONS.md)
- Vitrines : 36 au maximum (musée à étages), pas 30.
- Passes de revenu : « Revenus doublés » supprimé ; le VIP (799) donne +50 % de revenu, ajouté au bonus de Rebirth (pas ×1,25).
- Événements de serveur : un par heure en alternance (Heure Dorée, pluie de météorites ×3), pas toutes les 30 min. Cambriolage général abandonné, prime de capture non faite.
- Revenu hors ligne : 1,5 h au Rebirth 0, +0,05 h par Rebirth jusqu'à 2 h ; 8 h avec le pass.
- Le pass Vitesse est coupé près du tapis (aucun avantage sur l'achat disputé).
- Fouilles : une par Aile (Classique, Égypte), par le Tombeau.
- Dépôt GitHub public (aykose/RelicRush), dépôt de présentation : aucun secret dedans ; le décor de la carte vit dans la place Studio, à sauvegarder à part (.rbxl).
