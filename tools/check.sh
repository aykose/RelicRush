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

exit $status
