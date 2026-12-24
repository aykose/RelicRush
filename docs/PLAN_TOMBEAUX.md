# Plan : les Tombeaux par Aile (option B) et le Gouffre habillé par Aile

> **État au 2026-12-24** : étapes 1 à 6 faites. Le seuil n'est plus un pourcentage de la couche du fond : ce sont 30 blocs du Noyau par joueur présent (70 % du Noyau au plus), ou l'ouverture forcée après 1 h. Reste l'étape 7 (test à plusieurs, images par seconde sur téléphone).

Écrit le 2026-12-20, après le /conseil sur les Fouilles. Choix du propriétaire : **option B**.
Les Fouilles ne s'ouvrent plus par la Faille. On y entre seulement par le **Tombeau**, au fond du Gouffre.
Une Fouille, c'est surtout **explorer et fouiller en équipe**, avec un **gardien court** à la fin.
Le combat n'est plus central.

## 1. Ce qui existe déjà (à réutiliser)

| Morceau | Où | État |
| --- | --- | --- |
| Ouverture du Tombeau : 35 % de la couche du fond creusée, ouvert 4 min, puis le Gouffre se rebouche | `PitService`, `Config/Pit.Tomb`, `TombUI` | joué en Play |
| Départ gratuit pendant le Tombeau, 1 par joueur et par ouverture, Gangue Légendaire+ si victoire | `ExpeditionLobbyService` (sorte `"tomb"`), `PitService.grantTombGangue` | joué en Play |
| 2 Fouilles avec arènes, ennemis, boss : Classique (3 arènes, Conservateur Fantôme) et Égypte | `Config/Digs`, `Config/Labyrinth`, `Config/Combat` | joué |
| Exploration : salles à fouiller, morceaux du tableau (3 par Fouille Classique), coffres, salle piégée | `Labyrinth.ClassicPlan`, `Labyrinth.Chests`, `Labyrinth.Trap` | joué |
| Relique spéciale si tous les morceaux sont trouvés (« Le Tableau », Épique, mutation x5) | `Digs.Classic.reward` | fait |
| Récompenses de fin : Fragments, caisse garantie, XP de Saison | `Crates.Rewards`, `Season` | fait |
| Site du Gouffre = moyenne des Ailes ; chacun reçoit les récompenses de SA propre Aile | `PitRules.siteForPlayers`, `PitService.playerSite` | fait le 2026-12-20 |
| PV des ennemis selon le nombre de joueurs en vie | `EnemyService`, `CombatRules.scaledHealth` | fait |

Le travail consiste donc surtout à **déplacer l'entrée**, **alléger le contenu** et **faire le ménage**.
On ne crée pas un nouveau donjon.

## 2. Comment ça se joue

1. **Le fond se rapproche.** La jauge du Gouffre monte avec la couche du fond. À 25 %, un message prévient tout le serveur :
   « Le Tombeau va bientôt s'ouvrir ».
2. **Le Tombeau s'ouvre.** La porte, toujours visible au fond, s'illumine (son, lumière, annonce, bandeau `TombUI`).
3. **On se regroupe à la porte.** On descend et on maintient l'invite « Entrer ». Un petit panneau montre l'équipe :
   « Tombeau des Pharaons · 2/4 · départ dans 12 s ». L'équipe part quand elle est pleine, ou après 20 s.
   Plusieurs équipes peuvent partir pendant les 4 min. Tout passe par le serveur, comme aujourd'hui.
4. **La Fouille dure environ 5 min** (avant : 5 à 8 min) :
   - 3 ou 4 salles à fouiller : morceaux de l'œuvre de l'Aile, coffres de Fragments ;
   - 1 salle piégée (existe déjà) ;
   - 1 salle à énigme d'équipe : 2 dalles à tenir en même temps pour ouvrir une porte. C'est nouveau, et simple pour des enfants ;
   - au plus **1 salle avec des ennemis** (avant : 3) ;
   - le **gardien** : un combat court (environ 45 s, une seule phase, attaques faciles à lire).
5. **Les récompenses :**
   - victoire : la Gangue Légendaire+ (déjà fait), plus la caisse et les Fragments habituels ;
   - tous les morceaux trouvés : la relique spéciale de l'Aile (1 par jour, comme « Le Tableau ») ;
   - défaite : des Fragments, comme aujourd'hui. Il faut que fouiller rapporte même sans gagner.

