# Test du vol à deux joueurs

Le vol n'a jamais tourné de bout en bout avec deux vrais clients. Ce test est la priorité avant d'écrire d'autres fonctionnalités.

## Préparation

1. `rojo serve` lancé, plugin connecté, **Autoriser Studio à accéder aux services API** activé.
2. Pour ne pas attendre, baisser temporairement dans `src/shared/Config/Settings.luau` (NE PAS COMMITER) :
   `Steal.arrivalProtection = 0` et `Steal.newPlayerMinutes = 0`.
3. Profils de test : le store Studio s'appelle `PlayerData_v1_Studio`. Pour repartir de zéro, changer temporairement le suffixe
   dans `DataService.luau` (`"_Studio"` -> `"_Studio2"`), sans commiter.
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
