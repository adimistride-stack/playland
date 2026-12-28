#!/bin/sh
# Crée un compte et son profil. Sert au premier administrateur et aux essais ; les vendeurs sont
# créés depuis l'espace administrateur.
# Usage : sh creer-compte.sh administrateur|vendeur "Nom" e-mail|+indicatif et numéro
# Le mot de passe est demandé, ou lu dans MOT_DE_PASSE.
set -eu
cd "$(dirname "$0")"

if [ $# -ne 3 ]; then
  sed -n '4p' "$0" | cut -c3- >&2
  exit 1
fi
ROLE=$1 NOM=$2 IDENTIFIANT=$3
case $ROLE in
  administrateur | vendeur) ;;
  *) echo "Rôle inconnu : $ROLE" >&2; exit 1 ;;
esac
case $IDENTIFIANT in
  *@*) CHAMP=email ;;
  +[1-9]*) CHAMP=phone IDENTIFIANT=$(printf '%s' "$IDENTIFIANT" | tr -cd '0-9') ;;
  *) echo "Donner un e-mail, ou un numéro qui commence par + et l'indicatif du pays." >&2; exit 1 ;;
esac

if [ -z "${MOT_DE_PASSE:-}" ]; then
  printf 'Mot de passe (10 caractères au moins) : ' >&2
  trap 'stty echo' EXIT
  stty -echo
  IFS= read -r MOT_DE_PASSE
  stty echo
  trap - EXIT
  echo >&2
fi
export ROLE NOM IDENTIFIANT CHAMP MOT_DE_PASSE

sql() {
  docker compose exec -T -e ROLE -e NOM -e IDENTIFIANT -e CHAMP -e MOT_DE_PASSE -e ID db \
    psql -X -q -At -v ON_ERROR_STOP=1 -h localhost -U postgres
}
. ./.env
api() {
  # La clé passe par l'entrée standard de curl, pour ne pas apparaître dans la liste des processus.
  printf 'header = "apikey: %s"\nheader = "Authorization: Bearer %s"\n' \
    "$SERVICE_ROLE_KEY" "$SERVICE_ROLE_KEY" |
    curl -sS -K - -H 'Content-Type: application/json' "$@"
}

corps=$(mktemp)
trap 'rm -f "$corps"' EXIT
sql > "$corps" <<'SQL'
\set champ `printf %s "$CHAMP"`
\set identifiant `printf %s "$IDENTIFIANT"`
\set mot_de_passe `printf %s "$MOT_DE_PASSE"`
select json_build_object(:'champ', :'identifiant', 'password', :'mot_de_passe',
  :'champ' || '_confirm', true);
SQL
reponse=$(api -d "@$corps" http://127.0.0.1:8421/auth/v1/admin/users)
ID=$(printf '%s' "$reponse" | sed -n 's/^{"id":"\([0-9a-f-]\{36\}\)".*/\1/p')
if [ -z "$ID" ]; then
  echo "Compte refusé : $reponse" >&2
  exit 1
fi
export ID

if ! sql <<'SQL'; then
\set id `printf %s "$ID"`
\set role `printf %s "$ROLE"`
\set nom `printf %s "$NOM"`
insert into public.profil (id, role, nom) values (:'id', :'role', :'nom');
SQL
  api -X DELETE "http://127.0.0.1:8421/auth/v1/admin/users/$ID" > /dev/null
  echo "Profil refusé, le compte a été retiré." >&2
  exit 1
fi
echo "Compte créé : $NOM, $ROLE."
