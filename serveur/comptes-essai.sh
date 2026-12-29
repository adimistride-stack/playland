#!/bin/sh
# Crée un administrateur, un point de vente et son vendeur d'essai, pour un serveur local seulement.
# Leurs mots de passe, tirés au hasard, vont dans serveur/.env.essai, hors de git.
set -eu
cd "$(dirname "$0")"

if [ -e .env.essai ]; then
  echo "serveur/.env.essai existe déjà."
  exit 0
fi
grep -q '^URL_PUBLIQUE=http://localhost' .env || { echo "Réservé au serveur local." >&2; exit 1; }

admin=$(openssl rand -hex 8)
vendeur=$(openssl rand -hex 8)
MOT_DE_PASSE=$admin sh creer-compte.sh administrateur "Administrateur d'essai" admin@playland.test
MOT_DE_PASSE=$vendeur sh creer-compte.sh vendeur "Vendeur d'essai" vendeur@playland.test
docker compose exec -T db psql -X -q -v ON_ERROR_STOP=1 -h localhost -U postgres <<'SQL'
insert into public.point_de_vente (nom, ville, pays, devise)
  values ('Boutique d''essai', 'Douala', 'CM', 'XAF') on conflict do nothing;
update public.profil set point_de_vente =
    (select id from public.point_de_vente where nom = 'Boutique d''essai')
  where nom = 'Vendeur d''essai';
SQL
umask 077
printf 'Administrateur : admin@playland.test %s\nVendeur : vendeur@playland.test %s\n' \
  "$admin" "$vendeur" > .env.essai
echo "Identifiants dans serveur/.env.essai."
