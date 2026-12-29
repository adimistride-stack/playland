begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(7);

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

select * from finish();
rollback;
