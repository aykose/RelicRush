# Codes cadeaux : mode d'emploi

Les codes vivent dans la configuration Roblox (Creator Hub > Relic Rush > Configs), clé `promoCodes`, type JSON. Un changement publié
arrive sur les serveurs ouverts en 5 minutes au plus, sans republier le jeu. Les joueurs ne peuvent pas lire cette liste.

```json
{
  "NOEL-2026": { "max": 100, "ends": "2026-12-31", "fragments": 50, "crates": 1 },
  "DISCORD-K7QX": { "max": 1, "relic": "art_palette", "mutation": "Gilded" }
}
```

| Champ | Sens |
|---|---|
| `max` (obligatoire) | nombre total d'utilisations, tous serveurs confondus. `1` = un seul gagnant (jeu concours) |
| `ends` | dernier jour valable, AAAA-MM-JJ, jusqu'à 23 h 59 UTC (0 h 59 en France l'hiver) |
| `fragments` OU `minutes` | Fragments (5000 au plus), ou pièces en minutes de revenu. Jamais les deux |
| `crates` + `crate` | nombre de caisses (20 au plus), `basic` (par défaut) ou `choice` (Aile au choix) |
| `relic` + `mutation` | une relique précise (identifiant de Config/Relics), mutation facultative (Config/Mutations) |

- Nom : 4 à 24 caractères, lettres sans accent, chiffres, `-` et `_`. Les minuscules marchent aussi pour le joueur.
- Concours : un nom impossible à deviner (`DISCORD-K7QX`, pas `NOEL`).
- Ne JAMAIS réutiliser un ancien nom : son compteur et les joueurs qui l'ont pris sont gardés pour toujours.
- Une ligne fausse est ignorée en entier ; la raison est écrite dans les logs du serveur (`[CodeService]`).
- Augmenter `max` plus tard rouvre le code ; retirer la ligne l'arrête.
- Studio : codes `TEST-CADEAU`, `TEST-RELIQUE`, `TEST-FINI`, `TEST-EPUISE`, avec un compteur séparé du vrai jeu.

## Codes de l'event du Nouvel An (à coller dans `promoCodes`)

```json
{
  "HAPPY2027": { "max": 100000, "ends": "2027-01-10", "relic": "event_rocket" },
  "MINUIT": { "max": 100000, "ends": "2027-01-01", "crates": 2 }
}
```
