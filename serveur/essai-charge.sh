#!/bin/sh
# Mesure la pile complète sur une machine réduite : un conteneur Docker-dans-Docker limité au
# total à un processeur et 3 Go, avec ses propres volumes, supprimé à la fin.
# Réglages : CPU (part d'un processeur), MEMOIRE, DUREE en secondes.
set -eu
cd "$(dirname "$0")"
racine=$(cd .. && pwd)

CPU=${CPU:-1}
MEMOIRE=${MEMOIRE:-3g}
DUREE=${DUREE:-60}
machine=playland-essai
image_machine=docker:29.10.2-dind
image_charge=node:24-alpine

coeurs=$(nproc)
if [ "$coeurs" -lt 2 ]; then
  echo "Il faut au moins deux processeurs : un pour la pile, les autres pour la charge." >&2
  exit 1
fi

dedans() { docker exec -w "$racine/serveur" "$machine" "$@"; }
cgroupe() { docker exec "$machine" cat "/sys/fs/cgroup/$1"; }

sh preparer-env.sh
docker compose pull --quiet --policy missing
docker pull --quiet "$image_machine" > /dev/null
docker pull --quiet "$image_charge" > /dev/null

releve=$(mktemp)
docker run -d --privileged --name "$machine" -v "$racine:$racine:ro" "$image_machine" \
  dockerd --host=unix:///var/run/docker.sock > /dev/null
trap 'docker rm -fv "$machine" > /dev/null; rm -f "$releve"' EXIT
trap 'exit 1' INT TERM

essais=0
until docker exec "$machine" docker info > /dev/null 2>&1; do
  essais=$((essais + 1))
  if [ "$essais" -ge 60 ]; then
    docker logs --tail 20 "$machine" >&2
    exit 1
  fi
  sleep 1
done

echo "Copie des images dans la machine d'essai."
# shellcheck disable=SC2046
docker save $(docker compose config --images) | docker exec -i "$machine" docker load --quiet > /dev/null

docker update --cpuset-cpus "$((coeurs - 1))" --cpus "$CPU" \
  --memory "$MEMOIRE" --memory-swap "$MEMOIRE" "$machine" > /dev/null
echo "Limite totale : $CPU processeur, $MEMOIRE de mémoire, sans swap."

debut=$(date +%s)
dedans docker compose up -d --wait --wait-timeout 600 --quiet-pull 2> /dev/null ||
  { dedans docker compose ps; dedans docker compose logs --tail 20; exit 1; }
echo "Démarrage depuis un volume vide : $(($(date +%s) - debut)) s."
dedans sh migrer.sh

docker exec -i -w "$racine/serveur" "$machine" \
  docker compose exec -T db psql -X -q -v ON_ERROR_STOP=1 -h localhost -U postgres <<'SQL'
begin;
create table public.mesure_profil (
  utilisateur uuid primary key,
  boutique int,
  role text not null
);
create table public.mesure_produit (
  id int primary key,
  nom text not null,
  prix numeric(12, 2) not null
);
create table public.mesure_cout (
  produit int primary key references public.mesure_produit,
  montant numeric(12, 2) not null
);
create table public.mesure_stock (
  boutique int,
  produit int references public.mesure_produit,
  quantite int not null,
  primary key (boutique, produit)
);
create table public.mesure_vente (
  id uuid primary key,
  boutique int not null,
  vendeur uuid not null,
  produit int not null references public.mesure_produit,
  quantite int not null,
  prix numeric(12, 2) not null,
  creee_le timestamptz not null default now()
);
create index on public.mesure_vente (vendeur, creee_le desc);
create index on public.mesure_vente (creee_le desc);
create table public.mesure_benefice (
  vente uuid primary key references public.mesure_vente,
  montant numeric(12, 2) not null
);

insert into public.mesure_produit
  select n, 'Modèle ' || n, 50 + n % 400 from generate_series(1, 2000) n;
insert into public.mesure_cout select id, prix * 0.7 from public.mesure_produit;
insert into public.mesure_stock
  select b, p, 100000 from generate_series(1, 20) b, generate_series(1, 300) p;
insert into public.mesure_vente
  select gen_random_uuid(), 1 + n % 20, gen_random_uuid(), 1 + n % 300, 1, 100,
    now() - n * interval '2 minutes'
  from generate_series(1, 50000) n;
insert into public.mesure_benefice select id, 30 from public.mesure_vente;

create function public.mesure_role() returns text
  language sql stable security definer set search_path = '' as
  'select role from public.mesure_profil where utilisateur = auth.uid()';