## 3. Un Tombeau par Aile

Le Tombeau qui s'ouvre est celui du **Site du Gouffre** (la moyenne des Ailes du serveur).
Chaque joueur reçoit les reliques de SA propre Aile.

| Aile | Tombeau | Contenu | Relique spéciale (morceaux) | Gardien (version courte) |
| --- | --- | --- | --- | --- |
| Classique (Rebirth 0) | Les Réserves du musée | arènes Classiques existantes | Le Tableau (existe) | Conservateur Fantôme |
| Égypte (Rebirth 10) | Le Tombeau des Pharaons | arènes Égypte existantes, salles à fouiller à ajouter | à créer (ex. masque ou sarcophage d'or) | boss Égypte actuel |
| Aztèque (plus tard) | Le Temple du Serpent | à construire | à créer | à créer |

Les données restent dans `Config/Digs` : on ajoute à chaque Fouille un champ `tomb` (nom, porte, ambiance).
Ajouter une Aile reste une affaire de lignes de config, plus ses arènes.

## 4. Ce que l'on retire de la Faille, et ce qui le remplace

Aucun de ces produits n'est en vente (ids à 0) : personne n'a payé, il n'y a rien à rembourser.

| Aujourd'hui (Faille) | Demain |
| --- | --- |
| Portail de la Faille dans la plaza, fenêtre de choix | retirés (À DÉCIDER, voir Q1) |
| Bouton « Caisses » de la fenêtre | déplacé dans la Boutique |
| Fouille gratuite du jour (raison de revenir chaque jour) | une quête du jour du Gouffre (ex. « creuse jusqu'à l'argile ») |
| Attente de 30 min, tickets de fouille (x5, pack de départ, récompense du jour) | supprimés ; dans les récompenses, les tickets deviennent des Fragments ou une caisse ; les tickets déjà en sauvegarde sont convertis en Fragments à la connexion |
| Pass « Fouilles Plus » (attente divisée par 2) | supprimé (À DÉCIDER, voir Q2) |
| « Trouver une équipe » (file anonyme) | regroupement à la porte du Tombeau |
| Étapes du tutoriel « Faille » et « Faille d'entraînement » (combat) | retirées ; le tutoriel finit sur creuser → restaurer → exposer ; une astuce explique le Tombeau quand il approche |
| Quête « fais une expédition » | remplacée par une quête du Gouffre (le Tombeau peut ne pas s'ouvrir pendant la session du joueur) |
| XP de Saison des expéditions | gardée pour les Tombeaux (victoire 250, défaite 100) |

Le code des Fouilles reste : on garde un interrupteur `Settings.Features.riftEntry = false`.
On peut rallumer la Faille en une ligne si les chiffres l'exigent.

## 5. Risque n°1 : un Tombeau trop rare sur un petit serveur

Aujourd'hui, il faut que le serveur creuse 35 % de la couche du fond. Avec 2 ou 3 joueurs, ça peut prendre des heures.

- **Le seuil baisse avec le nombre de joueurs**, par exemple 35 % à 8 joueurs ou plus, et environ 12 % pour un joueur seul.
  C'est une fonction pure dans `PitRules`, testée par Lune.
- **Une attente maximale** : si le Tombeau ne s'est pas ouvert après 40 min, la terre tremble, la porte s'ouvre quand même,
  et on l'annonce au serveur.
- **On le mesure avant de choisir les chiffres** : `tools/lune/sim_economy.luau` simule le temps moyen d'ouverture
  avec 1, 4 et 11 joueurs. Cible : environ 20 à 40 min.

## 6. Performance

- Le pic : jusqu'à 11 joueurs peuvent partir pendant les 4 min, donc 3 équipes. Le pool de 3 arènes par Fouille suffit.
  On décale chaque départ de 2 s pour étaler la création des arènes.
- Moins d'ennemis (1 salle au lieu de 3, gardien court) : moins d'IA et de RemoteEvents de combat.
- À mesurer avec 2 comptes et sur iPhone : le temps serveur par image au départ, et les FPS pendant le rebouchage du Gouffre.

## 7. Le Gouffre habillé par Aile (à garder en tête, phase 5)

Aujourd'hui, le Site change seulement la couleur des blocs (SmoothPlastic) et le nom des couches.
Le but : en descendant, on sent qu'on est dans le Gouffre de cette Aile. Tout reste dans les données de `Config/Pit.Sites`
(un nouveau champ `look`), lu par le client (`PitView`) :

| Élément | Classique | Égypte | Aztèque (plus tard) |
| --- | --- | --- | --- |
| Matière des blocs, par couche | terre, argile, pierre, marbre, obsidienne, cristal | sable, calcaire, grès, granit rose, lapis, or | latérite, pierre moussue, jade, basalte, or |
| Texture | `MaterialVariant` (MaterialService) : une texture par couche, simple et « Roblox » (gros motifs, peu de détails) | | |
| Blocs spéciaux | veine d'or, coffre enfoui | veine de lapis, jarre canope | veine de jade, idole |
| Décor du bord | rebord en laiton, lanternes (existe) | obélisques, torches, frise de hiéroglyphes | lianes, têtes de serpent en pierre |
| Effets | poussière grise | sable qui coule des bords, poussière dorée | lucioles, gouttes d'eau |
| Sons | coup sur la pierre, ambiance de musée | coup sur le sable, vent, ambiance de désert | coup sur la pierre, jungle |
| Porte du Tombeau | porte de réserve à moulures | porte de pyramide à cartouche | bouche de serpent |
| Lumière dans le Gouffre | chaude | dorée | verte |

Règles :
- Le décor de chaque Site est un modèle (`ReplicatedStorage.PitDecor.<Site>`), remplacé côté client au rebouchage.
- Les modèles sont faits dans Blender, dans le style « plus Roblox » que veut le propriétaire.
- Peu de particules, des textures légères : on vérifie les FPS sur iPhone.
- Les sons passent par `Config/Sounds`, avec la nouvelle API audio de Roblox (AudioPlayer) pour les nouveaux sons.

## 8. Les étapes (un commit par étape, testée en Play et sur iPhone)

| # | Étape | Contenu | Durée estimée |
| --- | --- | --- | --- |
| 1 | Entrée par le Tombeau | porte au fond, regroupement et départ à la porte, interrupteur `riftEntry`, Faille retirée, Caisses dans la Boutique | 1 à 2 jours |
| 2 | Ménage (FAIT le 2026-12-21) | tickets, fouille du jour, Fouilles Plus, quêtes, tutoriel sans Faille, conversion des tickets en sauvegarde | 1 jour |
| 3 | Fréquence du Tombeau (FAIT le 2026-12-21 : `tools/lune/sim_tomb.luau`, puis couche Noyau : 30 blocs par joueur, environ 26 à 31 min, voir DECISIONS) | seuil selon le nombre de joueurs, attente maximale, simulation, message « bientôt » | 0,5 jour |
| 4 | Tombeau Classique en mode B | 1 salle d'ennemis au lieu de 3, salle à énigme (dalles), gardien court, 5 min | 2 à 3 jours |
| 5 | Gouffre habillé, Classique et Égypte (FAIT le 2026-12-21 : 5a matières, lumière, poussière ; 5b décor du bord ; 5c sons ; 5d porte) | champ `look`, MaterialVariants, décor du bord, effets, sons, porte | 2 à 3 jours, plus Blender |
| 6 | Tombeau des Pharaons en mode B (FAIT le 2026-12-21 : Le Sarcophage d'or) | salles à fouiller, relique spéciale, gardien court | 2 jours |
| 7 | Test à 2 comptes, équilibrage | fréquence réelle, récompenses, FPS iPhone | 0,5 jour |

L'étape 5 est indépendante : on peut la faire avant ou en parallèle.

## 9. Décisions du propriétaire (2026-12-20)

- **Q1.** Le portail de la Faille est **retiré** de la plaza.
- **Q2.** Le pass « Fouilles Plus » est **supprimé**.
- **Q3.** Une Fouille = **1 salle d'ennemis au plus + un gardien court**.
- **Q4.** Ouverture forcée du Tombeau après **1 h** sans ouverture : ça fait un événement régulier, comme la Nuit des Voleurs.
