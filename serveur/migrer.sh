#!/bin/sh
# Applique supabase/migrations/*.sql dans l'ordre, chacun une seule fois et en transaction.
# Le registre est celui de l'outil supabase, qui reste donc utilisable plus tard.
set -eu
cd "$(dirname "$0")"

sql() { docker compose exec -T db psql -X -q -v ON_ERROR_STOP=1 -h localhost -U postgres "$@"; }

sql <<'SQL'
set client_min_messages = warning;
create schema if not exists supabase_migrations;
create table if not exists supabase_migrations.schema_migrations (
  version text primary key,
  statements text[],
  name text
);
SQL

deja=$(sql -At -c 'select version from supabase_migrations.schema_migrations' < /dev/null)

for fichier in ../supabase/migrations/*.sql; do
  base=$(basename "$fichier" .sql)
  version=${base%%_*}
  nom=${base#*_}
  case $version$nom in
    *[!0-9a-z_]*) echo "Nom de migration invalide : $base" >&2; exit 1 ;;
  esac
  if printf '%s\n' "$deja" | grep -qx "$version"; then
    continue
  fi
  if grep -niE '^[[:space:]]*(begin|commit|rollback|start transaction)[[:space:]]*;' "$fichier"; then
    echo "$base : la transaction est ouverte par migrer.sh, retirer ces lignes." >&2
    exit 1
  fi
  sql --single-transaction -f - \
    -c "insert into supabase_migrations.schema_migrations (version, name) values ('$version', '$nom')" \
    < "$fichier"
  echo "Appliquée : $base"
done
echo "Migrations à jour."