create function public.mesure_boutique() returns int
  language sql stable security definer set search_path = '' as
  'select boutique from public.mesure_profil where utilisateur = auth.uid()';

create function public.mesure_vendre(p_id uuid, p_produit int, p_quantite int) returns uuid
  language plpgsql security definer set search_path = '' as $$
declare
  v_boutique int := public.mesure_boutique();
  v_prix numeric;
  v_cout numeric;
begin
  update public.mesure_stock set quantite = quantite - p_quantite
    where boutique = v_boutique and produit = p_produit;
  if not found then
    raise exception 'produit absent de la boutique';
  end if;
  select p.prix, c.montant into strict v_prix, v_cout
    from public.mesure_produit p join public.mesure_cout c on c.produit = p.id
    where p.id = p_produit;
  insert into public.mesure_vente (id, boutique, vendeur, produit, quantite, prix)
    values (p_id, v_boutique, auth.uid(), p_produit, p_quantite, v_prix);
  insert into public.mesure_benefice values (p_id, (v_prix - v_cout) * p_quantite);
  return p_id;
end $$;

create function public.mesure_tableau_de_bord()
  returns table (boutique int, ventes bigint, chiffre numeric, benefice numeric)
  language plpgsql stable security definer set search_path = '' as $$
begin
  if public.mesure_role() is distinct from 'admin' then
    raise insufficient_privilege;
  end if;
  return query
    select v.boutique, count(*), sum(v.prix * v.quantite), sum(b.montant)
    from public.mesure_vente v join public.mesure_benefice b on b.vente = v.id
    where v.creee_le > now() - interval '7 days'
    group by v.boutique;
end $$;

alter table public.mesure_profil enable row level security;
alter table public.mesure_produit enable row level security;
alter table public.mesure_cout enable row level security;
alter table public.mesure_stock enable row level security;
alter table public.mesure_vente enable row level security;
alter table public.mesure_benefice enable row level security;
create policy lecture on public.mesure_produit for select to authenticated using (true);
create policy lecture on public.mesure_stock for select to authenticated
  using ((select public.mesure_role()) = 'admin' or boutique = (select public.mesure_boutique()));
create policy lecture on public.mesure_vente for select to authenticated
  using ((select public.mesure_role()) = 'admin' or vendeur = (select auth.uid()));
grant select on public.mesure_produit, public.mesure_stock, public.mesure_vente to authenticated;
grant execute on function public.mesure_role(), public.mesure_boutique(),
  public.mesure_vendre(uuid, int, int), public.mesure_tableau_de_bord() to authenticated;
alter publication supabase_realtime add table public.mesure_vente, public.mesure_stock;
commit;
analyze;
SQL

docker exec "$machine" sh -c '
  while :; do
    docker stats --no-stream --format "{{.Name}} {{.MemUsage}} {{.CPUPerc}}"
    awk "/^(anon|shmem|kernel) /{t += \$2} END {printf \"total %.1fMiB - - -\n\", t / 1048576}" \
      /sys/fs/cgroup/memory.stat
    sleep 5
  done' > "$releve" &

usage_avant=$(cgroupe cpu.stat | awk '/^usage_usec/{print $2}')
debut=$(date +%s)
resultat=0
docker run --rm --network "container:$machine" --cpuset-cpus "0-$((coeurs - 2))" --env-file .env \
  -e DUREE="$DUREE" -v "$racine/serveur/essai-charge.mjs:/essai-charge.mjs:ro" \
  "$image_charge" node /essai-charge.mjs || resultat=$?
ecoule=$(($(date +%s) - debut))
usage_apres=$(cgroupe cpu.stat | awk '/^usage_usec/{print $2}')

echo
echo "Mémoire maximale par service (Mio) et processeur moyen (% d'un coeur)"
awk '
  function mio(v) { return v ~ /GiB/ ? v * 1024 : v ~ /KiB/ ? v / 1024 : v + 0 }
  { m = mio($2); if (m > max[$1]) max[$1] = m; cpu[$1] += $5; n[$1]++ }
  END {
    for (s in max) if (s != "total") printf "  %-20s %6.0f %6.1f\n", s, max[s], cpu[s] / n[s]
    printf "  %-20s %6.0f\n", "machine entière", max["total"]
  }' "$releve" | sort
echo "Processeur consommé en moyenne : $(((usage_apres - usage_avant) / ecoule / 10000)) % d'un coeur."

tues=$(cgroupe memory.events | awk '/^oom_kill /{print $2}')
echo "Processus tués par manque de mémoire : $tues"
if [ "$tues" -ne 0 ]; then
  resultat=1
fi
exit "$resultat"
