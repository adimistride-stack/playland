begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(46);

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

set local role anon;
select throws_ok($$ select synchroniser('[]', now()) $$, '42501', null, 'sans connexion, rien ne se synchronise');

set local role authenticated;
select pg_temp.agir('a');
select throws_ok($$ select synchroniser('[]', now()) $$, '42501', 'Réservé aux vendeurs.', 'un administrateur ne réceptionne pas');

select pg_temp.agir('b');
select is(synchroniser('[]', now()) -> 'receptions' -> 0 ->> 'reference', 'pgTAP 1', 'le vendeur reçoit son envoi');
select is(jsonb_array_length(synchroniser('[]', now()) -> 'receptions'), 1, 'et pas celui d''une autre boutique');
select ok(synchroniser('[]', now())::text !~ '431|cout|achat|benefice', 'sans aucun coût');
select is(synchroniser('[]', now()) #>> '{receptions,0,lignes,0,nom}', 'Chargeur', 'le modèle est nommé sans sa marque');
select is((select m ->> 'marque' from jsonb_array_elements(synchroniser('[]', now()) #> '{stock,modeles}') m
  where m ->> 'nom' = 'Chargeur'), 'pgTAP', 'le stock donne la marque à part');
select is(synchroniser('[]', now()) #> '{receptions,0,lignes,1,codes}', '["PGTAP-BOITE"]', 'avec les codes des boîtes');
select is(jsonb_array_length(synchroniser('[]', now()) #> '{receptions,0,telephones}'), 2, 'et les téléphones attendus');
select is((select count(*)::int from unite) + (select count(*)::int from operation) + (select count(*)::int from imei)
  + (select count(*)::int from stock_accessoire), 0, 'les tables elles-mêmes lui restent fermées');
select throws_ok($$ select prive.recevoir_telephone(null, null, null) $$, '42501', null, 'comme les fonctions internes');

select is(pg_temp.envoyer(1, 'telephone_recu', '{"code": "pl00000001"}'), null, 'un téléphone scanné au départ est reçu');
select is(pg_temp.envoyer(1, 'telephone_recu', '{"code": "pl00000001"}'), null, 'la même opération renvoyée est acceptée');
select is(pg_temp.envoyer(2, 'telephone_recu', '{"code": "PL00000001"}'),
  'Le téléphone PL00000001 est déjà réceptionné.', 'un second scan est refusé');
select is(pg_temp.envoyer(2, 'telephone_recu', '{"code": "PL00000001"}'),
  'Le téléphone PL00000001 est déjà réceptionné.', 'un refus renvoyé donne la même réponse');
select is(pg_temp.envoyer(3, 'telephone_recu', '{"code": "PL00000002"}'), null, 'une étiquette de l''envoi, non scannée au départ, suffit');
select is(pg_temp.envoyer(4, 'telephone_recu', '{"code": "PL00000003"}'),
  'Le téléphone PL00000003 appartient à un autre envoi.', 'un téléphone attendu ailleurs déclenche une alerte');
select is(pg_temp.envoyer(5, 'telephone_recu', '{"code": "PL00000004"}'),
  'L''étiquette PL00000004 est préparée pour un autre envoi.', 'une étiquette d''un autre envoi aussi');
select is(pg_temp.envoyer(6, 'telephone_recu', '{"code": "PL99999999"}'), 'Étiquette inconnue : PL99999999.', 'un code inconnu est refusé');
select is(pg_temp.envoyer(7, 'telephone_recu', '{"code": "PL00000005"}'),
  'Le modèle du téléphone PL00000005 ne figure pas dans cet envoi.', 'une étiquette à l''avance demande un modèle');
select is(pg_temp.envoyer(8, 'telephone_recu', '{"code": "PL00000005", "modele": "00000000-0000-0000-0000-0000000000d3"}'),
  'Le modèle du téléphone PL00000005 ne figure pas dans cet envoi.', 'de cet envoi');
select is(pg_temp.envoyer(9, 'telephone_recu', '{"code": "PL00000005", "modele": "00000000-0000-0000-0000-0000000000d1"}'),
  null, 'elle entre alors en stock, même en surplus');

select is(pg_temp.envoyer(10, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 25}'), null,
  'les accessoires se reçoivent par quantité');
select is(pg_temp.envoyer(11, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": -3}'), null,
  'une erreur se corrige');
select is(pg_temp.envoyer(12, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": -23}'),
  'La quantité reçue n''est pas valable.', 'jamais sous zéro');
select is(pg_temp.envoyer(13, 'accessoires_recus', '{"modele": "00000000-0000-0000-0000-0000000000d1", "quantite": 1}'),
  'Cet accessoire ne figure pas dans cet envoi.', 'un téléphone ne se reçoit pas par quantité');
select is(synchroniser('[]', now()) #>> '{receptions,0,lignes,0,recue}', '22', 'le total est rendu au téléphone');

select is(pg_temp.envoyer(14, 'imeis', '{"code": "PL00000001", "imeis": ["490154203237518", "356938035643809"]}'), null,
  'un téléphone a deux IMEI');
select is(pg_temp.envoyer(15, 'imeis', '{"code": "PL00000002", "imeis": ["490154203237518"]}'),
  'L''IMEI 490154203237518 est déjà celui d''un autre téléphone.', 'un IMEI ne sert qu''une fois');
select is(pg_temp.envoyer(16, 'imeis', '{"code": "PL00000002", "imeis": ["490154203237517"]}'),
  'Un téléphone a deux IMEI au plus, de 15 chiffres.', 'sa clé est contrôlée');
select is(pg_temp.envoyer(17, 'imeis', '{"code": "PL00000003", "imeis": []}'),
  'Le téléphone PL00000003 n''est pas dans votre point de vente.', 'celui d''une autre boutique ne se touche pas');

select is(pg_temp.envoyer(18, 'reception_annulee', '{"code": "PL00000001"}'), null, 'un scan se défait');
select is(pg_temp.envoyer(19, 'reception_annulee', '{"code": "PL00000005"}'), null, 'une étiquette à l''avance redevient libre');
select is(pg_temp.envoyer(20, 'reception_annulee', '{"code": "PL00000005"}'),
  'Le téléphone PL00000005 n''est pas en stock dans cet envoi.', 'une seule fois');

select is(pg_temp.envoyer(21, 'telephone_recu', '{"code": "PL00000001", "envoi": "pas un identifiant"}'),
  'Le serveur a refusé cette opération.', 'une opération mal formée ne bloque pas les suivantes');
select is(pg_temp.envoyer(22, 'vente_future', '{}'), 'Opération inconnue. Mettez l''application à jour.', 'une nature inconnue non plus');
select is(synchroniser('[]', now() - interval '2 hours') ->> 'horloge_decalee', 'true', 'une horloge décalée est signalée');
select is(synchroniser('[]', now() + interval '9 minutes') ->> 'horloge_decalee', 'false', 'neuf minutes sont tolérées');
select is(pg_temp.envoyer(23, 'telephone_recu', '{"code": "PL00000001"}', '3 hours'), null, 'elle ne bloque pas le travail');

select pg_temp.agir('c');
select is(pg_temp.envoyer(24, 'telephone_recu', '{"code": "PL00000001"}'),
  'Cet envoi n''est pas attendu dans votre point de vente.', 'une autre boutique ne reçoit pas cet envoi');

select pg_temp.agir('a');
select results_eq($$ select code, statut::text, au_depart from unite where envoi = '00000000-0000-0000-0000-0000000000f1' order by code $$,
  $$ values ('PL00000001', 'en_stock', true), ('PL00000002', 'en_stock', false) $$, 'chaque téléphone a son statut');
select is((select quantite from stock_accessoire where modele = '00000000-0000-0000-0000-0000000000d2'
  and point_de_vente = '00000000-0000-0000-0000-0000000000e1'), 22, 'les accessoires sont en stock');
select is((select count(*)::int from operation where auteur = '00000000-0000-0000-0000-00000000000b'), 23, 'chaque opération est gardée une fois');
select results_eq($$ select faite_le, horloge_decalee, decalage from operation where id = '10000000-0000-0000-0000-000000000023' $$,
  $$ values ('2026-12-28T08:00:00Z'::timestamptz, true, interval '-3 hours') $$, 'avec l''heure du téléphone et son décalage');
select is((select count(*)::int from historique where action = 'téléphone reçu' and auteur = '00000000-0000-0000-0000-00000000000b'), 4,
  'l''historique garde chaque réception');
select throws_ok($$ delete from operation $$, '42501', null, 'rien ne s''efface');

select * from finish();
rollback;
