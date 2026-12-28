# Planning des prochaines mises à jour

Demandé par le propriétaire le 2026-12-27. Rythme : **une mise à jour chaque samedi**, une nouvelle Aile toutes les 3 semaines environ.
« Sorti » = publié, testé sur iPhone, validé par lui.

## Vue d'ensemble

| Date | Mise à jour | Contenu |
| --- | --- | --- |
| jeudi 31 décembre | **Event Nouvel An** (jusqu'au dimanche 10 janvier) | boosts, Route de Minuit, film de minuit ; à publier le 30 ; publié avec les corrections du 27/12 |
| **dimanche 3 janvier** | **Échange entre joueurs** (date ANNONCÉE dans le film de minuit : elle ne peut plus glisser) | déjà codé et testé à deux, coupé ; fenêtre à refaire au nouveau style ; test à deux joueurs |
| à partir du mardi 29 décembre | **Pub** : 10 € par jour, 10 jours (avancée le 28/12, pour que l'event tombe pendant) | le propriétaire envoie les chiffres, Claude les analyse |
| **dimanche 10 janvier** | **Les Clubs** (date ANNONCÉE dans le film) | équipes de 30 max, objectif de la semaine, bonus quand on joue ensemble (Fouilles) ; seules les règles pures existent (`ClubRules`) ; corrections vues avec la pub |
| samedi 16 janvier | **Aile Aztèque** (le film montre seulement l'œil et la date : ne pas dire que c'est une Aile) | site du Gouffre, reliques, mutations, Tombeau, gardien, relique spéciale |
| samedi 23 janvier | **Event 2** (idée : la Grande Ruée, à valider) | objectif commun du serveur : blocs cassés ensemble, récompense pour tous |
| samedi 30 janvier | Petite mise à jour | équilibrage et corrections d'après les statistiques, codes |
| samedi 6 février | **Aile Préhistoire** | même contenu que l'Aztèque |
| samedi 13 février | Event 3 (idée : Saint-Valentin, bonus entre amis, à valider) | |

## Funnels

Faits le 28 décembre, avancés avec les pubs : `docs/FUNNELS.md`. Reste celui de l'event.

## Décisions prises
- La mise à jour graphique du 2 janvier est retirée : déjà faite et publiée le 28/12 (2026-12-28).
- Aile 3 = Aztèque, Aile 4 = Préhistoire (2026-12-27). `Config/Wings` est à changer : l'Aztèque y est au Rebirth 40, la Préhistoire au Rebirth 20.

## À décider
- Rebirth demandé par l'Aile Aztèque : au Rebirth 20, presque aucun joueur arrivé avec la pub ne la verra en janvier.
- Contenu des events 2 et 3.
- Clubs : contenu exact des bonus et de l'objectif (avec `/conseil`).
