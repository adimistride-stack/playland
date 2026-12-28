-- Règles valables pour tout le schéma public, quelles que soient les tables à venir.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(3);

select is_empty(
  $$ select relname from pg_class
     where relnamespace = 'public'::regnamespace
       and relkind in ('r', 'p') and not relrowsecurity $$,
  'toutes les tables de public ont la RLS'
);

create table public.essai_droits (id bigint generated always as identity);
create sequence public.essai_droits_seq;
create function public.essai_droits() returns int language sql as 'select 1';

select ok(
  not has_table_privilege(r, 'public.essai_droits',
    'select, insert, update, delete, truncate, references, trigger')
  and not has_sequence_privilege(r, 'public.essai_droits_seq', 'usage, select, update')
  and not has_function_privilege(r, 'public.essai_droits()', 'execute'),
  r || ' ne reçoit aucun droit sur un nouvel objet de public'
) from unnest(array['anon', 'authenticated']) as r;

select * from finish();
rollback;
