begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.profil (id, role, nom) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur');

set local role anon;
select throws_ok('select * from public.point_de_vente', '42501', null, 'anon ne lit rien');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select lives_ok(
  $$ insert into public.point_de_vente (nom, ville, pays, devise)
     values ('Essai pgTAP', 'Douala', 'CM', 'XAF') $$,
  'l''administrateur crée un point de vente');
select is((select devise from public.point_de_vente where nom = 'Essai pgTAP'), 'XAF',
  'et le relit avec sa devise');
select throws_ok(
  $$ insert into public.point_de_vente (nom, ville, pays, devise)
     values (' essai PGTAP ', 'Paris', 'FR', 'EUR') $$,
  '23505', null, 'deux points de vente ne portent pas le même nom');
select throws_ok(
  $$ insert into public.point_de_vente (nom, ville, pays, devise)
     values ('Autre', 'Paris', 'FR', 'ZZZ') $$,
  '23503', null, 'une devise inconnue est refusée');
select throws_ok(
  $$ insert into public.point_de_vente (nom, ville, pays, devise)
     values ('  ', 'Paris', 'FR', 'EUR') $$,
  '23514', null, 'un nom vide est refusé');
select throws_ok('delete from public.point_de_vente', '42501', null,
  'même l''administrateur ne supprime pas');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select throws_ok(
  $$ insert into public.point_de_vente (nom, ville, pays, devise)
     values ('Pirate', 'Paris', 'FR', 'EUR') $$,
  '42501', null, 'un vendeur ne crée pas de point de vente');
select is((select count(*)::int from public.point_de_vente), 0,
  'un vendeur sans rattachement n''en lit aucun');

select * from finish();
rollback;
