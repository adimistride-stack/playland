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
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'pgTAP Vendeur', '00000000-0000-0000-0000-0000000000e1');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000000c1', 'quantite');
insert into public.prix_vente (modele, montant, devise, auteur) values
  ('00000000-0000-0000-0000-0000000000d2', 6560, 'XAF', '00000000-0000-0000-0000-00000000000a');
insert into public.stock_accessoire (point_de_vente, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000d2', 10);
update public.reglage set devise_reference = 'EUR';
delete from public.taux_change;
insert into public.taux_change (devise, taux, debut) values ('XAF', 656, '2026-01-01');

-- Le vendeur vend deux chargeurs puis déclare deux versements, dont un en euros.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
create temp table reponse on commit drop as select public.synchroniser(jsonb_build_array(
  jsonb_build_object('id', '00000000-0000-0000-0000-000000000101', 'nature', 'vente', 'faite_le', now(),
    'contenu', jsonb_build_object('paiement', 'especes', 'articles', jsonb_build_array(
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d2', 'quantite', 2, 'prix', 6560)))),
  jsonb_build_object('id', '00000000-0000-0000-0000-000000000102', 'nature', 'versement', 'faite_le', now(),
    'contenu', jsonb_build_object('montant', 10, 'devise', 'EUR', 'date', current_date, 'moyen', 'virement')),
  jsonb_build_object('id', '00000000-0000-0000-0000-000000000103', 'nature', 'versement', 'faite_le', now(),
    'contenu', jsonb_build_object('montant', 0.5, 'devise', 'XAF', 'date', current_date, 'moyen', 'especes'))
), now()) as r;

select is((select r -> 'resultats' -> 1 ->> 'refus' from reponse), null, 'un versement se déclare');
select is((select r -> 'resultats' -> 2 ->> 'refus' from reponse), 'Le montant du versement n''est pas valable.',
  'pas de décimales en francs CFA');
select is((select (r -> 'compte' ->> 'encaisse_total')::numeric from reponse), 13120::numeric, 'encaissé au prix payé');
select is((select (r -> 'compte' ->> 'verse')::numeric from reponse), 0::numeric,
  'un versement non confirmé ne réduit rien');
select throws_ok($$ select public.analyser(current_date, current_date) $$, '42501', null,
  'un vendeur ne lit aucune analyse');
select throws_ok($$ select public.comptes_vendeurs(current_date, current_date) $$, '42501', null,
  'ni les comptes des autres');
select is_empty($$ select 1 from public.versement $$, 'ni la table des versements');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select is(
  (select (x ->> 'quantite')::int from jsonb_array_elements(
    public.analyser((now() at time zone 'Europe/Paris')::date - 1, (now() at time zone 'Europe/Paris')::date) -> 'lignes') x
    where x ->> 'vendeur_nom' = 'pgTAP Vendeur'), 2, 'la vente entre dans l''analyse');
select lives_ok($$ select public.traiter_versement('00000000-0000-0000-0000-000000000102', true) $$, 'confirmer');
select is((select montant_du from public.versement where id = '00000000-0000-0000-0000-000000000102'), 6560::numeric,
  'converti au taux du jour et conservé');
select throws_ok($$ select public.traiter_versement('00000000-0000-0000-0000-000000000102', false, 'x') $$, 'P0001',
  'Ce versement est déjà traité.', 'une seule réponse');
select is(
  (select (x ->> 'encaisse_total')::numeric - (x ->> 'verse')::numeric
    from jsonb_array_elements(public.comptes_vendeurs(current_date, current_date)) x
    where x ->> 'nom' = 'pgTAP Vendeur'), 6560::numeric, 'le solde dû');

-- Un paiement mobile reçu par le responsable ne s'ajoute pas à ce que doit le vendeur.
select lives_ok($$ select public.choisir_destinataire_mobile('responsable') $$, 'choisir le destinataire');
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
select throws_ok($$ select public.choisir_destinataire_mobile('vendeur') $$, '42501', null,
  'un vendeur ne le change pas');
select public.synchroniser(jsonb_build_array(
  jsonb_build_object('id', '00000000-0000-0000-0000-000000000104', 'nature', 'vente', 'faite_le', now(),
    'contenu', jsonb_build_object('paiement', 'orange_money', 'articles', jsonb_build_array(
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d2', 'quantite', 1, 'prix', 6560))))), now());
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select is(
  (select (x ->> 'encaisse_total')::numeric
    from jsonb_array_elements(public.comptes_vendeurs(current_date, current_date)) x
    where x ->> 'nom' = 'pgTAP Vendeur'), 13120::numeric, 'le solde ne compte pas ce paiement');

select * from finish();
rollback;
