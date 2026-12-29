begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(36);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000c', 'autre@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-0000000000e2', 'pgTAP Dakar', 'Dakar', 'SN', 'XOF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e1'),
  ('00000000-0000-0000-0000-00000000000c', 'vendeur', 'Autre', '00000000-0000-0000-0000-0000000000e2');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000000c1', 'quantite'),
  ('00000000-0000-0000-0000-0000000000d3', 'pgTAP', 'Absent', '00000000-0000-0000-0000-0000000000c1', 'unite');
insert into public.code_barres (code, modele) values ('pgtap-boite', '00000000-0000-0000-0000-0000000000d1');
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le) values
  ('00000000-0000-0000-0000-0000000000f1', 'pgTAP 1', '00000000-0000-0000-0000-0000000000e1', '2026-12-28', 'attendu', now()),
  ('00000000-0000-0000-0000-0000000000f3', 'pgTAP 3', '00000000-0000-0000-0000-0000000000e1', '2026-12-29', 'attendu', now()),
  ('00000000-0000-0000-0000-0000000000f2', 'pgTAP 2', '00000000-0000-0000-0000-0000000000e2', '2026-12-28', 'attendu', now());
insert into public.ligne_envoi (id, envoi, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d1', 2),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d2', 20),
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000d1', 1);
insert into public.ligne_envoi (id, envoi, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000f3', '00000000-0000-0000-0000-0000000000d2', 10);
-- Frais de 100 sur 1000 d'achat : dix pour cent partout dans le premier envoi.
insert into public.cout_ligne (ligne, prix_achat, devise) values
  ('00000000-0000-0000-0000-0000000000a1', 450, 'EUR'),
  ('00000000-0000-0000-0000-0000000000a2', 5, 'EUR'),
  ('00000000-0000-0000-0000-0000000000a3', 431.17, 'EUR'),
  ('00000000-0000-0000-0000-0000000000a4', 8.5, 'EUR');
insert into public.cout_frais (envoi, nature, montant, devise) values
  ('00000000-0000-0000-0000-0000000000f1', 'transport', 100, 'EUR');
insert into public.prix_vente (modele, montant, devise, auteur) values
  ('00000000-0000-0000-0000-0000000000d1', 600, 'EUR', '00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-0000000000d2', 6560, 'XAF', '00000000-0000-0000-0000-00000000000a');
update public.reglage set devise_reference = 'EUR';
delete from public.taux_change;
insert into public.taux_change (devise, taux, debut) values ('XAF', 656, '2026-12-01'), ('XOF', 656, '2026-12-01');
insert into public.planche (id, envoi, auteur) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-0000000000b3', null, '00000000-0000-0000-0000-00000000000a');
insert into public.etiquette (code, planche, modele) values
  ('PL00000001', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1'),
  ('PL00000002', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1'),
  ('PL00000003', '00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000d1'),
  ('PL00000004', '00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000d1'),
  ('PL00000005', '00000000-0000-0000-0000-0000000000b3', null);
insert into public.unite (code, modele, envoi) values
  ('PL00000001', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1'),
  ('PL00000003', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f2');

-- Envoie une opération comme le fait un téléphone et rend le motif de refus, ou null.
create function pg_temp.envoyer(rang int, nature text, contenu jsonb, retard interval default '0') returns text
  language sql as $$
  select synchroniser(jsonb_build_array(jsonb_build_object(
      'id', '10000000-0000-0000-0000-' || lpad(rang::text, 12, '0'), 'nature', nature,
      'contenu', '{"envoi": "00000000-0000-0000-0000-0000000000f1"}'::jsonb || contenu,
      'faite_le', '2026-12-28T08:00:00Z')), now() - retard) -> 'resultats' -> 0 ->> 'refus' $$;
create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

create function pg_temp.vendre(rang int, articles jsonb) returns text language sql as $$
  select pg_temp.envoyer(rang, 'vente', jsonb_build_object('articles', articles)) $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select is(pg_temp.vendre(1, '[{"code": "PL00000001", "prix": 393600}]'), 'Le téléphone PL00000001 n''est pas encore réceptionné.',
  'un téléphone en transit ne se vend pas');
select is(pg_temp.envoyer(2, 'telephone_recu', '{"code": "PL00000001"}'), null, 'il arrive');
select is(pg_temp.envoyer(3, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 20}'), null,
  'avec vingt chargeurs');
select is(synchroniser('[]', now()) #> '{stock,modeles,1}', '{"modele": "00000000-0000-0000-0000-0000000000d1",
  "nom": "pgTAP Téléphone", "par_unite": true, "photo": null, "prix": 393600, "codes": ["PGTAP-BOITE"], "quantite": 0,
  "telephones": [{"code": "PL00000001", "imeis": []}]}', 'le vendeur voit son stock au prix de sa boutique');
select ok(synchroniser('[]', now())::text !~ '431|495|cout|achat|benefice', 'sans aucun coût');
select is((select count(*)::int from vente) + (select count(*)::int from ligne_vente) + (select count(*)::int from cout_vente), 0,
  'les tables lui restent fermées');
select throws_ok($$ select * from prive.couts_envoi('00000000-0000-0000-0000-0000000000f1') $$, '42501', null, 'comme le calcul des coûts');
select throws_ok($$ select * from couts_envoi('00000000-0000-0000-0000-0000000000f1') $$, '42501', null, 'même par sa version publique');

select is(pg_temp.vendre(4, '[{"code": "pl00000001", "prix": 393600}]'), null, 'le téléphone est vendu');
select is(pg_temp.vendre(4, '[{"code": "pl00000001", "prix": 393600}]'), null, 'la même vente renvoyée ne compte qu''une fois');
select is(pg_temp.vendre(5, '[{"code": "PL00000001", "prix": 393600}]'), 'Le téléphone PL00000001 est déjà vendu.', 'il ne se vend pas deux fois');
select is(pg_temp.vendre(6, '[{"code": "PL99999999", "prix": 1000}]'), 'Téléphone inconnu : PL99999999.', 'ni un inconnu');
select is(pg_temp.vendre(7, '[{"code": "PL00000003", "prix": 1000}]'), 'Le téléphone PL00000003 appartient à un autre point de vente.',
  'ni celui d''une autre boutique');
select is(synchroniser('[]', now()) #> '{stock,vendus}', '["PL00000001"]', 'le téléphone du vendeur saura le dire');
select is(synchroniser('[]', now()) #>> '{receptions,0,telephones,0,recu}', 'true', 'un téléphone vendu reste compté comme reçu');

select is(pg_temp.vendre(8, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 4, "prix": 6560}]'), null, 'quatre chargeurs sont vendus');
select is(pg_temp.vendre(9, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 17, "prix": 6560}]'),
  'Stock insuffisant : il reste 16 pgTAP Chargeur sur 17 demandés.', 'pas plus que le stock');
select is(pg_temp.vendre(10, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": -1, "prix": 6560}]'),
  'La quantité vendue n''est pas valable.', 'ni moins d''un');
select is(pg_temp.vendre(11, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 1, "prix": 0.5}]'),
  'Le prix de vente n''est pas valable.', 'un prix suit les décimales de sa devise');
select is(pg_temp.vendre(12, '[]'), 'Une vente contient de 1 à 100 articles.', 'une vente n''est pas vide');
select is(pg_temp.vendre(13, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 1, "prix": 6560}, {"code": "PL00000001", "prix": 1}]'),
  'Le téléphone PL00000001 est déjà vendu.', 'un article refusé refuse toute la vente');

-- Un second arrivage, plus cher : il reste 16 pièces à 5,5 et 10 à 8,5.
select is(pg_temp.envoyer(14, 'accessoires_recus',
  '{"envoi": "00000000-0000-0000-0000-0000000000f3", "modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 10}'), null, 'un second arrivage entre en stock');
select is(pg_temp.vendre(15, '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 13, "prix": 7000}]'), null, 'treize chargeurs partent');

select pg_temp.agir('a');
select results_eq($$ select l.quantite, l.prix, l.prix_catalogue, round(c.cout, 2), round(c.benefice, 2), c.devise
    from ligne_vente l join cout_vente c on c.ligne = l.id order by l.vente $$,
  $$ values (1, 393600::numeric, 393600::numeric, 495.00, 105.00, 'EUR'),
    (4, 6560, 6560, 22.00, 18.00, 'EUR'),
    (13, 7000, 6560, 86.50, 52.22, 'EUR') $$,
  'coût exact pour un téléphone, moyen pour un accessoire, prix changé visible');
select is((select statut::text from unite where code = 'PL00000001'), 'vendu', 'le téléphone est vendu');
select is((select quantite from stock_accessoire where modele = '00000000-0000-0000-0000-0000000000d2'
  and point_de_vente = '00000000-0000-0000-0000-0000000000e1'), 13, 'le stock a baissé');
select results_eq($$ select vendeur, devise, vendue_le from vente where id = '10000000-0000-0000-0000-000000000004' $$,
  $$ values ('00000000-0000-0000-0000-00000000000b'::uuid, 'XAF', '2026-12-28T08:00:00Z'::timestamptz) $$, 'la vente garde vendeur, devise et heure');
select is((select count(*)::int from vente), 3, 'une vente refusée ne laisse rien');
select is((select count(*)::int from operation where nature = 'vente' and refus is not null), 9, 'mais son motif est gardé');

select fixer_taux('XAF', 700);
select is((select round(sum(benefice), 2) from cout_vente), 175.22, 'un taux qui change ne change pas un bénéfice passé');

reset role;
delete from public.taux_change where devise = 'XOF';
insert into public.cout_taux (envoi, devise, taux) values ('00000000-0000-0000-0000-0000000000f2', 'EUR', 1);
set local role authenticated;
select pg_temp.agir('c');
select is(pg_temp.envoyer(20, 'telephone_recu', '{"envoi": "00000000-0000-0000-0000-0000000000f2", "code": "PL00000003"}'), null, 'à Dakar, un téléphone arrive');
select is(synchroniser('[]', now()) #> '{stock,modeles,0,prix}', 'null', 'sans taux, il n''a pas de prix');
select is(pg_temp.vendre(21, '[{"code": "PL00000003", "prix": 300000}]'), null, 'il se vend quand même');
select pg_temp.agir('a');
select is((select count(*)::int from cout_vente), 3, 'son bénéfice attend le taux');
select fixer_taux('XOF', 600);
select is((select round(c.benefice, 2) from cout_vente c join ligne_vente l on l.id = c.ligne
  where l.vente = '10000000-0000-0000-0000-000000000021'), 68.83, 'il est calculé dès que le taux est saisi');
select throws_ok($$ delete from vente $$, '42501', null, 'rien ne s''efface');

select * from finish();
rollback;
