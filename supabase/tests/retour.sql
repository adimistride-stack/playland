begin;
-- Les comptages portent sur toute la base : on part d'une base vide, le rollback final la rend.
truncate public.point_de_vente, public.modele, public.categorie, public.operation cascade;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(40);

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
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000000c1', 'quantite');
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le) values
  ('00000000-0000-0000-0000-0000000000f1', 'pgTAP 1', '00000000-0000-0000-0000-0000000000e1', '2026-12-28', 'attendu', now());
insert into public.ligne_envoi (id, envoi, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d1', 4),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000d2', 10);
update public.ligne_envoi set recue = 10 where id = '00000000-0000-0000-0000-0000000000a2';
insert into public.cout_ligne (ligne, prix_achat, devise) values
  ('00000000-0000-0000-0000-0000000000a1', 400, 'EUR'),
  ('00000000-0000-0000-0000-0000000000a2', 5, 'EUR');
insert into public.prix_vente (modele, montant, devise, auteur) values
  ('00000000-0000-0000-0000-0000000000d1', 600, 'EUR', '00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-0000000000d2', 6560, 'XAF', '00000000-0000-0000-0000-00000000000a');
update public.reglage set devise_reference = 'EUR';
delete from public.taux_change;
insert into public.taux_change (devise, taux, debut) values ('XAF', 656, '2026-01-01');
insert into public.planche (id, envoi, auteur) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a');
insert into public.etiquette (code, planche, modele)
  select 'PL0000000' || n, '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000d1'
  from generate_series(1, 4) n;
insert into public.unite (code, modele, envoi, statut)
  select 'PL0000000' || n, '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000f1', 'en_stock'
  from generate_series(1, 4) n;
