begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
truncate public.point_de_vente, public.modele, public.categorie, public.operation cascade;

select plan(13);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@essai.invalid'),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur@essai.invalid');
insert into public.point_de_vente (id, nom, ville, pays, devise) values
  ('00000000-0000-0000-0000-0000000000b1', 'Vide', 'Douala', 'CM', 'XAF'),
  ('00000000-0000-0000-0000-0000000000b2', 'Occupée', 'Douala', 'CM', 'XAF');
insert into public.profil (id, role, nom, point_de_vente) values
  ('00000000-0000-0000-0000-00000000000a', 'administrateur', 'Admin', null),
  ('00000000-0000-0000-0000-00000000000b', 'vendeur', 'Vendeur', '00000000-0000-0000-0000-0000000000b2');
insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c1', 'Essai');
insert into public.modele (id, marque, nom, categorie, suivi) values
  ('00000000-0000-0000-0000-0000000000d1', 'pgTAP', 'Neuf', '00000000-0000-0000-0000-0000000000c1', 'quantite'),
  ('00000000-0000-0000-0000-0000000000d2', 'pgTAP', 'En stock', '00000000-0000-0000-0000-0000000000c1', 'quantite'),
  ('00000000-0000-0000-0000-0000000000d3', 'pgTAP', 'Épuisé', '00000000-0000-0000-0000-0000000000c1', 'quantite');
insert into public.stock_accessoire (point_de_vente, modele, quantite) values
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000d2', 2),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000d3', 0);

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000b"}';
select throws_ok($$ select public.supprimer_modele('00000000-0000-0000-0000-0000000000d1') $$,
  '42501', null, 'un vendeur ne supprime pas d''article');
select throws_ok($$ select public.supprimer_point_de_vente('00000000-0000-0000-0000-0000000000b1') $$,
  '42501', null, 'ni de boutique');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select is(public.supprimer_modele('00000000-0000-0000-0000-0000000000d1'), 'supprime',
  'un article jamais utilisé disparaît');
select is((select count(*) from public.modele where id = '00000000-0000-0000-0000-0000000000d1'), 0::bigint,
  'pour de bon');
select is(public.supprimer_modele('00000000-0000-0000-0000-0000000000d2'), 'stock',
  'un article en stock reste');
select is(public.supprimer_modele('00000000-0000-0000-0000-0000000000d3'), 'retire',
  'un article épuisé est retiré');
select ok((select retire_le is not null from public.modele where id = '00000000-0000-0000-0000-0000000000d3'),
  'sa fiche reste pour l''historique');
select is(public.supprimer_point_de_vente('00000000-0000-0000-0000-0000000000b1'), 'supprime',
  'une boutique jamais utilisée disparaît');
select is(public.supprimer_point_de_vente('00000000-0000-0000-0000-0000000000b2'), 'vendeurs',
  'pas tant qu''un vendeur y travaille');
select is((select count(*) from public.historique where action = 'modèle supprimé'), 2::bigint,
  'les suppressions sont notées');
reset role;
select lives_ok($$ insert into public.modele (marque, nom, categorie, suivi)
  values ('pgTAP', 'Épuisé', '00000000-0000-0000-0000-0000000000c1', 'quantite') $$,
  'le nom d''un article retiré redevient libre');

insert into public.categorie (id, nom) values ('00000000-0000-0000-0000-0000000000c2', 'Vide');
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000000a"}';
select is(public.supprimer_categorie('00000000-0000-0000-0000-0000000000c1'), 'contenu',
  'une catégorie qui a des articles reste');
select is(public.supprimer_categorie('00000000-0000-0000-0000-0000000000c2'), 'supprime',
  'une catégorie vide disparaît');
reset role;

select * from finish();
rollback;
