-- Données de démonstration reprises de la maquette. Lancé par donnees-demo.sh, serveur local seulement.
begin;

create function pg_temp.id(cle text) returns uuid language sql as 'select md5(cle)::uuid';
create function pg_temp.compte(nom text) returns uuid language sql as
  'select id from auth.users where email = nom || ''@playland.test''';
create function pg_temp.en_tant_que(nom text) returns void language sql as
  'select set_config(''request.jwt.claims'', json_build_object(''sub'', pg_temp.compte(nom))::text, true)';
create function pg_temp.code(n integer) returns text language sql as
  'select ''ST-'' || (n - 8000)';
create function pg_temp.jour(n integer, heure time) returns timestamptz language sql as
  'select ((current_date - n) + heure) at time zone ''Africa/Douala''';

select pg_temp.en_tant_que('alex');

insert into public.point_de_vente (id, nom, ville, pays, devise) values
  (pg_temp.id('akwa'), 'Douala · Akwa', 'Douala', 'CM', 'XAF'),
  (pg_temp.id('bastos'), 'Yaoundé · Bastos', 'Yaoundé', 'CM', 'XAF'),
  (pg_temp.id('bonapriso'), 'Douala · Bonapriso', 'Douala', 'CM', 'XAF');

update public.profil p set mot_de_passe_provisoire = false, point_de_vente = pg_temp.id(x.boutique)
  from (values ('nadia', 'akwa'), ('eric', 'akwa'), ('yann', 'bastos'), ('sarah', 'bonapriso')) x (nom, boutique)
  where p.id = pg_temp.compte(x.nom);
update auth.users u set phone = x.numero, phone_confirmed_at = now()
  from (values ('nadia', '237600000001'), ('yann', '237600000002'), ('sarah', '237600000003'),
    ('eric', '237600000004')) x (nom, numero)
  where u.id = pg_temp.compte(x.nom) and not exists (select from auth.users a where a.phone = x.numero);

insert into public.taux_change (devise, taux, debut) values ('XAF', 655.957, pg_temp.jour(90, '08:00'));

-- Catégories : une catégorie du même nom déjà saisie est réutilisée.
insert into public.categorie (nom)
  select n from unnest(array['Téléphones', 'Audio', 'Chargeurs', 'Câbles', 'Ordinateurs', 'Montres', 'Tablettes']) n
  where not exists (select from public.categorie c where c.parent is null and lower(c.nom) = lower(n));
insert into public.categorie (nom, parent)
  select 'Smartphones', c.id from public.categorie c
  where c.parent is null and lower(c.nom) = 'téléphones'
    and not exists (select from public.categorie s where s.parent = c.id and lower(s.nom) = 'smartphones');

create temp table produit (cle text, marque text, nom text, description text, categorie text, suivi text,
  prix numeric, cout numeric, seuil integer, akwa integer, bastos integer, bonapriso integer) on commit drop;
insert into produit values
  ('iphone-15-pro', 'Apple', 'iPhone 15 Pro', '128 Go · Titane bleu', 'Smartphones', 'unite', 520000, 555, 3, 5, 6, 3),
  ('airpods-pro-2', 'Apple', 'AirPods Pro 2', 'USB-C · Blanc', 'Audio', 'quantite', 98000, 120, 5, 18, 14, 9),
  ('galaxy-a55', 'Samsung', 'Galaxy A55 5G', '256 Go · Bleu nuit', 'Smartphones', 'unite', 215000, 250, 3, 12, 7, 5),
  ('chargeur', 'Anker', 'Chargeur USB-C 20 W', 'Double port · Blanc', 'Chargeurs', 'quantite', 15000, 11, 10, 8, 40, 25),
  ('iphone-15', 'Apple', 'iPhone 15', '128 Go · Rose', 'Smartphones', 'unite', 395000, 470, 2, 7, 5, 3),
  ('cable', 'Ugreen', 'Câble USB-C', 'Tressé · 1 m', 'Câbles', 'quantite', 6500, 3, 10, 32, 45, 28),
  ('macbook-air', 'Apple', 'MacBook Air M2', '256 Go · Gris sidéral', 'Ordinateurs', 'unite', 680000, 850, 1, 3, 2, 1),
  ('watch-ultra', 'Apple', 'Watch Ultra 2', '49 mm · Orange', 'Montres', 'unite', 445000, 560, 2, 2, 2, 1),
  ('airtag', 'Apple', 'AirTag', 'Unité · Blanc', 'Audio', 'quantite', 22000, 24, 1, 2, 0, 0),
  ('galaxy-tab', 'Samsung', 'Galaxy Tab S9', '128 Go · Gris', 'Tablettes', 'unite', 450000, 520, 1, 0, 0, 2);

