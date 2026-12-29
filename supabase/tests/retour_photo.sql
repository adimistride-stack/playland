begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(6);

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
    'id', '21000000-0000-0000-0000-' || lpad(rang::text, 12, '0'), 'nature', nature, 'contenu', contenu,
    'faite_le', now())), now()) -> 'resultats' -> 0 ->> 'refus' $$;
create function pg_temp.agir(compte text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "00000000-0000-0000-0000-00000000000%s"}', compte), true) $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.agir('b');
select pg_temp.envoyer(1, 'vente', '{"paiement": "especes", "articles": [{"code": "PL00000001", "prix": 393600}]}');
select is(pg_temp.envoyer(2, 'retour',
    '{"code": "PL00000001", "motif": "Panne", "montant": 0, "commentaire": " Écran noir. ", "photo": true}'),
  null, 'retour avec commentaire et photo');
select set_config('essai.numero', public.reserver_numero_inventaire()::text, true);
select is(pg_temp.envoyer(3, 'inventaire', jsonb_build_object('numero', current_setting('essai.numero')::int,
    'telephones', '[]'::jsonb, 'accessoires', '[]'::jsonb)),
  null, 'inventaire avec un numéro réservé');
select pg_temp.envoyer(4, 'inventaire', '{"numero": 999999, "telephones": [], "accessoires": []}');
select pg_temp.agir('a');
select throws_ok('select public.reserver_numero_inventaire()', '42501', 'Réservé aux vendeurs.',
  'un administrateur ne réserve pas');
select is((select commentaire || '|' || photo from public.retour where id = '21000000-0000-0000-0000-000000000002'),
  'Écran noir.|true', 'commentaire et photo gardés');
select is((select numero from public.inventaire where id = '21000000-0000-0000-0000-000000000003'),
  current_setting('essai.numero')::int, 'le numéro réservé est repris');
select isnt((select numero from public.inventaire where id = '21000000-0000-0000-0000-000000000004'), 999999,
  'un numéro jamais donné est ignoré');

select * from finish();
rollback;
