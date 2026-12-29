begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(34);

insert into auth.users (id, email, encrypted_password) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid', 'a'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur1@essai.invalid', 'b'),
  ('00000000-0000-0000-0000-00000000000c', 'vendeur2@essai.invalid', 'c');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-000000000001', 'Essai pgTAP 1', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-000000000002', 'Essai pgTAP 2', 'Abidjan', 'CI', 'XOF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur 1', '00000000-0000-0000-0000-000000000001');
insert into auth.sessions (id, user_id) values
  (gen_random_uuid(), '00000000-0000-0000-0000-00000000000b');

set local role anon;
select throws_ok('select public.lister_vendeurs()', '42501', null, 'anon ne liste pas les vendeurs');
select throws_ok('select * from public.historique', '42501', null, 'anon ne lit pas l''historique');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select results_eq('select nom from public.point_de_vente', $$ values ('Essai pgTAP 1') $$,
  'un vendeur ne lit que son point de vente');
select throws_ok('select * from public.lister_vendeurs()', '42501', null,
  'un vendeur ne liste pas les vendeurs');
select throws_ok(
  $$ select public.creer_vendeur('00000000-0000-0000-0000-00000000000c', 'X',
     '00000000-0000-0000-0000-000000000001') $$,
  '42501', null, 'un vendeur ne crée pas de vendeur');
select throws_ok(
  $$ select public.activer_vendeur('00000000-0000-0000-0000-00000000000b', false) $$,
  '42501', null, 'un vendeur ne désactive personne');
select throws_ok(
  $$ select public.imposer_changement_mot_de_passe('00000000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'un vendeur ne réinitialise pas de mot de passe');
select is((select count(*)::int from public.historique), 0, 'un vendeur ne lit pas l''historique');
select throws_ok('select prive.exiger_administrateur()', '42501', null,
  'les fonctions internes ne sont pas ouvertes');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select throws_ok(
  $$ select public.creer_vendeur('00000000-0000-0000-0000-00000000000c', 'Vendeur 2', null) $$,
  '23502', null, 'un vendeur a toujours un point de vente');
select throws_ok(
  $$ select public.creer_vendeur('00000000-0000-0000-0000-00000000000c', '  ',
     '00000000-0000-0000-0000-000000000002') $$,
  '23514', null, 'un nom vide est refusé');
select lives_ok(
  $$ select public.creer_vendeur('00000000-0000-0000-0000-00000000000c', ' Vendeur 2 ',
     '00000000-0000-0000-0000-000000000002') $$,
  'l''administrateur crée un vendeur');
select results_eq(
  $$ select nom, actif, mot_de_passe_provisoire, email, point_de_vente from public.lister_vendeurs()
     where id = '00000000-0000-0000-0000-00000000000c' $$,
  $$ values ('Vendeur 2', true, true, 'vendeur2@essai.invalid', 'Essai pgTAP 2') $$,
  'et le retrouve dans la liste, avec un mot de passe provisoire');
select is((select count(*)::int from public.lister_vendeurs() where nom = 'Admin'), 0,
  'un administrateur n''est pas dans la liste');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000c"}';
select results_eq('select nom, mot_de_passe_provisoire from public.profil',
  $$ values ('Vendeur 2', true) $$, 'avec un mot de passe provisoire, il lit son propre état');
select is((select count(*)::int from public.devise), 0, 'mais aucune donnée');
select is((select count(*)::int from public.point_de_vente), 0, 'ni son point de vente');

reset role;
update auth.users set phone = '237600000999' where id = '00000000-0000-0000-0000-00000000000c';
select ok((select mot_de_passe_provisoire from public.profil
  where id = '00000000-0000-0000-0000-00000000000c'), 'un autre changement ne lève pas l''obligation');
update auth.users set encrypted_password = 'nouveau' where id = '00000000-0000-0000-0000-00000000000c';

set local role authenticated;
select is((select count(*)::int from public.devise), 5, 'le mot de passe changé ouvre l''accès');
select results_eq('select nom from public.point_de_vente', $$ values ('Essai pgTAP 2') $$,
  'et son point de vente');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select throws_ok(
  $$ select public.activer_vendeur('00000000-0000-0000-0000-00000000000a', false) $$,
  'P0002', null, 'l''administrateur ne peut pas se désactiver');
select throws_ok(
  $$ select public.imposer_changement_mot_de_passe('00000000-0000-0000-0000-00000000000a') $$,
  'P0002', null, 'ni se réinitialiser par cette voie');
select lives_ok(
  $$ select public.activer_vendeur('00000000-0000-0000-0000-00000000000b', false),
            public.activer_vendeur('00000000-0000-0000-0000-00000000000b', false) $$,
  'l''administrateur désactive un vendeur, même deux fois de suite');

reset role;
select ok((select banned_until > now() + interval '10 years' from auth.users
  where id = '00000000-0000-0000-0000-00000000000b'), 'le service auth refuse alors la connexion');
select is((select count(*)::int from auth.sessions
  where user_id = '00000000-0000-0000-0000-00000000000b'), 0, 'et ses sessions sont fermées');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select is((select count(*)::int from public.point_de_vente), 0,
  'un jeton encore valide ne lit plus rien');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select lives_ok(
  $$ select public.activer_vendeur('00000000-0000-0000-0000-00000000000b', true) $$,
  'l''administrateur le réactive');
select lives_ok(
  $$ select public.imposer_changement_mot_de_passe('00000000-0000-0000-0000-00000000000b') $$,
  'et réinitialise son mot de passe');
select results_eq(
  $$ select action from public.historique where auteur = auth.uid() order by id $$,
  $$ values ('vendeur créé'), ('vendeur désactivé'), ('vendeur réactivé'), ('mot de passe réinitialisé') $$,
  'chaque opération est dans l''historique, une seule fois');
select throws_ok('delete from public.historique', '42501', null, 'l''historique ne s''efface pas');

select lives_ok(
  $$ select public.modifier_vendeur('00000000-0000-0000-0000-00000000000b', ' Vendeur Un ', '+237 600 000 001',
     '00000000-0000-0000-0000-000000000002') $$,
  'l''administrateur modifie un vendeur');
select results_eq(
  $$ select nom, telephone, point_de_vente from public.lister_vendeurs()
     where id = '00000000-0000-0000-0000-00000000000b' $$,
  $$ values ('Vendeur Un', '+237 600 000 001', 'Essai pgTAP 2') $$,
  'et retrouve son nom, son téléphone et sa boutique');
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000c"}';
select throws_ok(
  $$ select public.modifier_vendeur('00000000-0000-0000-0000-00000000000b', 'X', '',
     '00000000-0000-0000-0000-000000000001') $$,
  '42501', null, 'un vendeur ne modifie personne');

reset role;
select is((select banned_until from auth.users where id = '00000000-0000-0000-0000-00000000000b'),
  null, 'le vendeur réactivé peut se connecter');

select * from finish();
rollback;