insert into public.modele (id, marque, nom, categorie, suivi, description, seuil_alerte)
  select pg_temp.id('modele:' || p.cle), p.marque, p.nom,
    (select c.id from public.categorie c where lower(c.nom) = lower(p.categorie) order by c.parent nulls last limit 1),
    p.suivi::type_suivi, p.description, p.seuil
  from produit p;
insert into public.code_barres (code, modele) values
  ('3701234500010', pg_temp.id('modele:iphone-15-pro')), ('3701234500027', pg_temp.id('modele:airpods-pro-2')),
  ('3701234500034', pg_temp.id('modele:galaxy-a55')), ('3701234500041', pg_temp.id('modele:chargeur'));
insert into public.prix_vente (modele, montant, devise, debut)
  select pg_temp.id('modele:' || cle), prix, 'XAF', pg_temp.jour(17, '09:00') from produit;
insert into public.prix_vente (modele, montant, devise, debut)
  values (pg_temp.id('modele:iphone-15-pro'), 545000, 'XAF', pg_temp.jour(44, '09:00'));

-- Le stock d'Akwa comprend ce qui sort aujourd'hui : il reste 4 iPhone 15 Pro et 9 Galaxy.

-- Arrivages : un envoi reçu par boutique, l'envoi à réceptionner et le brouillon d'Akwa.
insert into public.envoi (id, reference, point_de_vente, date_envoi, statut, parti_le, recu_le) values
  (pg_temp.id('env-018'), 'ENV-2026-018', pg_temp.id('akwa'), current_date - 14, 'recu', pg_temp.jour(14, '09:10'), pg_temp.jour(8, '14:50')),
  (pg_temp.id('env-019'), 'ENV-2026-019', pg_temp.id('bastos'), current_date - 40, 'recu', pg_temp.jour(40, '09:00'), pg_temp.jour(34, '10:00')),
  (pg_temp.id('env-020'), 'ENV-2026-020', pg_temp.id('bonapriso'), current_date - 45, 'recu', pg_temp.jour(45, '09:00'), pg_temp.jour(38, '10:00')),
  (pg_temp.id('env-024'), 'ENV-2026-024', pg_temp.id('akwa'), current_date - 3, 'attendu', pg_temp.jour(3, '09:00'), null),
  (pg_temp.id('env-025'), 'ENV-2026-025', pg_temp.id('akwa'), current_date, 'preparation', null, null);

-- Vendus dans le passé, en plus du stock : d'où viennent les téléphones des ventes d'exemple.
create temp table vendus (boutique text, cle text, nombre integer) on commit drop;
insert into vendus values
  ('akwa', 'iphone-15-pro', 25), ('akwa', 'galaxy-a55', 31), ('akwa', 'iphone-15', 14),
  ('bastos', 'iphone-15-pro', 18), ('bastos', 'galaxy-a55', 20), ('bastos', 'iphone-15', 10),
  ('bonapriso', 'iphone-15-pro', 11), ('bonapriso', 'galaxy-a55', 14), ('bonapriso', 'iphone-15', 8);

create temp table recu on commit drop as
  select x.boutique, x.env, p.cle, p.suivi, p.cout, x.stock,
    x.stock + coalesce((select v.nombre from vendus v where v.boutique = x.boutique and v.cle = p.cle), 0) as total
  from produit p cross join lateral (values ('akwa', 'env-018', p.akwa), ('bastos', 'env-019', p.bastos),
    ('bonapriso', 'env-020', p.bonapriso)) x (boutique, env, stock)
  where x.stock > 0;
insert into public.ligne_envoi (id, envoi, modele, quantite, recue)
  select pg_temp.id(env || cle), pg_temp.id(env), pg_temp.id('modele:' || cle), total, total from recu;
insert into public.cout_ligne (ligne, prix_achat, devise)
  select pg_temp.id(env || cle), cout, 'EUR' from recu;

