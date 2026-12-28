#!/bin/sh
# Crée serveur/.env à partir de .env.example, avec des secrets aléatoires jamais affichés.
set -eu
cd "$(dirname "$0")"

if [ -e .env ]; then
  echo "serveur/.env existe déjà, il est conservé."
  exit 0
fi

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

jeton() {
  maintenant=$(date +%s)
  entete=$(printf '{"alg":"HS256","typ":"JWT"}' | b64url)
  # Dix ans : la clé anon est embarquée dans les applications installées.
  contenu=$(printf '{"role":"%s","iss":"playland","iat":%s,"exp":%s}' \
    "$1" "$maintenant" "$((maintenant + 315360000))" | b64url)
  signature=$(printf '%s.%s' "$entete" "$contenu" |
    openssl dgst -sha256 -hmac "$jwt_secret" -binary | b64url)
  printf '%s.%s.%s' "$entete" "$contenu" "$signature"
}

umask 077
provisoire=$(mktemp .env.XXXXXX)
trap 'rm -f "$provisoire"' EXIT

jwt_secret=$(openssl rand -hex 32)
while IFS= read -r ligne; do
  case $ligne in
    JWT_SECRET=) valeur=$jwt_secret ;;
    ANON_KEY=) valeur=$(jeton anon) ;;
    SERVICE_ROLE_KEY=) valeur=$(jeton service_role) ;;
    REALTIME_DB_ENC_KEY=) valeur=$(openssl rand -hex 8) ;;
    REALTIME_SECRET_KEY_BASE=) valeur=$(openssl rand -hex 64) ;;
    *=) valeur=$(openssl rand -hex 32) ;;
    *) valeur= ;;
  esac
  printf '%s%s\n' "$ligne" "$valeur"
done < .env.example > "$provisoire"

mv "$provisoire" .env
echo "serveur/.env créé."
