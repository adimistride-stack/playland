begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(27);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.profil (id, role, nom) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur');

-- Raccourci : seuls le modèle visé, le nom et les codes changent d'un essai à l'autre.
create function pg_temp.enregistrer(modele uuid, nom text, codes text[], photo uuid default null,
    suivi type_suivi default 'unite') returns uuid language sql as $$
  select public.enregistrer_modele(modele, ' pgTAP ', nom,
    (select id from public.categorie where nom = 'Essai mobiles'), suivi, '', photo, codes) $$;

grant execute on function pg_temp.enregistrer to authenticated;

set local role anon;
select throws_ok('select * from public.modele', '42501', null, 'anon ne lit aucun modèle');
select throws_ok('select * from public.categorie', '42501', null, 'anon ne lit aucune catégorie');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select lives_ok($$ insert into public.categorie (nom) values ('Essai téléphones') $$,
  'l''administrateur crée une catégorie');
select lives_ok($$ insert into public.categorie (nom, parent)
  select 'Essai mobiles', id from public.categorie where nom = 'Essai téléphones' $$,
  'et une sous-catégorie');
select throws_ok($$ insert into public.categorie (nom, parent)
  select 'Trop bas', id from public.categorie where nom = 'Essai mobiles' $$,
  '23514', null, 'pas de troisième niveau');
select throws_ok($$ insert into public.categorie (nom) values (' essai TÉLÉPHONES ') $$,
  '23505', null, 'deux catégories principales ne portent pas le même nom');
select lives_ok($$ insert into public.categorie (nom, parent)
  select 'Essai téléphones', id from public.categorie where nom = 'Essai téléphones' $$,
  'le même nom est permis à un autre niveau');

select lives_ok($$ select pg_temp.enregistrer(null, ' Un ', '{1111111111111,2222222222222,1111111111111}',
  '00000000-0000-0000-0000-0000000000f1') $$, 'l''administrateur crée un modèle et ses codes-barres');
select results_eq($$ select marque, nom, suivi::text from public.modele where marque = 'pgTAP' $$,
  $$ values ('pgTAP', 'Un', 'unite') $$, 'sans les espaces autour');
select is((select count(*)::int from public.code_barres where code in ('1111111111111', '2222222222222')), 2,
  'un code répété ne compte qu''une fois');
select throws_ok($$ select pg_temp.enregistrer(null, 'UN', '{}') $$, '23505', null,
  'la même marque et le même nom sont refusés');
select throws_ok($$ select pg_temp.enregistrer(null, 'Deux', '{1111111111111}') $$, '23505', null,
  'un code-barres désigne un seul modèle');
select is((select count(*)::int from public.modele where nom = 'Deux'), 0,
  'et le modèle refusé n''est pas créé à moitié');
select throws_ok($$ select pg_temp.enregistrer(null, 'Trois', '{"a b"}') $$, '23514', null,
  'un code-barres mal formé est refusé');
select lives_ok($$ select pg_temp.enregistrer((select id from public.modele where nom = 'Un' and marque = 'pgTAP'),
  'Un bis', '{2222222222222,3333333333333}', null, 'quantite') $$, 'l''administrateur corrige un modèle');
select results_eq($$ select nom, suivi::text, photo from public.modele where marque = 'pgTAP' $$,
  $$ values ('Un bis', 'quantite', '00000000-0000-0000-0000-0000000000f1'::uuid) $$,
  'la correction est prise et la photo reste');
select results_eq($$ select c.code from public.code_barres c join public.modele m on m.id = c.modele
  where m.marque = 'pgTAP' order by 1 $$, $$ values ('2222222222222'), ('3333333333333') $$,
  'ses codes-barres sont remplacés');
select throws_ok($$ select pg_temp.enregistrer('00000000-0000-0000-0000-0000000000ff', 'X', '{}') $$,
  'P0002', null, 'un modèle inconnu ne se corrige pas');
select results_eq(
  $$ select action, avant ->> 'nom' from public.historique where auteur = auth.uid() order by id desc limit 2 $$,
  $$ values ('modèle modifié', 'Un'), ('modèle créé', null) $$,
  'l''historique garde la valeur d''avant la correction');
select throws_ok($$ update public.modele set nom = 'X' $$, '42501', null,
  'même l''administrateur ne modifie pas sans passer par la fonction');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('modeles', 'essai') $$,
  'l''administrateur dépose une photo');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select is((select count(*)::int from public.modele) + (select count(*)::int from public.categorie)
  + (select count(*)::int from public.code_barres), 0, 'un vendeur ne lit pas encore le catalogue');
select throws_ok($$ insert into public.categorie (nom) values ('Pirate') $$, '42501', null,
  'un vendeur ne crée pas de catégorie');
select throws_ok(
  $$ select public.enregistrer_modele(null, 'X', 'Y', null, 'unite', '', null, '{}') $$,
  '42501', null, 'un vendeur ne crée pas de modèle');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('modeles', 'pirate') $$,
  '42501', null, 'un vendeur ne dépose pas de photo');
select isnt((select count(*)::int from storage.objects where bucket_id = 'modeles'), 0,
  'il voit celles de ce qu''il vend');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
insert into public.point_de_vente (nom, ville, pays, devise) values ('Essai pgTAP', 'Douala', 'CM', 'XAF');
select is((select action from public.historique order by id desc limit 1), 'point de vente créé',
  'la création d''un point de vente est dans l''historique');

select * from finish();
rollback;
