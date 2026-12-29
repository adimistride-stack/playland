-- Planches 01, 12, 13 et 14 de la maquette.

-- Les lignes portent leurs ventes (pour les compter sous n'importe quel filtre), les pertes et les
-- invendus leur boutique, et les arrivages leur coût (pour retracer la valeur du stock).
create or replace function public.analyser(debut date, fin date) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  depuis timestamptz := debut::timestamp at time zone 'Europe/Paris';
  jusque timestamptz := (fin + 1)::timestamp at time zone 'Europe/Paris';
begin
  perform prive.exiger_administrateur();
  return jsonb_build_object(
    'devise', (select r.devise_reference from public.reglage r),
    'lignes', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.jour, x.nom, x.vendeur_nom), '[]')
      from (
        select (v.vendue_le at time zone 'Europe/Paris')::date as jour,
          m.id as modele, m.nom,
          c.id as categorie, concat_ws(' / ', parente.nom, c.nom) as categorie_nom,
          v.vendeur, p.nom as vendeur_nom, v.point_de_vente as point, pv.nom as point_nom,
          array_agg(distinct v.id) as ventes,
          sum(l.quantite) as quantite,
          coalesce(sum(prive.en_reference(l.quantite * l.prix, v.devise, v.vendue_le)), 0) as ca,
          coalesce(sum(prive.en_reference(cv.benefice, cv.devise, v.vendue_le)), 0) as benefice,
          coalesce(sum(l.quantite) filter (where cv.ligne is null), 0) as sans_benefice,
          coalesce(sum(l.quantite)
            filter (where prive.en_reference(l.prix, v.devise, v.vendue_le) is null), 0) as sans_ca
        from public.vente v
          join public.ligne_vente l on l.vente = v.id
          join public.modele m on m.id = l.modele
          join public.categorie c on c.id = m.categorie
          left join public.categorie parente on parente.id = c.parent
          join public.profil p on p.id = v.vendeur
          join public.point_de_vente pv on pv.id = v.point_de_vente
          left join public.cout_vente cv on cv.ligne = l.id
        where v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque
          and not exists (select from public.retour r where r.ligne = l.id)
        group by 1, m.id, c.id, parente.nom, v.vendeur, p.nom, v.point_de_vente, pv.nom) x),
    'pertes', (
      select coalesce(jsonb_agg(to_jsonb(y) order by y.jour), '[]')
      from (select (p.le at time zone 'Europe/Paris')::date as jour, p.point, m.categorie,
          coalesce(sum(p.cout), 0) as cout
        from prive.pertes() p join public.modele m on m.id = p.modele
        where p.le >= depuis and p.le < jusque group by 1, 2, 3) y),
    'arrivages', (
      select coalesce(jsonb_agg(to_jsonb(a) order by a.jour), '[]')
      from (select (e.recu_le at time zone 'Europe/Paris')::date as jour, e.point_de_vente as point,
          coalesce(sum(l.recue * prive.cout_unitaire(e.id, l.modele)), 0) as cout
        from public.envoi e join public.ligne_envoi l on l.envoi = e.id
        where l.recue > 0 and e.recu_le >= depuis and e.recu_le < jusque group by 1, 2) a),
    -- En stock dans une boutique, sans une seule vente sur la période dans celle-ci (F40).
    'invendus', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.nom, 'categorie', m.categorie,
        'stock', s.disponible, 'point', s.point_de_vente, 'point_nom', pv.nom)
        order by s.disponible desc, m.nom, pv.nom), '[]')
      from (select point_de_vente, modele, sum(disponible) as disponible
          from prive.stock_point group by 1, 2) s
        join public.modele m on m.id = s.modele
        join public.point_de_vente pv on pv.id = s.point_de_vente
      where s.disponible > 0 and not exists (
        select from public.ligne_vente l join public.vente v on v.id = l.vente
        where l.modele = m.id and v.point_de_vente = s.point_de_vente and v.annulee_le is null
          and v.vendue_le >= depuis and v.vendue_le < jusque
          and not exists (select from public.retour r where r.ligne = l.id))));
end $$;

-- Équipe : un numéro de contact, sans rapport avec la connexion, qui reste l'e-mail.
alter table public.profil add column telephone text check (length(telephone) <= 30);

drop function public.lister_vendeurs();
create function public.lister_vendeurs()
  returns table (id uuid, nom text, actif boolean, mot_de_passe_provisoire boolean,
    telephone text, email text, point_de_vente text, point uuid)
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return query
    select p.id, p.nom, p.actif, p.mot_de_passe_provisoire,
      nullif(coalesce(p.telephone, '+' || nullif(u.phone::text, '')), ''), u.email::text, v.nom, v.id
    from public.profil p
    join auth.users u on u.id = p.id
    left join public.point_de_vente v on v.id = p.point_de_vente
    where p.role = 'vendeur'
    order by p.actif desc, lower(p.nom), p.id;
