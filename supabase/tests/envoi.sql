begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(47);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000c', 'ailleurs@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-0000000000e2', 'pgTAP Dakar', 'Dakar', 'SN', 'XOF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e1'),
  ('00000000-0000-0000-0000-00000000000c', 'vendeur', 'Ailleurs', '00000000-0000-0000-0000-0000000000e2');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000000c1', 'quantite');
-- Un état connu, quelles que soient les données du poste.
delete from public.taux_change;
insert into public.taux_change (devise, taux) values ('XAF', 655.957);
update public.reglage set devise_reference = 'EUR';

create function pg_temp.enregistrer(envoi uuid, reference text, telephones int, prix numeric, devise text) returns uuid
  language sql as $$
  select enregistrer_envoi(envoi, reference, '00000000-0000-0000-0000-0000000000e1', '2026-12-28',
    jsonb_build_array(
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d1', 'quantite', telephones, 'prix', prix, 'devise', devise),
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d2', 'quantite', 20, 'prix', 10, 'devise', 'EUR')),
    '[{"nature": "transport", "montant": 100, "devise": "EUR"}, {"nature": "douane", "montant": 65596, "devise": "XAF"}]') $$;
create function pg_temp.essai() returns uuid language sql as
  $$ select id from envoi where reference = 'pgTAP 1' $$;

grant execute on all functions in schema pg_temp to authenticated;

set local role anon;
select throws_ok('select * from public.envoi', '42501', null, 'anon ne lit aucun envoi');
select throws_ok('select * from public.cout_ligne', '42501', null, 'anon ne lit aucun coût');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select lives_ok($$ select pg_temp.enregistrer(null, ' pgTAP 1 ', 2, 400, 'EUR') $$, 'l''administrateur prépare un envoi');
select results_eq($$ select reference, statut::text, parti_le from envoi where id = pg_temp.essai() $$,
  $$ values ('pgTAP 1', 'preparation', null::timestamptz) $$, 'il est en préparation');
select results_eq($$ select m.nom, l.quantite, c.prix_achat, c.devise from ligne_envoi l join modele m on m.id = l.modele
    join cout_ligne c on c.ligne = l.id where l.envoi = pg_temp.essai() order by m.nom $$,
  $$ values ('Chargeur', 20, 10::numeric, 'EUR'), ('Téléphone', 2, 400::numeric, 'EUR') $$, 'avec ses lignes et leurs prix d''achat');
-- 800 et 200 EUR d'achat, 100 EUR et 65 596 XAF (100,0005 EUR) de frais.
select results_eq($$ select m.nom, round(valeur, 2), round(frais, 2), round(cout_unitaire, 2)
    from couts_envoi(pg_temp.essai()) c join modele m on m.id = c.modele order by m.nom $$,
  $$ values ('Chargeur', 200.00, 40.00, 12.00), ('Téléphone', 800.00, 160.00, 480.00) $$,
  'les frais se répartissent selon la valeur d''achat');
select is((select round(sum(frais), 2) from couts_envoi(pg_temp.essai())), 200.00, 'sans rien perdre');
select results_eq($$ select action, avant from historique where cible = pg_temp.essai() $$,
  $$ values ('envoi créé', null::jsonb) $$, 'la création est dans l''historique');

select lives_ok($$ select pg_temp.enregistrer(pg_temp.essai(), 'pgTAP 1', 2, 400, 'EUR') $$, 'le même envoi enregistré deux fois est accepté');
select is((select count(*)::int from historique where cible = pg_temp.essai()), 1, 'sans rien ajouter à l''historique');
select lives_ok($$ select pg_temp.enregistrer(pg_temp.essai(), '', 3, 450, 'EUR') $$, 'l''envoi se modifie avant le départ');
select is((select reference from envoi where id = pg_temp.essai()), 'pgTAP 1', 'sans référence, l''ancienne reste');
select is((select avant -> 'lignes' -> 0 ->> 'prix_achat' from historique where cible = pg_temp.essai() order by id desc limit 1),
  '400.000', 'et l''historique garde les coûts d''avant');

select pg_temp.enregistrer(null, '', 1, 1, 'EUR');
select matches((select reference from envoi where id = (select cible from historique order by id desc limit 1)), '^ENV-\d{4,}$',
  'une référence est attribuée quand elle est vide');
select throws_ok($$ select pg_temp.enregistrer(null, 'PGTAP 1', 1, 1, 'EUR') $$, '23505', null, 'une référence est unique');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 0, 1, 'EUR') $$, '23514', null, 'une quantité nulle est refusée');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 1, 0, 'EUR') $$, '23514', null, 'un prix d''achat nul est refusé');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 1, null, 'EUR') $$, '23502', null, 'un prix d''achat est obligatoire');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 1, 10.5, 'XAF') $$, '23514', null, 'pas de centimes en FCFA');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 1, 10, 'GBP') $$, '23503', null, 'une devise inconnue est refusée');
select throws_ok($$ select enregistrer_envoi(null, 'x', '00000000-0000-0000-0000-0000000000e1', '2026-12-28', '[]', '[]') $$,
  'P0001', null, 'un envoi vide est refusé');
