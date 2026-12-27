# Planning des prochaines mises à jour

Demandé par le propriétaire le 2026-12-27. Rythme : **une mise à jour chaque samedi**, une nouvelle Aile toutes les 3 semaines environ.
« Sorti » = publié, testé sur iPhone, validé par lui.

## Vue d'ensemble

| Date | Mise à jour | Contenu |
| --- | --- | --- |
| jeudi 31 décembre | **Event Nouvel An** (jusqu'au dimanche 10 janvier) | boosts, codes, décor léger ; publié avec les corrections du 27/12 |
| **samedi 2 janvier** | **MISE À JOUR GRAPHIQUE COMPLÈTE** (date limite : avant le dimanche 3) | UI/UX, 3D, actions du personnage, funnels |
| lundi 4 → mercredi 13 janvier | **Pub** : 10 € par jour, 10 jours | le propriétaire envoie les chiffres, Claude les analyse |
| samedi 9 janvier | **Échange entre joueurs** | déjà codé et testé à deux, coupé ; fenêtre à refaire au nouveau style ; corrections vues avec la pub |
| samedi 16 janvier | **Aile Aztèque** | site du Gouffre, reliques, mutations, Tombeau, gardien, relique spéciale |
| samedi 23 janvier | **Event 2** (idée : la Grande Ruée, à valider) | objectif commun du serveur : blocs cassés ensemble, récompense pour tous |
| samedi 30 janvier | Petite mise à jour | équilibrage et corrections d'après les statistiques, codes |
| samedi 6 février | **Aile Préhistoire** | même contenu que l'Aztèque |
| samedi 13 février | Event 3 (idée : Saint-Valentin, bonus entre amis, à valider) | |

## Semaine graphique, jour par jour

Ordre : le plus vu par un nouveau joueur d'abord. Chaque étape est montrée en images et validée avant la suivante.

| Jour | Travail |
| --- | --- |
| dim. 27 | UI : planche de style (couleurs, boutons, fenêtres, textes) à valider, puis écran de jeu |
| lun. 28 | UI : fenêtres (Boutique, Catalogue, Réserve, Marché, Améliorations, Rebirth, Quêtes, Saison, Caisses, Tombeau) : **déjà faites le 27** (`27524dd`, `1e04255`) ; reste des petits défauts, puis la fiche de style unique |
| mar. 29 | 3D : musées des joueurs, rotonde, guichets ; animation de la pioche et des autres actions du personnage |
| mer. 30 | 3D : Gouffre et ambiance (lumière, particules, sons) ; préparation de l'event Nouvel An |
| jeu. 31 | Sortie de l'event ; 3D : Fouilles (Classique et Égypte) |
| ven. 1 | 3D : reliques (56), les plus faibles d'abord ; funnels |
| sam. 2 | Test complet sur iPhone, corrections, publication |

**Si le temps manque** : on sort samedi ce qui est validé. Ce qui peut glisser au samedi 9 : les reliques déjà correctes et les Fouilles.
Ce qui ne glisse pas : l'écran de jeu, les fenêtres, le musée, la pioche, les funnels (sans eux la pub n'apprend rien).

## Funnels (à coder le 1er janvier, pas avant)

But : savoir combien de joueurs font chaque action, et où ils s'arrêtent. Existe déjà : `AnalyticsHub` et le funnel des étapes du tutoriel.
À ajouter : première Gangue, première relique exposée, première amélioration, premier Rebirth, ouverture de chaque fenêtre, parcours d'achat en
Robux (boutique ouverte → objet touché → achat fini), entrée et fin de Tombeau, participation aux events.

## Décisions prises
- Aile 3 = Aztèque, Aile 4 = Préhistoire (2026-12-27). `Config/Wings` est à changer : l'Aztèque y est au Rebirth 40, la Préhistoire au Rebirth 20.

## À décider
- Rebirth demandé par l'Aile Aztèque : au Rebirth 20, presque aucun joueur arrivé avec la pub ne la verra en janvier.
- Contenu des events 2 et 3.
- Plus tard, sans date : Clubs.