create temp table attente (env text, cle text, quantite integer, cout numeric) on commit drop;
insert into attente values ('env-024', 'iphone-15-pro', 3, 555), ('env-024', 'chargeur', 20, 10),
  ('env-025', 'iphone-15-pro', 3, 555), ('env-025', 'chargeur', 20, 10);
insert into public.ligne_envoi (id, envoi, modele, quantite)
  select pg_temp.id(env || cle), pg_temp.id(env), pg_temp.id('modele:' || cle), quantite from attente;
insert into public.cout_ligne (ligne, prix_achat, devise)
  select pg_temp.id(env || cle), cout, 'EUR' from attente;
insert into public.cout_frais (envoi, nature, montant, devise)
  select pg_temp.id(e), x.nature, x.montant, 'EUR'
  from unnest(array['env-018', 'env-019', 'env-020', 'env-024', 'env-025']) e
  cross join (values ('transport', 20), ('douane', 10), ('autres', 3.60)) x (nature, montant);
insert into public.cout_taux (envoi, devise, taux)
  select pg_temp.id(e), 'XAF', 655.957
  from unnest(array['env-018', 'env-019', 'env-020', 'env-024']) e;

-- Les téléphones, avec leurs étiquettes. Les premiers de chaque modèle sont ceux qui restent en stock.
create temp table appareil on commit drop as
  select t.*, pg_temp.code(10000 + row_number() over (order by t.env, t.cle, t.rang)::integer) as code
  from (select r.env, r.cle, g as rang, case when g <= r.stock then 'en_stock' else 'vendu' end as statut
      from recu r, generate_series(1, r.total) g where r.suivi = 'unite'
    union all
    select a.env, a.cle, g, 'en_transit' from attente a, generate_series(1, a.quantite) g
    where a.env = 'env-024' and a.cle = 'iphone-15-pro') t;
-- Les codes cités par la maquette.
update appareil set code = 'ST-1021' where env = 'env-018' and cle = 'iphone-15-pro' and rang = 1;
update appareil set code = 'ST-1544' where env = 'env-018' and cle = 'galaxy-a55' and rang = 10;
update appareil set code = 'ST-1179' where env = 'env-018' and cle = 'galaxy-a55' and rang = 1;

insert into public.planche (id, envoi)
  select pg_temp.id('planche:' || env), pg_temp.id(env) from (select distinct env from appareil) a;
insert into public.etiquette (code, planche, modele)
  select code, pg_temp.id('planche:' || env), pg_temp.id('modele:' || cle) from appareil;
insert into public.unite (id, code, modele, envoi, statut, statut_le, recue_le)
  select pg_temp.id(code), code, pg_temp.id('modele:' || cle), pg_temp.id(env),
    (case when statut = 'vendu' then 'en_stock' else statut end)::statut_unite,
    pg_temp.jour(8, '14:50'), case when statut <> 'en_transit' then pg_temp.jour(8, '14:50') end
  from appareil;
insert into public.stock_accessoire (point_de_vente, modele, quantite)
  select pg_temp.id(boutique), pg_temp.id('modele:' || cle),
    -- Les ventes du jour d'Akwa retirent ensuite deux chargeurs.
    stock + case when boutique = 'akwa' and cle = 'chargeur' then 2 else 0 end
  from recu where suivi = 'quantite';

-- Trente jours de ventes : 126 à Akwa, 92 à Bastos, 65 à Bonapriso (moins les ventes d'aujourd'hui).
create temp table passee on commit drop as
  select x.boutique, x.vendeur, g as n, pg_temp.id('vente:' || x.boutique || g) as id,
    pg_temp.jour(1 + (g % 28), time '09:00' + make_interval(mins => (g * 37) % 540)) as le
  from (values ('akwa', 'eric', 120), ('bastos', 'yann', 92), ('bonapriso', 'sarah', 65)) x (boutique, vendeur, nombre),
    generate_series(1, x.nombre) g;
insert into public.operation (id, auteur, nature, contenu, faite_le, recue_le, decalage)
  select id, pg_temp.compte(vendeur), 'vente', '{}', le, le, interval '0' from passee;
insert into public.vente (id, point_de_vente, vendeur, devise, vendue_le, recue_le, paiement)
  select id, pg_temp.id(boutique), pg_temp.compte(vendeur), 'XAF', le, le,
    (array['especes', 'orange_money', 'mtn_momo', 'especes'])[1 + n % 4] from passee;
