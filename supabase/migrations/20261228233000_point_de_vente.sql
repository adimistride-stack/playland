create table public.point_de_vente (
  id uuid primary key default gen_random_uuid(),
  nom text not null check (btrim(nom) <> '' and length(nom) <= 80),
  ville text not null check (btrim(ville) <> '' and length(ville) <= 80),
  pays text not null check (pays ~ '^[A-Z]{2}$'),
  devise text not null references public.devise,
  cree_le timestamptz not null default now()
);

comment on column public.point_de_vente.pays is 'Code ISO 3166-1 à deux lettres.';

create unique index point_de_vente_nom_unique on public.point_de_vente (lower(btrim(nom)));

alter table public.point_de_vente enable row level security;
grant select, insert (nom, ville, pays, devise) on public.point_de_vente to authenticated;

create policy point_de_vente_lecture on public.point_de_vente
  for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

create policy point_de_vente_creation on public.point_de_vente
  for insert to authenticated
  with check ((select prive.role_courant()) = 'administrateur');
