begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-0000000000e2', 'pgTAP Autre', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e1');

create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;

grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('a');
select is(public.ajouter_appareils('00000000-0000-0000-0000-0000000000e1', '[
  {"marque": "pgTAP", "nom": "Un", "batterie": 80, "prix_achat": 100, "devise": "EUR", "imei": "356938035643809"},
  {"marque": "pgTAP", "nom": "Un", "prix_achat": 120, "devise": "EUR"}]'), 2, 'deux appareils, deux prix d''achat');
select is((select count(*) from public.cout_ligne c join public.ligne_envoi l on l.id = c.ligne
  join public.modele m on m.id = l.modele where m.marque = 'pgTAP'), 2::bigint, 'chaque prix est gardé');
select throws_ok($$ select public.ajouter_appareils('00000000-0000-0000-0000-0000000000e1',
  '[{"marque": "pgTAP", "nom": "Un", "imei": "356938035643809"}]') $$, 'P0001', null, 'un IMEI ne sert qu''une fois');

select pg_temp.agir('b');
select is(public.ajouter_appareils('00000000-0000-0000-0000-0000000000e2',
  '[{"marque": "pgTAP", "nom": "Deux", "prix_achat": 5, "devise": "EUR", "remarque": "x"}]'), 1, 'le vendeur ajoute');

reset role;
select is((select e.point_de_vente from public.unite u join public.envoi e on e.id = u.envoi
  join public.modele m on m.id = u.modele where m.nom = 'Deux' and u.statut = 'en_stock'),
  '00000000-0000-0000-0000-0000000000e1'::uuid, 'dans sa boutique seulement');
select is((select count(*) from public.cout_ligne c join public.ligne_envoi l on l.id = c.ligne
  join public.modele m on m.id = l.modele where m.nom = 'Deux'), 0::bigint, 'sans prix d''achat');
select is((select count(*) from public.fiche_telephone where remarque = 'x'), 0::bigint, 'sans remarque');

set local role authenticated;
select pg_temp.agir('a');
reset role;
insert into public.modele (marque, nom, categorie, suivi)
  select 'pgTAP', 'Câble', c.id, 'quantite' from public.categorie c limit 1;
set local role authenticated;
select is(public.ajouter_appareils('00000000-0000-0000-0000-0000000000e1', '[
  {"marque": "pgTAP", "nom": "Trois", "prix_achat": 100, "prix_vente": 90000, "devise": "XAF"},
  {"marque": "pgTAP", "nom": "Trois", "prix_achat": 300, "prix_vente": 60000, "devise": "XAF"},
  {"marque": "pgTAP", "nom": "Câble", "quantite": 4, "prix_achat": 100, "prix_vente": 2000, "devise": "XAF"}]',
  '[{"nature": "transport", "montant": 80, "devise": "XAF"}]'), 6, 'téléphones et accessoires');
select throws_ok($$ select public.ajouter_appareils('00000000-0000-0000-0000-0000000000e1',
  '[{"marque": "pgTAP", "nom": "Câble"}]') $$, 'P0001', null, 'un accessoire demande une quantité');
select is(public.ajouter_appareils('00000000-0000-0000-0000-0000000000e1',
  '[{"marque": "pgTAP", "nom": "Trois", "prix_vente": 50000, "devise": "XAF"}]', null, true), 1, 'en envoi');
reset role;
select is((select sum(f.montant) from public.cout_frais f join public.envoi e on e.id = f.envoi
  where e.point_de_vente = '00000000-0000-0000-0000-0000000000e1'), 80::numeric, 'les frais se partagent sans reste');
select is((select s.quantite from public.stock_accessoire s join public.modele m on m.id = s.modele
  where m.nom = 'Câble' and m.marque = 'pgTAP'), 4, 'les accessoires sont en stock');
select is((select count(*) from public.unite u join public.modele m on m.id = u.modele
  where m.nom = 'Trois' and u.statut = 'en_transit'), 1::bigint, 'le téléphone envoyé est en transit');
select is((select array_agg(v.value::numeric order by v.value::numeric)
  from jsonb_array_elements(prive.stock('00000000-0000-0000-0000-0000000000e1') -> 'modeles') m,
    jsonb_each_text(m -> 'prix_telephones') v where m ->> 'nom' = 'Trois'),
  array[60000, 90000]::numeric[], 'le vendeur reçoit le prix de chaque téléphone');

select * from finish();
rollback;