-- Les premières ventes de chaque boutique écoulent les téléphones ; les autres, des accessoires.
create temp table sorti on commit drop as
  select substr(a.boutique, 1) as boutique, a.cle, a.code,
    row_number() over (partition by a.boutique order by md5(a.code)) as n
  from (select case env when 'env-018' then 'akwa' when 'env-019' then 'bastos' else 'bonapriso' end as boutique,
      cle, code from appareil where statut = 'vendu' and code not in ('ST-1544', 'ST-1179')) a;
insert into public.ligne_vente (vente, modele, unite, quantite, prix, prix_catalogue)
  select p.id, pg_temp.id('modele:' || s.cle), pg_temp.id(s.code), 1, m.prix, m.prix
  from passee p join sorti s on s.boutique = p.boutique and s.n = p.n join produit m on m.cle = s.cle;
insert into public.ligne_vente (vente, modele, quantite, prix, prix_catalogue)
  select p.id, pg_temp.id('modele:' || m.cle), 1 + p.n % 2, m.prix, m.prix
  from passee p
    join produit m on m.cle = (array['airpods-pro-2', 'chargeur', 'cable'])[1 + p.n % 3]
  where not exists (select from public.ligne_vente l where l.vente = p.id);
update public.unite u set statut = 'vendu', statut_le = v.vendue_le
  from public.ligne_vente l join public.vente v on v.id = l.vente where l.unite = u.id;
select prive.figer_benefices();

-- Les modèles dans l'ordre des planches 03 et 04.
update public.modele m set cree_le = pg_temp.jour(60, '08:00') + make_interval(secs => x.rang)
  from unnest(array['iphone-15-pro', 'airpods-pro-2', 'galaxy-a55', 'chargeur', 'iphone-15', 'cable',
    'macbook-air', 'watch-ultra', 'airtag', 'galaxy-tab']) with ordinality x (cle, rang)
  where m.id = pg_temp.id('modele:' || x.cle);

-- Le parcours du téléphone ST-1021, tel que la planche 04 le montre.
delete from public.statut_telephone where unite = pg_temp.id('ST-1021');
insert into public.statut_telephone (unite, statut, le) values
  (pg_temp.id('ST-1021'), 'en_transit', pg_temp.jour(14, '09:10')),
  (pg_temp.id('ST-1021'), 'en_stock', pg_temp.jour(8, '14:50'));
update public.planche set cree_le = pg_temp.jour(15, '16:20') where id = pg_temp.id('planche:env-018');

-- Les saisies d'aujourd'hui passent par la synchronisation, comme depuis l'application.
create function pg_temp.saisir(vendeur text, cle text, nature text, le timestamptz, contenu jsonb)
  returns void language plpgsql as $$
declare
  resultat jsonb;
begin
  perform pg_temp.en_tant_que(vendeur);
  resultat := public.synchroniser(jsonb_build_array(jsonb_build_object('id', pg_temp.id(cle),
    'nature', nature, 'faite_le', least(le, now()), 'contenu', contenu)), now());
  if resultat -> 'resultats' -> 0 ->> 'refus' is not null and cle <> 'double' then
    raise exception '% : %', cle, resultat -> 'resultats' -> 0 ->> 'refus';
  end if;
end $$;

select pg_temp.saisir('nadia', 'v-matin', 'vente', pg_temp.jour(0, '09:15'), jsonb_build_object('paiement', 'especes',
  'articles', jsonb_build_array(jsonb_build_object('code', (select code from appareil
    where env = 'env-018' and cle = 'galaxy-a55' and rang = 2), 'prix', 215000, 'prix_affiche', 215000))));
select pg_temp.saisir('nadia', 'v-chargeur', 'vente', pg_temp.jour(0, '09:58'), jsonb_build_object('paiement', 'especes',
  'articles', jsonb_build_array(jsonb_build_object('modele', pg_temp.id('modele:chargeur'), 'quantite', 1,
    'prix', 15000, 'prix_affiche', 15000))));
