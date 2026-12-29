#!/bin/sh
# Remplit un serveur local avec les données de démonstration de la maquette : boutiques, comptes,
# catalogue, stock, envois et ventes. Rien n'est effacé ; une seconde exécution ne fait rien.
# Les mots de passe, tirés au hasard, vont dans serveur/.env.demo, hors de git.
set -eu
cd "$(dirname "$0")"

grep -q '^URL_PUBLIQUE=http://localhost' .env || { echo "Réservé au serveur local." >&2; exit 1; }
. ./.env

sql() {
  docker compose exec -T db psql -X -q -At -v ON_ERROR_STOP=1 -h localhost -U postgres "$@"
}

if [ "$(sql -c "select count(*) from public.point_de_vente where nom = 'Douala · Akwa'")" != 0 ]; then
  echo "Les données de démonstration sont déjà là."
  exit 0
fi

mdp=$(sed -n '1s/.*: //p' .env.demo 2>/dev/null || true)
[ -n "$mdp" ] || mdp=$(openssl rand -hex 5)
compte() {
  [ "$(sql -c "select count(*) from auth.users where email = '$3'")" != 0 ] ||
    MOT_DE_PASSE=$mdp sh creer-compte.sh "$1" "$2" "$3"
}
compte administrateur "Alex Martin" alex@playland.test
compte vendeur "Nadia Mbarga" nadia@playland.test
compte vendeur "Yann Kamga" yann@playland.test
compte vendeur "Sarah Bello" sarah@playland.test
compte vendeur "Eric Ndo" eric@playland.test
umask 077
{
  echo "Mot de passe commun des comptes de démonstration : $mdp"
  echo "Administrateur : alex@playland.test"
  echo "Vendeurs : nadia@playland.test, eric@playland.test (Akwa), yann@playland.test, sarah@playland.test"
} > .env.demo

sql < donnees-demo.sql

# Les photos viennent de la maquette du client, gardée hors de git : sans elle, pas de photo.
dossier=../docs/maquette/photos
if [ -d "$dossier" ]; then
  for fichier in "$dossier"/*.jpg; do
    nom=$(basename "$fichier" .jpg)
    cle=$(sql -c "select md5('photo:$nom')::uuid")
    printf 'header = "apikey: %s"\nheader = "Authorization: Bearer %s"\n' \
      "$SERVICE_ROLE_KEY" "$SERVICE_ROLE_KEY" |
      curl -sS -o /dev/null -K - -H 'Content-Type: image/jpeg' -H 'x-upsert: true' \
        --data-binary "@$fichier" "http://127.0.0.1:8421/storage/v1/object/modeles/$cle"
    sql -c "set request.jwt.claims = '{\"sub\":\"$(sql -c "select id from auth.users where email = 'alex@playland.test'")\"}';
      update public.modele set photo = '$cle' where id = md5('modele:$nom')::uuid"
  done
fi
echo "Données de démonstration en place. Comptes dans serveur/.env.demo."
