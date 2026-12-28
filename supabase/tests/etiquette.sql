begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(41);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000e1', 'pgTAP Douala', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000e1');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai pgTAP');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Téléphone', '00000000-0000-0000-0000-0000000000c1', 'unite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'Chargeur', '00000000-0000-0000-0000-0000000000c1', 'quantite'),
  ('00000000-0000-0000-0000-0000000000d3', 'pgTAP', 'Autre', '00000000-0000-0000-0000-0000000000c1', 'unite');
insert into public.code_barres (code, modele) values ('pgtap-boite', '00000000-0000-0000-0000-0000000000d1');

create function pg_temp.enregistrer(envoi uuid, reference text, telephones int) returns uuid language sql as $$
  select enregistrer_envoi(envoi, reference, '00000000-0000-0000-0000-0000000000e1', '2026-12-28',
    jsonb_build_array(
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d1', 'quantite', telephones, 'prix', 400, 'devise', 'EUR'),
      jsonb_build_object('modele', '00000000-0000-0000-0000-0000000000d2', 'quantite', 20, 'prix', 10, 'devise', 'EUR')), '[]') $$;
create function pg_temp.envoi(reference text) returns uuid language sql as
  $$ select e.id from envoi e where e.reference = envoi.reference $$;
-- La n-ième étiquette d'un envoi, ou d'une planche préparée à l'avance si l'envoi est vide.
create function pg_temp.etiquette(envoi uuid, rang int) returns text language sql as $$
  select e.code from etiquette_imprimable e join planche p on p.id = e.planche
  where p.auteur = '00000000-0000-0000-0000-00000000000a' and e.envoi is not distinct from etiquette.envoi
  order by e.code offset rang - 1 limit 1 $$;

grant execute on all functions in schema pg_temp to authenticated;

set local role anon;
select throws_ok('select * from public.etiquette', '42501', null, 'anon ne lit aucune étiquette');
select throws_ok('select * from public.unite', '42501', null, 'ni aucun téléphone');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select pg_temp.enregistrer(null, 'pgTAP 1', 2), pg_temp.enregistrer(null, 'pgTAP 2', 1);
select lives_ok($$ select preparer_etiquettes(pg_temp.envoi('pgTAP 1')) $$, 'l''administrateur prépare les étiquettes d''un envoi');
select results_eq($$ select nom, count(*)::int from etiquette_imprimable where envoi = pg_temp.envoi('pgTAP 1') group by nom $$,
  $$ values ('Téléphone', 2) $$, 'une par téléphone, aucune pour les accessoires');
select lives_ok($$ select preparer_etiquettes(pg_temp.envoi('pgTAP 1')) $$, 'demandées deux fois');
select is((select count(*)::int from etiquette_imprimable where envoi = pg_temp.envoi('pgTAP 1')), 2, 'elles ne se dédoublent pas');
select pg_temp.enregistrer(pg_temp.envoi('pgTAP 1'), '', 3);
select preparer_etiquettes(pg_temp.envoi('pgTAP 1')), preparer_etiquettes(pg_temp.envoi('pgTAP 2'));
select is((select count(*)::int from etiquette_imprimable where envoi = pg_temp.envoi('pgTAP 1')), 3,
  'un téléphone de plus reçoit la sienne');
select lives_ok($$ select preparer_etiquettes_libres(5) $$, 'des étiquettes se préparent à l''avance');
select is((select count(nom)::int from etiquette_imprimable where code = pg_temp.etiquette(null, 1)), 0, 'elles n''ont pas de modèle');
select throws_ok($$ select preparer_etiquettes_libres(501) $$, '23514', null, 'pas plus de 500 à la fois');
select throws_ok($$ select preparer_etiquettes_libres(null) $$, '23514', null, 'un nombre est demandé');

select results_eq($$ select * from scanner_depart(pg_temp.envoi('pgTAP 1'),
    ' ' || lower(pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1)) || ' ') $$,
  $$ values ('00000000-0000-0000-0000-0000000000d1'::uuid, false) $$, 'un scan rend le modèle du téléphone');
select results_eq($$ select statut::text, envoi from unite where code = pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1) $$,
  $$ select 'en_transit', pg_temp.envoi('pgTAP 1') $$, 'le téléphone est en transit');
select results_eq($$ select deja from scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1)) $$,
  $$ values (true) $$, 'scanné deux fois, il est reconnu');
