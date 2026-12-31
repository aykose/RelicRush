# Entonnoirs (funnels) : lire les statistiques

Code : `Config/Funnels` (étapes), `FunnelRules` (règles), `FunnelService` (envoi). Ajouté le 2026-12-28, avant les pubs.
Où : create.roblox.com > Creations > Relic Rush > Analytics > **Funnel events** et **Custom events**. Il faut environ 24 h avant les premiers graphiques. Studio n'envoie rien.

| Entonnoir | Question | Étapes |
| --- | --- | --- |
| Onboarding | Où les nouveaux abandonnent le tutoriel ? | arrivée, bienvenue, cadeau, creuser, déposer, révéler, fin |
| Progression | Jusqu'où va un joueur ? | 1, 3, 10 reliques restaurées, amélioration, 25 % et 100 % des pièces, Rebirth 1, 2, 3, 5, 10, 20 |
| DigLoop | La boucle du Gouffre est-elle finie ? | bloc cassé, Gangue trouvée, déposée, relique révélée |
| RobuxPurchase | Où perd-on les acheteurs ? | fenêtre ouverte, article touché, fenêtre Roblox, acheté |
| Rebirth | Qu'est-ce qui bloque un niveau ? | niveau commencé, fenêtre ouverte, conditions remplies, fait |
| Tomb | Qui va au Tombeau et qui gagne ? | ouvert, porte passée, Fouille commencée, boss, victoire |
| Crates | Les caisses sont-elles comprises ? | fenêtre ouverte, caisse possédée, caisse ouverte |
| NewYear | La Route de Minuit donne-t-elle envie ? | présent pendant l'event, fenêtre ouverte, paliers 1 à 5 pris |
| DailyQuests | Les quêtes sont-elles faites ? | reçues, une finie, une réclamée, toutes réclamées |

Événements en plus : `LeftGame` (minutes jouées, étape du tutoriel, lieu, Rebirth au moment du départ), `WindowOpened` (fenêtres découvertes), `RobuxItemTapped` (articles qui attirent), `TutorialSkipped`, `GoalDone` (objectif réussi, champ « Goal - nom »), `NightPlaced` et `NightOpened` (Gangue de nuit : posée, ouverte ; la valeur est le numéro), `GuideShown` (bouton présenté ; champs « Button - g_… » et « Answer - touched, later ou timeout »).

- Limite Roblox : 10 entonnoirs. tous utilisés (accueil compris). Après l'event, retirer `NewYear` avant d'en ajouter un.
- Depuis la version du 2026-12-31, l'étape « gift » passe toute seule : elle est égale à « welcome ». « Passer » n'apparaît qu'après 20 s : comparer avant et après cette date.
- Ne jamais renuméroter une étape publiée : ajouter à la fin.
- Une étape sautée est validée d'office par Roblox. « Passer » dans le tutoriel compte donc comme une étape faite : comparer avec `TutorialSkipped`.
- Depuis la mise à jour « rétention » (codée le 2026-12-31) : la première Gangue est déjà ouverte, donc « déposer » et « révéler » arrivent ensemble. Comparer surtout « Gangue trouvée » → « déposée », puis `NightPlaced` → `NightOpened` (qui revient).
