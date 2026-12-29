begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(37);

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
  ('00000000-0000-0000-0000-0000000000f2', 'pgTAP 2', '00000000-0000-0000-0000-0000000000e2', '2026-12-28', 'attendu', now());
insert into public.ligne_envoi (id, envoi, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d1', 2),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d2', 20),
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000d1', 1);
insert into public.cout_ligne (ligne, prix_achat, devise) values ('00000000-0000-0000-0000-0000000000a1', 431.17, 'EUR');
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

set local role authenticated;
select pg_temp.agir('b');
select is(pg_temp.envoyer(1, 'telephone_recu', '{"code": "PL00000002"}'), null, 'un téléphone sur deux arrive');
select is(pg_temp.envoyer(2, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 23}'), null, 'et trois chargeurs de trop');
select is(pg_temp.envoyer(3, 'produit_inconnu', '{"code": "3700000000001", "commentaire": " boîte rouge "}'), null, 'un code inconnu se signale');
select is(pg_temp.envoyer(4, 'produit_inconnu', '{"code": "3700000000001"}'), null, 'deux fois sans doublon');
select is(pg_temp.envoyer(5, 'produit_inconnu', '{"code": "https://exemple.invalid/"}'), null, 'même si ce n''est pas un code-barres');
select is(synchroniser('[]', now()) #> '{receptions,0,signalements,0}', '{"code": "3700000000001", "traite": false, "nom": null}',
  'le vendeur voit que son signalement attend');
select is((select count(*)::int from signalement), 0, 'la table lui reste fermée');
select throws_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000003', null, null, null, null) $$, '42501', null,
  'et il ne traite rien');
select throws_ok($$ select rouvrir_reception('00000000-0000-0000-0000-0000000000f1') $$, '42501', null, 'ni ne rouvre une réception');
select throws_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000001', true) $$, '42501', null, 'ni ne déclare une perte');

select pg_temp.agir('a');
select throws_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000001', true) $$, 'P0001',
  'La réception de cet envoi n''est pas clôturée.', 'rien n''est perdu avant la clôture');

select pg_temp.agir('c');
select is(pg_temp.envoyer(6, 'reception_cloturee', '{}'), 'Cet envoi n''est pas attendu dans votre point de vente.',
  'une autre boutique ne clôture pas');
select pg_temp.agir('b');
select is(pg_temp.envoyer(7, 'reception_cloturee', '{}'), null, 'le vendeur clôture');
select is(pg_temp.envoyer(8, 'reception_cloturee', '{}'), null, 'une seconde clôture ne change rien');
select is(synchroniser('[]', now()) -> 'receptions', '[]', 'l''envoi quitte sa liste');
select is(pg_temp.envoyer(9, 'telephone_recu', '{"code": "PL00000001"}'),
  'La réception de cet envoi est clôturée. Demandez à votre administrateur de la rouvrir.', 'un scan tardif est expliqué');

select pg_temp.agir('a');
select is((select avant from historique where action = 'réception clôturée'),
  '{"lignes": [{"modele": "00000000-0000-0000-0000-0000000000d1", "attendue": 2, "recue": 1},
    {"modele": "00000000-0000-0000-0000-0000000000d2", "attendue": 20, "recue": 23}], "manquants": ["PL00000001"]}',
  'le rapport dit ce qui manque, ce qui dépasse et quel téléphone');
select is((select statut::text from unite where code = 'PL00000001'), 'en_transit', 'le manquant reste en transit');
select throws_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000002', true) $$, 'P0001',
  'Le téléphone PL00000002 ne manque pas dans cet envoi.', 'un téléphone reçu ne se déclare pas perdu');
select lives_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000001', true) $$, 'le manquant est déclaré perdu');
select lives_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000001', false) $$, 'une erreur se défait');
select lives_ok($$ select declarer_manquant('00000000-0000-0000-0000-0000000000f1', 'PL00000001', true) $$, 'il est perdu pour de bon');

select throws_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000d3', null, null, null) $$,
  'P0001', 'Ce modèle ne figure pas dans l''envoi : donnez la quantité envoyée et le prix d''achat.', 'un modèle oublié demande son coût');
select throws_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000d3', 1, 10.001, 'EUR') $$,
  '23514', 'Trop de décimales pour cette devise.', 'dans une devise juste');
select lives_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000d3', 1, 100, 'EUR') $$,
  'l''envoi est corrigé');
select throws_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000003', null, null, null, null) $$, 'P0001',
  'Ce signalement est déjà traité.', 'une seule fois');
select lives_ok($$ select traiter_signalement('10000000-0000-0000-0000-000000000005', null, null, null, null) $$, 'un autre est classé');
select is((select modele from code_barres where code = '3700000000001'), '00000000-0000-0000-0000-0000000000d3'::uuid, 'le code est rattaché au modèle');
select is((select count(*)::int from couts_envoi('00000000-0000-0000-0000-0000000000f1')), 2, 'le modèle ajouté a son coût');
select lives_ok($$ select rouvrir_reception('00000000-0000-0000-0000-0000000000f1') $$, 'la réception se rouvre');

select pg_temp.agir('b');
select is(synchroniser('[]', now()) #>> '{receptions,0,signalements,0,nom}', 'pgTAP Absent', 'le vendeur voit la réponse');
select is(pg_temp.envoyer(10, 'telephone_recu', '{"code": "PL00000001"}'), null, 'le téléphone perdu est retrouvé');
select pg_temp.agir('a');
select is((select statut::text from unite where code = 'PL00000001'), 'en_stock', 'il entre en stock');
select is((select commentaire from signalement where code = '3700000000001'), 'boîte rouge', 'le commentaire est gardé');

select pg_temp.agir('b');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('signalements', 'autre.jpg') $$, '42501', null, 'une photo porte l''identifiant de son signalement');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('signalements', '10000000-0000-0000-0000-000000000003') $$, 'le vendeur la dépose');
select is((select count(*)::int from storage.objects where bucket_id = 'signalements'), 0, 'sans relire celles des autres');

select * from finish();
rollback;
