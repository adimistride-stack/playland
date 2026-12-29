begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(15);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Akwa', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-0000000000e2', 'pgTAP Bastos', 'Yaoundé', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e2');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Câble', '00000000-0000-0000-0000-0000000000c1', 'quantite');
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le, recu_le) values
  ('00000000-0000-0000-0000-0000000000f1', 'pgTAP 1', '00000000-0000-0000-0000-0000000000e1', '2026-12-01',
    'recu', now(), now());
insert into public.ligne_envoi (id, envoi, modele, quantite, recue) values
  ('00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-0000000000f1',
    '00000000-0000-0000-0000-0000000000d1', 1, 1),
  ('00000000-0000-0000-0000-000000000012', '00000000-0000-0000-0000-0000000000f1',
    '00000000-0000-0000-0000-0000000000d2', 10, 10);
insert into public.cout_ligne (ligne, prix_achat, devise) values
  ('00000000-0000-0000-0000-000000000011', 100, 'EUR'), ('00000000-0000-0000-0000-000000000012', 2, 'EUR');
insert into public.planche (id, envoi, auteur) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a');
insert into public.etiquette (code, planche, modele) values
  ('PL0000000Y', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1');
insert into public.unite (id, code, modele, envoi, statut, recue_le) values
  ('00000000-0000-0000-0000-0000000000a1', 'PL0000000Y', '00000000-0000-0000-0000-0000000000d1',
    '00000000-0000-0000-0000-0000000000f1', 'en_stock', now());
insert into public.stock_accessoire (point_de_vente, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000d2', 10);

create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
create function pg_temp.transferer(codes text[], quantite integer) returns uuid language sql as $$
  select public.transferer('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000e2', codes,
    case when quantite is null then '[]'::jsonb else
      jsonb_build_array(jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d2', 'quantite', quantite)) end) $$;
create function pg_temp.trf() returns uuid language sql as $$
  select id from public.envoi where origine = '00000000-0000-0000-0000-0000000000e1' $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select throws_ok($$ select pg_temp.transferer('{PL0000000Y}', null) $$, '42501', null, 'un vendeur ne transfère pas');
select throws_ok($$ select public.saisir_imeis('PL0000000Y', '{356938035643809}') $$, '42501', null,
  'ni ne saisit d''IMEI ici');

select pg_temp.agir('a');
select lives_ok($$ select public.saisir_imeis('PL0000000Y', '{356938035643809}') $$,
  'l''administrateur saisit l''IMEI');
select throws_ok($$ select pg_temp.transferer('{}', null) $$, 'P0001',
  'Choisissez au moins un article à transférer.', 'un transfert vide est refusé');
select throws_ok($$ select pg_temp.transferer('{}', 11) $$, 'P0001',
  'La quantité dépasse le stock de pgTAP Akwa.', 'pas plus que le stock');
select lives_ok($$ select pg_temp.transferer('{PL0000000Y}', 4) $$, 'un téléphone et quatre câbles partent');
select is((select statut::text || ' ' || (envoi = pg_temp.trf())::text from public.unite where code = 'PL0000000Y'),
  'en_transit true', 'le téléphone est en transit dans le transfert');
select is((select quantite from public.stock_accessoire where modele = '00000000-0000-0000-0000-0000000000d2'
    and point_de_vente = '00000000-0000-0000-0000-0000000000e1'), 6, 'les câbles quittent la boutique de départ');
select results_eq($$ select cout_unitaire from public.couts_envoi(pg_temp.trf()) order by 1 $$,
  $$ values (2.000000), (100.000000) $$, 'le coût suit la marchandise');
select is((select count(*) from public.transfert_telephone where arrivage = '00000000-0000-0000-0000-0000000000f1'),
  1::bigint, 'l''arrivage d''origine garde la trace du téléphone parti');
select is((select string_agg(p ->> 'transit', ',' order by p ->> 'nom')
    from jsonb_array_elements(public.consulter_stock()) m, jsonb_array_elements(m -> 'points') p
    where m ->> 'modele' = '00000000-0000-0000-0000-0000000000d1'), '0,1', 'le stock montre ce qui est en route');
select is(public.chercher_telephone('PL0000000Y') #>> '{0,statuts,0,reference}',
  (select reference from public.envoi where id = pg_temp.trf()), 'l''historique cite le transfert');
select throws_ok($$ select pg_temp.transferer('{PL0000000Y}', null) $$, 'P0001',
  'Le téléphone PL0000000Y n''est pas en stock à pgTAP Akwa.', 'un téléphone parti ne repart pas');

reset role;
select lives_ok($$ select prive.recevoir_telephone(pg_temp.trf(), 'PL0000000Y', null) $$,
  'la boutique d''arrivée le reçoit comme un arrivage');
select is((select statut::text from public.unite where code = 'PL0000000Y'), 'en_stock', 'il est en stock');

select * from finish();
rollback;
