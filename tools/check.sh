#!/usr/bin/env bash
# Vérifications avant commit : format, lint, et invariant "seul EconomyService écrit data.coins".
set -u
cd "$(dirname "$0")/.."
status=0

stylua --check src || status=1
selene src || status=1

# Écritures de coins hors EconomyService (DataService.sanitize est la seule exception : normalisation au chargement).
bad=$(grep -rnE '\.coins[[:space:]]*(\+|-)?=[^=]' src --include=*.luau \
	| grep -v 'src/server/Services/EconomyService.luau' \
	| grep -v 'src/server/Services/DataService.luau' \
	| grep -v 'src/server/Libs/')
if [ -n "$bad" ]; then
	echo "ERREUR : écriture de coins hors EconomyService :"
	echo "$bad"
	status=1
fi

# Écritures de Fragments hors FragmentService (DataService.sanitize est la seule exception : normalisation au chargement).
badFragments=$(grep -rnE 'loot\.fragments[[:space:]]*(\+|-)?=[^=]' src --include=*.luau 	| grep -v 'src/server/Services/FragmentService.luau' 	| grep -v 'src/server/Services/DataService.luau' 	| grep -v 'src/server/Libs/')
if [ -n "$badFragments" ]; then
	echo "ERREUR : écriture de Fragments hors FragmentService :"
	echo "$badFragments"
	status=1
fi

# Écritures du stock de caisses hors CrateService (DataService.sanitize est la seule exception).
badCrates=$(grep -rnE 'loot\.crates\[[^]]*\][[:space:]]*(\+|-)?=[^=]' src --include=*.luau | grep -v 'src/server/Services/CrateService.luau' | grep -v 'src/server/Services/DataService.luau')
if [ -n "$badCrates" ]; then
	echo "ERREUR : écriture du stock de caisses hors CrateService :"
	echo "$badCrates"
	status=1
fi

exit $status
