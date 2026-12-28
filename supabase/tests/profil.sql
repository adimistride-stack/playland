begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur1@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000c', 'vendeur2@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000d', 'parti@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000e', 'sansprofil@essai.invalid');
insert into public.profil (id, role, nom, actif) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', true),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur 1', true),
  ('00000000-0000-0000-0000-00000000000c', 'vendeur', 'Vendeur 2', true),
  ('00000000-0000-0000-0000-00000000000d', 'administrateur', 'Parti', false);

select throws_ok(
  $$ delete from auth.users where id = '00000000-0000-0000-0000-00000000000b' $$,
  '23503', null, 'un compte qui a un profil ne se supprime pas');

set local role anon;
select throws_ok('select * from public.profil', '42501', null, 'anon ne lit aucun profil');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select results_eq('select nom from public.profil', $$ values ('Vendeur 1') $$,
  'un vendeur ne lit que son profil');
select is(prive.role_courant()::text, 'vendeur', 'le rôle du vendeur est reconnu');
select is((select count(*)::int from public.devise), 5, 'un vendeur lit les devises');
select throws_ok(
  $$ update public.profil set role = 'administrateur' $$,
  '42501', null, 'un vendeur ne peut pas devenir administrateur');
select throws_ok(
  $$ insert into public.profil (id, role, nom) values (auth.uid(), 'administrateur', 'X') $$,
  '42501', null, 'un vendeur ne peut pas créer de profil');
select throws_ok('delete from public.profil', '42501', null,
  'un vendeur ne peut pas supprimer de profil');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select is((select count(*)::int from public.profil where nom in ('Admin', 'Vendeur 1', 'Vendeur 2', 'Parti')),
  4, 'l''administrateur lit tous les profils');
select throws_ok(
  $$ update public.profil set nom = 'X' $$,
  '42501', null, 'même l''administrateur n''écrit pas directement');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000d"}';
select is(prive.role_courant(), null, 'un compte désactivé n''a plus de rôle');
select is((select count(*)::int from public.devise), 0, 'un compte désactivé ne lit plus les données');
select results_eq('select nom, actif from public.profil', $$ values ('Parti', false) $$,
  'un compte désactivé voit seulement qu''il l''est');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000e"}';
select is((select count(*)::int from public.profil), 0, 'un compte sans profil ne lit aucun profil');
select is((select count(*)::int from public.devise), 0, 'un compte sans profil ne lit rien');

reset role;
select throws_ok(
  $$ insert into public.profil (id, role, nom)
     values ('00000000-0000-0000-0000-00000000000e', 'vendeur', '  ') $$,
  '23514', null, 'un nom vide est refusé');

select * from finish();
rollback;
