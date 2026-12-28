begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(11);

set local role anon;
select results_eq(
  'select code, decimales from public.devise order by code',
  $$ values ('CNY', 2::smallint), ('EUR', 2::smallint), ('USD', 2::smallint),
            ('XAF', 0::smallint), ('XOF', 0::smallint) $$,
  'anon lit les cinq devises'
);
select throws_ok(
  $$ insert into public.devise values ('GBP', 'Livre sterling', 2) $$,
  '42501', null, 'anon ne peut pas ajouter une devise');
select throws_ok(
  $$ update public.devise set decimales = 3 where code = 'EUR' $$,
  '42501', null, 'anon ne peut pas modifier une devise');
select throws_ok(
  $$ delete from public.devise where code = 'EUR' $$,
  '42501', null, 'anon ne peut pas supprimer une devise');

set local role authenticated;
select is((select count(*)::int from public.devise), 5, 'un compte connecté lit les devises');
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

select * from finish();
rollback;
