begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(10);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.profil (id, role, nom) values
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur');

set local role anon;
select throws_ok('select * from public.devise', '42501', null, 'anon ne lit pas les devises');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select results_eq(
  'select code, decimales from public.devise order by code',
  $$ values ('CNY', 2::smallint), ('EUR', 2::smallint), ('USD', 2::smallint),
            ('XAF', 0::smallint), ('XOF', 0::smallint) $$,
  'un compte connecté lit les cinq devises'
);
select throws_ok(
  $$ insert into public.devise values ('GBP', 'Livre sterling', 2) $$,
  '42501', null, 'un compte connecté ne peut pas ajouter une devise');
select throws_ok(
  $$ update public.devise set decimales = 3 where code = 'EUR' $$,
  '42501', null, 'un compte connecté ne peut pas modifier une devise');
select throws_ok(
  $$ delete from public.devise where code = 'EUR' $$,
  '42501', null, 'un compte connecté ne peut pas supprimer une devise');

reset role;
select throws_ok(
  $$ insert into public.devise values ('eur', 'Euro', 2) $$,
  '23514', null, 'un code en minuscules est refusé');
select throws_ok(
  $$ insert into public.devise values ('GBP', 'Livre sterling', 4) $$,
  '23514', null, 'plus de trois décimales est refusé');
select throws_ok(
  $$ insert into public.devise values ('EUR', 'Euro', 2) $$,
  '23505', null, 'un code ne peut pas exister deux fois');

insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid');
insert into public.profil (id, role, nom) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin');
delete from public.taux_change;
insert into public.taux_change (devise, taux, debut) values ('USD', 1.1, '2026-01-01');
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select throws_ok($$ select public.fixer_taux('USD', 2, current_date - 2) $$, 'P0001',
  'La date d''effet ne peut pas être passée.', 'un taux ne se date pas dans le passé');
select public.fixer_taux('USD', 2, current_date + 3);
select is((select taux from public.taux_en_vigueur where devise = 'USD'), 1.1::numeric,
  'un taux à venir n''est pas encore en vigueur');

select * from finish();
rollback;