insert into public.stock_accessoire (point_de_vente, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000d2', 10);

create function pg_temp.envoyer(rang int, nature text, contenu jsonb) returns text language sql as $$
  select synchroniser(jsonb_build_array(jsonb_build_object(
    'id', '20000000-0000-0000-0000-' || lpad(rang::text, 12, '0'), 'nature', nature, 'contenu', contenu,
    'faite_le', now())), now()) -> 'resultats' -> 0 ->> 'refus' $$;
create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select is(pg_temp.envoyer(1, 'vente', '{"paiement": "especes", "articles": [{"code": "PL00000001", "prix": 393600}]}'),
  null, 'vente du téléphone');
select is(pg_temp.envoyer(2, 'retour', '{"code": "PL00000002", "motif": "x", "montant": 0}'),
  'Le téléphone PL00000002 n''est pas vendu : il ne peut pas être retourné.', 'pas de retour sans vente');
select is(pg_temp.envoyer(3, 'retour', '{"code": "PL00000001", "motif": "Panne", "montant": 400000}'),
  'Le montant remboursé va de zéro au prix payé.', 'pas plus que le prix payé');
select is(pg_temp.envoyer(4, 'retour', '{"code": "pl00000001", "motif": "Panne", "montant": 100000, "rembourse": true}'),
  null, 'retour déclaré');
select is((select (synchroniser('[]', now()) -> 'compte' ->> 'encaisse_total')::numeric), 293600::numeric,
  'le remboursement du vendeur sort de l''encaissé');
select is(pg_temp.envoyer(5, 'annulation', '{"vente": "20000000-0000-0000-0000-000000000001", "motif": "x"}'),
  'Un article de cette vente a été retourné.', 'une vente retournée ne s''annule plus');
select is(pg_temp.envoyer(6, 'defectueux', '{"code": "PL00000002", "commentaire": "Écran cassé"}'), null,
  'téléphone défectueux');
select is(pg_temp.envoyer(7, 'defectueux',
  '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 2, "commentaire": "Grillés"}'), null,
  'accessoires défectueux');
select is(pg_temp.envoyer(8, 'defectueux',
  '{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 20, "commentaire": "x"}'),
  'Le stock ne contient pas cette quantité.', 'pas plus que le stock');
-- En rayon : PL3, PL4 et 8 chargeurs. Compté : PL3, un code inconnu et 5 chargeurs.
select is(pg_temp.envoyer(9, 'inventaire', '{"telephones": ["PL00000003", "PL0000000Z"],
  "accessoires": [{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 5}]}'), null, 'inventaire reçu');
select throws_ok($$ select public.retours() $$, '42501', null, 'un vendeur ne lit pas les retours');
select throws_ok($$ select public.inventaires() $$, '42501', null, 'ni les inventaires');
select throws_ok($$ select public.suivre_pertes(current_date, current_date) $$, '42501', null, 'ni les pertes');
select throws_ok($$ select public.decider_ecart(gen_random_uuid(), 'perte') $$, '42501', null, 'ni ne décide');
select is_empty($$ select 1 from public.defaut union all select 1 from public.ligne_inventaire $$, 'tables fermées');

select pg_temp.agir('a');
select lives_ok($$ select public.traiter_retour('20000000-0000-0000-0000-000000000004', 'stock') $$, 'remis en stock');
select throws_ok($$ select public.traiter_retour('20000000-0000-0000-0000-000000000004', 'stock') $$, 'P0001',
  'Ce retour est déjà traité.', 'une seule décision');
select is((select statut::text from public.unite where code = 'PL00000001'), 'en_stock', 'en rayon');
select is((select count(*)::int from public.ligne_inventaire where decision is null), 3,
  'trois écarts : un manquant, un inconnu, trois chargeurs');
select lives_ok($$ select public.decider_ecart(
  (select id from public.ligne_inventaire where code = 'PL00000004'), 'vol') $$, 'vol');
select throws_ok($$ select public.decider_ecart(
  (select id from public.ligne_inventaire where code = 'PL0000000Z'), 'perte') $$, 'P0001', 'Choix inconnu.',
  'un surplus n''est pas une perte');
select lives_ok($$ select public.decider_ecart(
  (select id from public.ligne_inventaire where code is null), 'perte') $$, 'accessoires perdus');
select is((select quantite from public.stock_accessoire
  where point_de_vente = '00000000-0000-0000-0000-0000000000e1'), 5, 'le stock suit');
select is((select statut::text from public.unite where code = 'PL00000004'), 'perdu', 'téléphone perdu');

create temp table suivi on commit drop as select public.suivre_pertes(current_date - 1, current_date + 1) as r;
select is((select sum((p ->> 'quantite')::int)::int from suivi, jsonb_array_elements(r -> 'pertes') p
  where p ->> 'point' = 'pgTAP Douala'), 7, 'défectueux, volé et perdus');
select is((select sum((p ->> 'cout')::numeric) from suivi, jsonb_array_elements(r -> 'pertes') p
  where p ->> 'point' = 'pgTAP Douala'), 825::numeric, 'au coût d''achat');
select is((select p ->> 'nature' from suivi, jsonb_array_elements(r -> 'pertes') p where p ->> 'code' = 'PL00000004'),
  'vol', 'le vol est distingué');
select is((select (s ->> 'potentiel')::numeric from suivi, jsonb_array_elements(r -> 'stock') s
  where s ->> 'nom' = 'pgTAP Douala'), 425::numeric, 'bénéfice potentiel du stock');
select is(
  (select coalesce(sum((x ->> 'quantite')::int), 0)::int from jsonb_array_elements(
    public.analyser(current_date - 1, current_date + 1) -> 'lignes') x where x ->> 'vendeur_nom' = 'pgTAP Vendeur'),
  0, 'la vente retournée sort des analyses');
select is((select x ->> 'attendus' from jsonb_array_elements(public.inventaires()) x
  where x ->> 'vendeur' = 'pgTAP Vendeur'), '10', 'deux téléphones et huit chargeurs attendus');
select is((select jsonb_array_length(public.retours() -> 'defauts') >= 2), true, 'les défauts sont listés');


select is((select jsonb_array_length(x -> 'modeles') from jsonb_array_elements(public.inventaires()) x
  where x ->> 'vendeur' = 'pgTAP Vendeur'), 2, 'le comptage garde chaque modèle');
select is((select jsonb_array_length(public.inventaires('00000000-0000-0000-0000-0000000000e1'))), 1,
  'la liste suit la boutique choisie');
select throws_ok($$ select public.demander_recomptage(gen_random_uuid()) $$, 'P0001', null,
  'sans écart ouvert, rien à recompter');
select pg_temp.agir('b');
select throws_ok($$ select public.corriger_ecart(gen_random_uuid(), 'perte', 'x') $$, '42501', null,
  'un vendeur ne corrige pas');
select throws_ok($$ select public.demander_recomptage(gen_random_uuid()) $$, '42501', null, 'ni ne fait recompter');
select is(pg_temp.envoyer(10, 'inventaire', '{"telephones": [], "accessoires": []}'), null, 'second inventaire');
select pg_temp.agir('a');
select lives_ok($$ select public.demander_recomptage('20000000-0000-0000-0000-000000000010') $$, 'recomptage demandé');
select lives_ok($$ select public.corriger_ecart((select id from public.ligne_inventaire
  where inventaire = '20000000-0000-0000-0000-000000000010' and code is null), 'perte', ' Recompté ') $$,
  'correction commentée');
select is((select commentaire from public.ligne_inventaire
  where inventaire = '20000000-0000-0000-0000-000000000010' and code is null), 'Recompté', 'le commentaire reste');

select * from finish();
rollback;
