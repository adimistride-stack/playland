begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(15);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e1');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite');
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le) values
  ('00000000-0000-0000-0000-0000000000f1', 'pgTAP 1', '00000000-0000-0000-0000-0000000000e1', '2026-12-28', 'attendu', now());
insert into public.planche (id, envoi, auteur) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a');
insert into public.etiquette (code, planche, modele) values
  ('PL0000000Z', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1');
insert into public.unite (id, code, modele, envoi) values
  ('00000000-0000-0000-0000-0000000000a1', 'PL0000000Z', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1');
insert into public.imei (numero, unite) values ('356938035643809', '00000000-0000-0000-0000-0000000000a1');
update public.unite set statut = 'en_stock' where code = 'PL0000000Z';

create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
create function pg_temp.fiche() returns jsonb language sql as $$
  select m from jsonb_array_elements(public.consulter_stock()) m
    where m ->> 'modele' = '00000000-0000-0000-0000-0000000000d1' $$;
create function pg_temp.lu() returns jsonb language sql as $$
  select m from jsonb_array_elements(public.synchroniser('[]', now()) -> 'stock' -> 'modeles') m
    where m ->> 'modele' = '00000000-0000-0000-0000-0000000000d1' $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select throws_ok($$ select public.consulter_stock() $$, '42501', null, 'un vendeur ne consulte pas tout le stock');
select throws_ok($$ select public.chercher_telephone('PL0000000Z') $$, '42501', null, 'ni ne cherche partout');
select throws_ok($$ select public.choisir_seuil('00000000-0000-0000-0000-0000000000d1', 2) $$, '42501', null,
  'ni ne règle un seuil');
select is_empty($$ select 1 from public.statut_telephone $$, 'ni ne lit les statuts');

select pg_temp.agir('a');
select lives_ok($$ select public.choisir_seuil('00000000-0000-0000-0000-0000000000d1', 2) $$,
  'l''administrateur règle le seuil');
select throws_ok($$ select public.choisir_seuil('00000000-0000-0000-0000-0000000000d1', 0) $$, 'P0001',
  'Le seuil va de 1 à 100 000.', 'un seuil nul est refusé');
select is((pg_temp.fiche() ->> 'seuil') || ' ' || (pg_temp.fiche() #>> '{points,0,disponible}')
    || ' ' || (pg_temp.fiche() #>> '{points,0,telephones,0,imeis,0}'), '2 1 356938035643809',
  'le stock par boutique liste les téléphones et leurs IMEI');
select is(public.chercher_telephone('3569 3803') #>> '{0,code}', 'PL0000000Z', 'recherche par une partie de l''IMEI');
select is(jsonb_path_query_array(public.chercher_telephone('pl0000000z'), '$[0].statuts[*].statut'),
  '["en_stock", "en_transit"]'::jsonb, 'chaque statut est daté, le plus récent d''abord');

reset role;
update public.unite set statut = 'vendu' where code = 'PL0000000Z';
set local role authenticated;
select is(pg_temp.fiche() #>> '{points,0,disponible}', '0', 'une boutique épuisée reste signalée');
select pg_temp.agir('b');
select is(pg_temp.lu() ->> 'seuil', '2', 'le vendeur reçoit le seuil d''un modèle épuisé');
select is(pg_temp.lu() ->> 'categorie', 'Essai pgTAP', 'et sa catégorie');

reset role;
update public.unite set statut = 'en_stock' where code = 'PL0000000Z';
set local role authenticated;
-- Fiche du téléphone : l'administrateur l'écrit, le vendeur n'en reçoit que batterie et état.
select pg_temp.agir('a');
insert into public.fiche_telephone (code, batterie, etat, remarque) values ('PL0000000Z', 76, 'BG', 'acheté 55K');
select pg_temp.agir('b');
select is(pg_temp.lu() -> 'fiches' ->> 'PL0000000Z', 'Batterie 76 %, BG', 'le vendeur lit la batterie et l''état');
select ok(pg_temp.lu()::text not like '%55K%', 'la remarque ne part pas chez le vendeur');
select is((select count(*) from public.fiche_telephone), 0::bigint, 'le vendeur ne lit pas la table');

select * from finish();
rollback;
