-- Règles valables pour tout le schéma public, quelles que soient les tables à venir.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(9);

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

-- Ce que l'application du vendeur reçoit (planches 02 et 06), et les photos qu'elle lit.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000005b', 'vendeur-securite@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise)
  values ('00000000-0000-0000-0000-0000000005e1', 'pgTAP Sécurité', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente)
  values ('00000000-0000-0000-0000-00000000005b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000005e1');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000005c1', 'Sécurité pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi, description)
  values ('00000000-0000-0000-0000-0000000005d1', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000005c1',
    'quantite', 'Double port');
insert into public.operation (id, auteur, nature, contenu, faite_le, decalage) values
  ('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-00000000005b', 'vente', '{}', now(), '0');
insert into public.vente (id, point_de_vente, vendeur, devise, paiement, vendue_le)
  values ('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-0000000005e1',
    '00000000-0000-0000-0000-00000000005b', 'XAF', 'especes', now());
insert into public.ligne_vente (vente, modele, quantite, prix, prix_catalogue)
  values ('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-0000000005d1', 1, 1000, 1000);
insert into public.versement (id, vendeur, montant, devise, devise_due, date_versement, moyen)
  values ('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-00000000005b',
    500, 'XAF', 'XAF', current_date, 'especes');
insert into storage.objects (bucket_id, name) values ('modeles', '00000000-0000-0000-0000-0000000005f1');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000005b"}', true);
create temp table recu as select synchroniser('[]', now()) as r;
select ok((select (r #>> '{ventes,0,numero}')::int > 0 from recu), 'la vente a son numéro');
select is((select r #>> '{ventes,0,lignes,0,nom}' from recu), 'Chargeur', 'le modèle est nommé sans sa marque');
select is((select r #>> '{stock,modeles,0,description}' from recu), 'Double port', 'avec sa description');
select ok((select (r #>> '{compte,versements,0,numero}')::int > 0 from recu), 'le versement a son numéro');
select ok((select r::text !~ 'cout|achat|benefice' from recu), 'sans coût ni bénéfice');
select isnt_empty($$ select 1 from storage.objects where bucket_id = 'modeles'
  and name = '00000000-0000-0000-0000-0000000005f1' $$, 'le vendeur lit les photos des modèles');
reset role;

select * from finish();
rollback;