select is((select count(*)::int from envoi where reference = 'x'), 0, 'un refus n''enregistre rien');
select throws_ok($$ insert into envoi (reference, point_de_vente, date_envoi)
    values ('x', '00000000-0000-0000-0000-0000000000e1', now()) $$, '42501', null, 'pas d''écriture directe d''un envoi');
select throws_ok($$ update cout_ligne set prix_achat = 1 $$, '42501', null, 'ni d''un coût');
select throws_ok($$ delete from envoi $$, '42501', null, 'ni de suppression');
select throws_ok($$ select enregistrer_modele('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone',
    '00000000-0000-0000-0000-0000000000c1', 'quantite', '', null, '{}') $$, 'P0001', null,
  'le suivi d''un modèle envoyé ne change plus');

select throws_ok($$ select corriger_couts(pg_temp.essai(), '[]', '[]') $$, 'P0001', null,
  'avant le départ, les coûts se modifient avec l''envoi');
select lives_ok($$ select pg_temp.enregistrer(pg_temp.essai(), '', 3, 450, 'USD') $$, 'un prix d''achat sans taux s''enregistre');
select is((select count(*)::int from couts_envoi(pg_temp.essai()) where cout_unitaire is not null), 0,
  'mais aucun coût n''est inventé');
select throws_ok($$ select faire_partir(pg_temp.essai()) $$, 'P0001', 'Taux de change à saisir : USD.',
  'et l''envoi ne part pas sans ce taux');
select fixer_taux('USD', 1.25);
select lives_ok($$ select faire_partir(pg_temp.essai()) $$, 'avec le taux, il part');
select results_eq($$ select statut::text, parti_le is not null from envoi where id = pg_temp.essai() $$,
  $$ values ('attendu', true) $$, 'il attend sa réception');
select throws_ok($$ select faire_partir(pg_temp.essai()) $$, 'P0001', null, 'il ne part qu''une fois');
select throws_ok($$ select pg_temp.enregistrer(pg_temp.essai(), '', 9, 1, 'EUR') $$, 'P0001', null, 'il ne se modifie plus');

select fixer_taux('USD', 2);
-- 3 x 450 USD au taux figé de 1,25.
select is((select round(valeur, 2) from couts_envoi(pg_temp.essai()) where modele = '00000000-0000-0000-0000-0000000000d1'),
  1080.00, 'le taux du départ reste, même quand le taux évolue');
select lives_ok($$ select corriger_couts(pg_temp.essai(),
    '[{"modele": "00000000-0000-0000-0000-0000000000d1", "prix": 500, "devise": "USD"}]',
    '[{"nature": "autres", "montant": 50, "devise": "EUR"}]') $$, 'les coûts se corrigent après le départ');
select results_eq($$ select round(sum(valeur), 2), round(sum(frais), 2) from couts_envoi(pg_temp.essai()) $$,
  $$ values (1400.00, 50.00) $$, 'au taux figé, sans perdre les lignes non corrigées');
select is((select avant -> 'frais' -> 0 ->> 'nature' from historique
    where cible = pg_temp.essai() and action = 'coûts corrigés'), 'douane', 'et les anciens coûts restent dans l''historique');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select results_eq($$ select reference from envoi $$, $$ values ('pgTAP 1') $$,
  'un vendeur voit l''envoi parti vers son point de vente, pas ceux en préparation');
select is((select count(*)::int from ligne_envoi), 2, 'et ses quantités');
select is((select count(*)::int from cout_ligne) + (select count(*)::int from cout_frais)
  + (select count(*)::int from cout_taux), 0, 'un vendeur ne lit aucun prix d''achat, frais ni taux');
select is((select count(*)::int from historique), 0, 'pas même par l''historique');
select throws_ok($$ select * from couts_envoi(pg_temp.essai()) $$, '42501', null, 'ni par le calcul des coûts');
select throws_ok($$ select pg_temp.enregistrer(null, 'x', 1, 1, 'EUR') $$, '42501', null, 'un vendeur ne prépare pas d''envoi');
select throws_ok($$ select faire_partir(pg_temp.essai()) $$, '42501', null, 'il ne le fait pas partir');
select throws_ok($$ select corriger_couts(pg_temp.essai(), '[]', '[]') $$, '42501', null, 'il ne corrige aucun coût');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000c"}';
select is((select count(*)::int from envoi) + (select count(*)::int from ligne_envoi), 0,
  'un vendeur ne voit pas les envois d''un autre point de vente');

select * from finish();
rollback;
