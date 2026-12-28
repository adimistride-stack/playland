create type public.role_compte as enum ('administrateur', 'vendeur');

-- Un compte sans profil n'a accès à rien. La suppression d'un compte est refusée : son historique
-- doit rester, on le désactive.
create table public.profil (
  id uuid primary key references auth.users on delete restrict,
  role public.role_compte not null,
  nom text not null check (btrim(nom) <> ''),
  actif boolean not null default true,
  cree_le timestamptz not null default now()
);

-- Hors de l'API : PostgREST n'expose que public.
create schema prive;
grant usage on schema prive to authenticated;

create function prive.role_courant() returns public.role_compte
  language sql stable security definer set search_path = '' as
  'select role from public.profil where id = auth.uid() and actif';
grant execute on function prive.role_courant() to authenticated;

alter table public.profil enable row level security;
grant select on public.profil to authenticated;

create policy profil_lecture on public.profil
  for select to authenticated
  using (id = (select auth.uid()) or (select prive.role_courant()) = 'administrateur');

-- La lecture sans connexion ne servait qu'au squelette.
revoke select on public.devise from anon;
drop policy devise_lecture on public.devise;
create policy devise_lecture on public.devise
  for select to authenticated
  using ((select prive.role_courant()) is not null);
