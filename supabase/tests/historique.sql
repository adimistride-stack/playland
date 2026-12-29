begin;
-- Les comptages portent sur toute la base : on part d'une base vide, le rollback final la rend.
truncate public.point_de_vente, public.modele, public.categorie, public.operation cascade;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'pgTAP Vendeur', '00000000-0000-0000-0000-0000000000e1');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Essai', '00000000-0000-0000-0000-0000000000c1', 'unite');
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le) values
  ('00000000-0000-0000-0000-0000000000f1', 'pgTAP 1', '00000000-0000-0000-0000-0000000000e1', '2026-12-28', 'attendu', now());
insert into public.planche (id, envoi, auteur) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a');
insert into public.etiquette (code, planche, modele) values
  ('PL00000001', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1');
insert into public.unite (code, modele, envoi, statut) values
  ('PL00000001', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'en_stock');

create function pg_temp.vendre(rang int) returns text language sql as $$
  select synchroniser(jsonb_build_array(jsonb_build_object(
    'id', '30000000-0000-0000-0000-' || lpad(rang::text, 12, '0'), 'nature', 'vente',
    'contenu', '{"paiement": "especes", "articles": [{"code": "PL00000001", "prix": 1000}]}'::jsonb,
    'faite_le', now())), now()) -> 'resultats' -> 0 ->> 'refus' $$;
create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select is(pg_temp.vendre(1), null, 'première vente');
select is(pg_temp.vendre(2), 'Le téléphone PL00000001 est déjà vendu.', 'seconde refusée');
select throws_ok($$ select public.historique_operations() $$, '42501', null, 'un vendeur ne lit pas l''historique');

select pg_temp.agir('a');
create temp table lu on commit drop as
  select x from jsonb_array_elements(public.historique_operations('00000000-0000-0000-0000-0000000000e1')) x;
select results_eq($$ select x ->> 'etat' from lu order by x ->> 'id' $$,
  $$ values ('validee'), ('conflit') $$, 'une validée, une en conflit');
select is((select x ->> 'detail' from lu where x ->> 'etat' = 'conflit'), 'PL00000001 · Essai',
  'la vente refusée nomme son article');
select is((select jsonb_array_length(public.historique_operations('00000000-0000-0000-0000-0000000000e1',
  etat => 'conflit', recherche => 'vente v-'))), 1, 'recherche par référence et état');
select is((select x #>> '{conflits,0,montant}' from jsonb_array_elements(ventes_refusees()) x
  where x ->> 'id' = '30000000-0000-0000-0000-000000000002'), '1000.000', 'le montant de la vente retenue');
create temp table numero on commit drop as
  select (x ->> 'numero')::int as n from jsonb_array_elements(ventes_refusees()) x
  where x ->> 'id' = '30000000-0000-0000-0000-000000000002';
select lives_ok($$ select traiter_vente_refusee('30000000-0000-0000-0000-000000000002', 'retenir') $$,
  'la seconde est retenue');
select is((select numero from public.vente where id = '30000000-0000-0000-0000-000000000002'),
  (select n from numero), 'elle garde son numéro');

select * from finish();
rollback;