end $$;
grant execute on function public.lister_vendeurs() to authenticated;

create function public.modifier_vendeur(compte uuid, nom text, telephone text, point_de_vente uuid)
  returns void language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_vendeur(compte);
  if modifier_vendeur.point_de_vente is null then
    raise not_null_violation using message = 'Un vendeur est rattaché à un point de vente.';
  end if;
  update public.profil p set nom = btrim(modifier_vendeur.nom), telephone = btrim(modifier_vendeur.telephone),
      point_de_vente = modifier_vendeur.point_de_vente
    where p.id = compte;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vendeur modifié', compte);
end $$;
grant execute on function public.modifier_vendeur(uuid, text, text, uuid) to authenticated;

-- Règles de vente : un paiement mobile reçu par le responsable ne doit rien au vendeur. Figé à la
-- vente, pour qu'un changement de réglage ne modifie pas les soldes passés.
alter table public.reglage add destinataire_mobile text not null default 'vendeur'
  check (destinataire_mobile in ('vendeur', 'responsable'));
alter table public.vente add au_responsable boolean not null default false;

create function prive.dater_destinataire() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  new.au_responsable := coalesce(new.paiement in ('orange_money', 'mtn_momo', 'wave'), false)
    and (select r.destinataire_mobile = 'responsable' from public.reglage r);
  return new;
end $$;
create trigger destinataire before insert or update of paiement on public.vente
  for each row execute function prive.dater_destinataire();

create function public.choisir_destinataire_mobile(destinataire text) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  ancien text;
begin
  perform prive.exiger_administrateur();
  select r.destinataire_mobile into ancien from public.reglage r for update;
  if ancien is distinct from destinataire then
    update public.reglage set destinataire_mobile = destinataire where seul;
    insert into public.historique (auteur, action, avant)
      values (auth.uid(), 'destinataire des paiements mobiles changé',
        jsonb_build_object('destinataire_mobile', ancien));
  end if;
end $$;
grant execute on function public.choisir_destinataire_mobile(text) to authenticated;

create or replace function prive.solde(vendeur uuid, devise text, depuis timestamptz, jusque timestamptz)
  returns table (encaisse numeric, encaisse_total numeric, verse numeric)
  language sql stable set search_path = '' as $$
  with e as (
    select l.quantite * l.prix as montant, v.vendue_le as le
    from public.vente v join public.ligne_vente l on l.vente = v.id
    where v.vendeur = solde.vendeur and v.devise = solde.devise and v.annulee_le is null
      and not v.au_responsable
    union all
    select -r.montant, r.retourne_le from public.retour r
    where r.vendeur = solde.vendeur and r.devise = solde.devise and r.par_vendeur)
  select
    coalesce((select sum(montant) from e where le >= depuis and le < jusque), 0),
    coalesce((select sum(montant) from e), 0),
    coalesce((select sum(x.montant_du) from public.versement x
      where x.vendeur = solde.vendeur and x.devise_due = solde.devise and x.confirme_le is not null), 0) $$;

-- Un taux peut prendre effet plus tard. Jamais dans le passé : ce qui est déjà compté ne bouge pas.
drop function public.fixer_taux(text, numeric);
create function public.fixer_taux(devise text, taux numeric, effet date default null) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  jour date := (now() at time zone 'Europe/Paris')::date;
begin
  perform prive.exiger_administrateur();
  if effet < jour then
    raise exception 'La date d''effet ne peut pas être passée.';
  end if;
  if coalesce(effet, jour) > jour or prive.taux_actuel(devise) is distinct from round(taux, 6) then
    insert into public.taux_change (devise, taux, debut) values (devise, taux,
      case when effet > jour then effet::timestamp at time zone 'Europe/Paris' else clock_timestamp() end);
  end if;
end $$;
grant execute on function public.fixer_taux(text, numeric, date) to authenticated;

create or replace function prive.taux_actuel(devise text) returns numeric
  language sql stable set search_path = '' as $$
  select case when taux_actuel.devise = 'EUR' then 1 else
    (select t.taux from public.taux_change t where t.devise = taux_actuel.devise and t.debut <= clock_timestamp()
      order by t.debut desc limit 1) end $$;

create or replace view public.taux_en_vigueur with (security_invoker = true) as
  select distinct on (devise) devise, taux, debut
  from public.taux_change where debut <= clock_timestamp() order by devise, debut desc;