select is((select count(*)::int from unite where envoi = pg_temp.envoi('pgTAP 1')), 1, 'et ne compte qu''une fois');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 2'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1)) $$,
  'P0001', 'L''étiquette ' || pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1) || ' est déjà celle d''un téléphone de l''envoi pgTAP 1.',
  'le téléphone d''un autre envoi est refusé');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 2'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 2)) $$,
  'P0001', 'L''étiquette ' || pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 2) || ' est préparée pour l''envoi pgTAP 1.',
  'comme une étiquette attendue ailleurs');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), 'PGTAP-BOITE') $$, 'P0001',
  'Ce code est celui d''un modèle. Scannez l''étiquette Playland du téléphone.', 'le code de la boîte ne désigne pas un téléphone');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), 'inconnu') $$, 'P0001', 'Étiquette inconnue : INCONNU.',
  'un code inconnu est refusé');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), null) $$, 'P0001', null, 'un code vide aussi');

select throws_like($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(null, 1)) $$,
  '%Choisissez le modèle%', 'une étiquette préparée à l''avance demande un modèle');
select throws_like($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(null, 1),
    '00000000-0000-0000-0000-0000000000d3') $$, '%ne figure pas dans cet envoi%', 'qui figure dans l''envoi');
select throws_like($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(null, 1),
    '00000000-0000-0000-0000-0000000000d2') $$, '%ne figure pas dans cet envoi%', 'et qui n''est pas un accessoire');
select lives_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(null, 1),
    '00000000-0000-0000-0000-0000000000d1') $$, 'avec le bon modèle, elle est acceptée');
select is((select nom from etiquette_imprimable where code = pg_temp.etiquette(null, 1)), 'Téléphone',
  'et se réimprime avec ce modèle');
select lives_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 2)) $$,
  'le troisième téléphone passe');
select throws_like($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 3)) $$,
  '%déjà scannés (3)%', 'le quatrième est refusé');

select throws_like($$ select pg_temp.enregistrer(pg_temp.envoi('pgTAP 1'), '', 2) $$, '%retirez-les%',
  'la quantité ne descend pas sous le nombre scanné');
select throws_like($$ select enregistrer_envoi(pg_temp.envoi('pgTAP 1'), '', '00000000-0000-0000-0000-0000000000e1', '2026-12-28',
    '[{"modele": "00000000-0000-0000-0000-0000000000d2", "quantite": 1, "prix": 1, "devise": "EUR"}]', '[]') $$,
  '%retirez-les%', 'et le modèle ne sort pas de l''envoi');
select lives_ok($$ select retirer_du_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(null, 1)) $$, 'un téléphone se retire avant le départ');
select is((select avant ->> 'code' from historique order by id desc limit 1), pg_temp.etiquette(null, 1),
  'l''historique en garde la trace');
select is((select count(*)::int from unite where envoi = pg_temp.envoi('pgTAP 1')), 2, 'il ne compte plus');

select is(code_accessoire('00000000-0000-0000-0000-0000000000d2'), code_accessoire('00000000-0000-0000-0000-0000000000d2'),
  'un accessoire sans code en reçoit un, toujours le même');
select matches((select code from code_barres where modele = '00000000-0000-0000-0000-0000000000d2'), '^PA[0-9A-Z]{8}$',
  'rangé avec les codes du modèle');
select throws_ok($$ select code_accessoire('00000000-0000-0000-0000-0000000000d1') $$, 'P0002', null,
  'un téléphone n''a pas de code d''accessoire');

select faire_partir(pg_temp.envoi('pgTAP 1'));
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 3)) $$,
  'P0001', 'Cet envoi est déjà parti.', 'après le départ, plus aucun scan');
select throws_ok($$ select retirer_du_depart(pg_temp.envoi('pgTAP 1'), pg_temp.etiquette(pg_temp.envoi('pgTAP 1'), 1)) $$,
  'P0001', 'Cet envoi est déjà parti.', 'ni retrait');
select throws_ok($$ delete from unite $$, '42501', null, 'un téléphone ne s''efface pas');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select is((select count(*)::int from etiquette_imprimable) + (select count(*)::int from unite) + (select count(*)::int from planche), 0,
  'un vendeur ne lit encore ni étiquettes ni téléphones');
select throws_ok($$ select preparer_etiquettes_libres(1) $$, '42501', null, 'il ne prépare pas d''étiquettes');
select throws_ok($$ select scanner_depart(pg_temp.envoi('pgTAP 1'), 'x') $$, '42501', null, 'il ne scanne aucun départ');

select * from finish();
rollback;
