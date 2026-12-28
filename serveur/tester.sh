#!/bin/sh
# Lance supabase/tests/*.sql (pgTAP) et sort en erreur si un test échoue.
set -eu
cd "$(dirname "$0")"

echecs=0
for fichier in ../supabase/tests/*.sql; do
  echo "# $(basename "$fichier")"
  code=0
  sortie=$(docker compose exec -T db \
    psql -X -q -A -t -v ON_ERROR_STOP=1 -h localhost -U postgres < "$fichier" 2>&1) || code=$?
  printf '%s\n' "$sortie"
  # finish() signale par "# Looks like" un écart entre le nombre de tests prévus et exécutés.
  if [ "$code" -ne 0 ] || ! printf '%s\n' "$sortie" | grep -q '^ok ' ||
    printf '%s\n' "$sortie" | grep -qE '^(not ok|# Looks like)'; then
    echecs=$((echecs + 1))
  fi
done

if [ "$echecs" -ne 0 ]; then
  echo "Échec : $echecs fichier(s) de test." >&2
  exit 1
fi
echo "Tous les tests passent."
