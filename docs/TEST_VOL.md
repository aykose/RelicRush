# Test du vol à deux joueurs

Le vol a été testé avec deux clients simulés le 2026-12-23 (`tools/studio/duo_steal_server.luau`, 15 vérifications sur 15). Il reste à le jouer avec deux vrais joueurs : c'est le but de cette liste.

Depuis la refonte, le vol n'est permis que pendant la **Nuit des Voleurs** (4 min par heure, à hh:30 UTC).

## Préparation

1. `rojo serve` lancé, plugin connecté, **Autoriser Studio à accéder aux services API** activé.
2. Pour ne pas attendre, baisser temporairement dans `src/shared/Config/Settings.luau` (NE PAS COMMITER) :
   `Steal.arrivalProtection = 0` et `Steal.newPlayerMinutes = 0`.
3. Profils de test : chaque Play dans Studio repart d'un profil vierge (`Settings.Dev.freshStudioProfile`), séparé des vraies sauvegardes.
   Pour voler hors de la Nuit, mettre temporairement `Settings.Features.heistNight = false`, sans commiter.
4. Studio > onglet Test > **Clients and Servers** : 2 joueurs, « Start ». Fenêtre 1 = voleur, fenêtre 2 = victime.

## Scénarios (cocher au fur et à mesure)

Victime (J2)
- [ ] Achète une relique sur le tapis, elle apparaît en vitrine ouverte, le revenu monte.

Vol réussi (J1 voleur)
- [ ] J1 se place devant la vitrine de J2 (à moins de 8 studs).
- [ ] Maintien 3 s : barre de progression visible, relique prise, J1 ralenti (-20 %).
- [ ] J2 reçoit l'alerte, voit le voleur, le bouton Filet apparaît.
- [ ] J1 rentre dans son musée avant 90 s : la relique passe chez J1, disparaît chez J2, une seule fois.
- [ ] J2 est protégé 3 min ensuite : un second maintien de J1 est refusé avec un message.

Défense
- [ ] J2 touche J1 avec le filet pendant le port : relique rendue, J1 étourdi 3 s.
- [ ] Filet hors de portée ou sans voleur : refusé.
- [ ] Alarme de J2 active : J1 ne peut pas commencer le maintien.

Limites
- [ ] Maintien interrompu (J1 s'éloigne ou saute trop loin) : annulé, aucune relique perdue.
- [ ] 4e vol en 10 min : refusé.
- [ ] J1 quitte le serveur en portant : la relique reste chez J2 (aucune perte).
- [ ] J2 quitte pendant le port : pas de relique fantôme chez J1 ni de plantage.
- [ ] Téléportation triche (console client) : personnage ramené, vol annulé.

Après chaque scénario : console serveur sans erreur (`get_console_output`), pièces et reliques cohérentes entre J1 et J2.

## Résultats

Noter ici ce qui casse (scénario, message, correctif) avant de corriger.

## Salle de coffres (tranche 2c)

Mêmes préparatifs. Rappel : touche R (maintien 1,5 s) sur une relique pour la mettre au coffre ou l'en sortir ; les coffres sont dans la salle derrière le
musée (ouverture dans le mur du fond) ; 2 coffres au départ, les 3 autres sont grisés.

- [ ] J2 met une relique au coffre : elle apparaît dans la salle, le revenu baisse de moitié pour cette relique.
- [ ] Pendant la Nuit des Voleurs, J2 sort la relique du coffre dans les 20 s : refusé (message de délai) ; après 20 s : accepté.
- [ ] J2 depuis trop loin du socle : refusé.
- [ ] 3e coffre (grisé) : impossible d'y mettre une relique.
- [ ] J1 devant un coffre de J2 : aucune invite « Voler » ; une demande forcée est refusée.
- [ ] J1 commence un maintien de 3 s sur une vitrine de J2 : J2 ne peut pas mettre CETTE relique au coffre (relique visée).
- [ ] Pendant un port (relique volée) : J2 ne peut déplacer aucune relique.
- [ ] J2 vend une relique depuis un coffre : accepté (si vendable), le coffre se libère.
- [ ] Quitter et revenir : les reliques sont toujours dans leurs coffres (sauvegarde).
