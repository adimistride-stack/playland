-- Rien n'est ouvert par défaut : chaque migration accorde les droits de ce qu'elle crée.
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on functions from anon, authenticated;
-- Le droit d'exécution donné à PUBLIC est global, il ne se retire pas schéma par schéma.
alter default privileges for role postgres
  revoke execute on functions from public;

create table public.devise (
  code text primary key check (code ~ '^[A-Z]{3}$'),
  libelle text not null,
  decimales smallint not null check (decimales between 0 and 3)
);

comment on column public.devise.decimales is 'Nombre de décimales des montants, selon ISO 4217.';

alter table public.devise enable row level security;

revoke all on public.devise from anon, authenticated;
grant select on public.devise to anon, authenticated;

create policy devise_lecture on public.devise
  for select to anon, authenticated
  using (true);

insert into public.devise (code, libelle, decimales) values
  ('EUR', 'Euro', 2),
  ('USD', 'Dollar américain', 2),
  ('XAF', 'Franc CFA (BEAC)', 0),
  ('XOF', 'Franc CFA (BCEAO)', 0),
  ('CNY', 'Yuan chinois', 2);
