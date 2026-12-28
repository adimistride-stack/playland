begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(28);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.profil (id, role, nom) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Un', '00000000-0000-0000-0000-0000000000c1', 'unite');
-- Un état connu, quelles que soient les données du poste.
delete from public.taux_change;
insert into public.taux_change (devise, taux) values ('XAF', 655.957);
update public.reglage set devise_reference = 'EUR';
insert into public.point_de_vente (nom, ville, pays, devise) values
  ('pgTAP Douala', 'Douala', 'CM', 'XAF'), ('pgTAP New York', 'New York', 'US', 'USD');

set local role anon;
select throws_ok('select * from public.prix_vente', '42501', null, 'anon ne lit aucun prix');
select throws_ok('select * from public.taux_change', '42501', null, 'anon ne lit aucun taux');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select lives_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 899.99, 'EUR') $$,
  'l''administrateur fixe un prix en euros');
select results_eq($$ select devise, montant from prix_convertis('00000000-0000-0000-0000-0000000000d1')
    where devise in ('XAF', 'USD') $$,
  $$ values ('USD', null::numeric), ('XAF', 590355::numeric) $$,
  'le prix est converti sans décimales en FCFA, et sans taux il n''est pas inventé');
select lives_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 600000, 'XAF') $$,
  'puis en FCFA');
select results_eq($$ select montant, devise from prix_actuel where modele = '00000000-0000-0000-0000-0000000000d1' $$,
  $$ values (600000::numeric, 'XAF') $$, 'le dernier prix est en vigueur');
select results_eq($$ select montant from prix_convertis('00000000-0000-0000-0000-0000000000d1') where devise = 'EUR' $$,
  $$ values (914.69::numeric) $$, 'et se convertit en euros avec deux décimales');
select results_eq($$ select montant, auteur from prix_vente where modele = '00000000-0000-0000-0000-0000000000d1'
    order by debut $$,
  $$ values (899.99::numeric, '00000000-0000-0000-0000-00000000000a'::uuid),
            (600000::numeric, '00000000-0000-0000-0000-00000000000a'::uuid) $$,
  'l''ancien prix reste, avec son auteur');
select lives_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 600000, 'XAF') $$,
  'le même prix envoyé deux fois est accepté');
select is((select count(*)::int from prix_vente where modele = '00000000-0000-0000-0000-0000000000d1'), 2,
  'sans rien ajouter');
select throws_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 100.5, 'XAF') $$, '23514', null,
  'pas de centimes en FCFA');
select throws_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 0, 'EUR') $$, '23514', null,
  'un prix nul est refusé');
select throws_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 10, 'GBP') $$, '23503', null,
  'une devise inconnue est refusée');
select throws_ok($$ update prix_vente set montant = 1 $$, '42501', null, 'un prix passé ne se modifie pas');
select throws_ok($$ delete from prix_vente $$, '42501', null, 'ni ne se supprime');

select lives_ok($$ select fixer_taux('USD', 1.08) $$, 'l''administrateur fixe un taux');
select lives_ok($$ select fixer_taux('USD', 1.1) $$, 'puis le met à jour');
select is((select count(*)::int from taux_change where devise = 'USD'), 2, 'l''ancien taux reste');
select results_eq($$ select montant from prix_convertis('00000000-0000-0000-0000-0000000000d1') where devise = 'USD' $$,
  $$ values (1006.16::numeric) $$, 'le prix suit le taux en vigueur');
select results_eq($$ select taux from taux_en_vigueur where devise = 'USD' $$, $$ values (1.1::numeric) $$,
  'seul le dernier est en vigueur');
select throws_ok($$ select fixer_taux('EUR', 2) $$, '23514', null, 'un euro vaut toujours un euro');
select throws_ok($$ select fixer_taux('USD', -1) $$, '23514', null, 'un taux négatif est refusé');

select lives_ok($$ select choisir_devise_reference('XAF') $$, 'l''administrateur change la devise de référence');
select results_eq($$ select action, avant ->> 'devise_reference' from historique order by id desc limit 1 $$,
  $$ values ('devise de référence changée', 'EUR') $$, 'et l''historique garde l''ancienne');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select is((select count(*)::int from prix_vente) + (select count(*)::int from prix_actuel)
  + (select count(*)::int from taux_change) + (select count(*)::int from taux_en_vigueur) + (select count(*)::int from reglage), 0,
  'un vendeur ne lit encore ni prix, ni taux, ni réglage');
select throws_ok($$ select fixer_prix('00000000-0000-0000-0000-0000000000d1', 1, 'EUR') $$, '42501', null,
  'un vendeur ne fixe pas de prix');
select throws_ok($$ select fixer_taux('USD', 1) $$, '42501', null, 'ni de taux');
select throws_ok($$ select choisir_devise_reference('EUR') $$, '42501', null, 'ni la devise de référence');

select * from finish();
rollback;