select pg_temp.saisir('nadia', 'v-iphone', 'vente', pg_temp.jour(0, '10:32'), jsonb_build_object('paiement', 'orange_money',
  'articles', jsonb_build_array(
    jsonb_build_object('code', (select code from appareil where env = 'env-018' and cle = 'iphone-15-pro' and rang = 2),
      'prix', 500000, 'prix_affiche', 520000, 'motif', 'Client fidèle'),
    jsonb_build_object('modele', pg_temp.id('modele:chargeur'), 'quantite', 1, 'prix', 15000, 'prix_affiche', 15000))));
-- Le retour de la planche 09 : un Galaxy vendu il y a quatre jours, remboursé par la vendeuse.
insert into public.operation (id, auteur, nature, contenu, faite_le, recue_le, decalage)
  values (pg_temp.id('v-2802'), pg_temp.compte('nadia'), 'vente', '{}', pg_temp.jour(4, '11:05'), pg_temp.jour(4, '11:05'), interval '0');
insert into public.vente (id, point_de_vente, vendeur, devise, vendue_le, recue_le, paiement)
  values (pg_temp.id('v-2802'), pg_temp.id('akwa'), pg_temp.compte('nadia'), 'XAF',
    pg_temp.jour(4, '11:05'), pg_temp.jour(4, '11:05'), 'especes');
insert into public.ligne_vente (vente, modele, unite, quantite, prix, prix_catalogue)
  values (pg_temp.id('v-2802'), pg_temp.id('modele:galaxy-a55'), pg_temp.id('ST-1544'), 1, 215000, 215000);
update public.unite set statut = 'vendu' where code = 'ST-1544';
select prive.figer_benefices();
select pg_temp.saisir('nadia', 'retour', 'retour', now(), jsonb_build_object('code', 'ST-1544',
  'motif', 'Écran noir après le démarrage.', 'montant', 215000, 'rembourse', true));

-- La double vente de la planche 11 : Eric d'abord, Nadia ensuite.
select pg_temp.saisir('eric', 'premiere', 'vente', pg_temp.jour(0, '09:51'), jsonb_build_object('paiement', 'especes',
  'articles', jsonb_build_array(jsonb_build_object('code', 'ST-1179', 'prix', 215000, 'prix_affiche', 215000))));
select pg_temp.saisir('nadia', 'double', 'vente', pg_temp.jour(0, '10:28'), jsonb_build_object('paiement', 'especes',
  'articles', jsonb_build_array(jsonb_build_object('code', 'ST-1179', 'prix', 215000, 'prix_affiche', 215000))));

-- Les versements de la planche 10.
select pg_temp.saisir('nadia', 'versement-1', 'versement', now(), jsonb_build_object('montant', 300000,
  'devise', 'XAF', 'date', current_date, 'moyen', 'virement'));
select pg_temp.saisir('nadia', 'versement-2', 'versement', now(), jsonb_build_object('montant', 400000,
  'devise', 'XAF', 'date', current_date, 'moyen', 'orange_money'));
select pg_temp.en_tant_que('alex');
select public.traiter_versement(pg_temp.id('versement-1'), true);

-- L'inventaire de la planche 08 : un chargeur manque.
select pg_temp.saisir('nadia', 'inventaire', 'inventaire', now(), jsonb_build_object(
  'telephones', (select jsonb_agg(u.code) from public.unite u join public.envoi e on e.id = u.envoi
    where e.point_de_vente = pg_temp.id('akwa') and u.statut = 'en_stock'),
  'accessoires', (select jsonb_agg(jsonb_build_object('modele', s.modele,
      'quantite', s.quantite - case when s.modele = pg_temp.id('modele:chargeur') then 1 else 0 end))
    from public.stock_accessoire s where s.point_de_vente = pg_temp.id('akwa'))));

-- Les numéros cités par la maquette.
update public.vente set numero = 2000 + numero;
update public.vente set numero = x.n from (values ('v-matin', 2835), ('v-chargeur', 2837), ('premiere', 2838),
  ('v-iphone', 2839), ('v-2802', 2802)) x (cle, n) where id = pg_temp.id(x.cle);
update public.retour set numero = 124 where id = pg_temp.id('retour');
update public.versement set numero = 181 where id = pg_temp.id('versement-1');
update public.versement set numero = 183 where id = pg_temp.id('versement-2');
update public.inventaire set numero = 42 where id = pg_temp.id('inventaire');
select setval('prive.numero_vente', 2840, false), setval('prive.numero_retour', 125, false),
  setval('prive.numero_versement', 184, false), setval('prive.numero_inventaire', 43, false);

commit;
