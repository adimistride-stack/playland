-- Planches 08 à 11 : comptage par modèle et recomptage, commentaire d'un retour, versements d'une
-- période, numéro d'une vente refusée et historique des opérations des téléphones.

alter table public.inventaire add modeles jsonb not null default '[]', add recomptage_le timestamptz;
alter table public.ligne_inventaire add commentaire text check (length(commentaire) <= 200);
-- Mêmes définitions que la migration des photos de retour, qui les remplit.
alter table public.retour
  add column if not exists commentaire text not null default '',
  add column if not exists photo boolean not null default false;
alter table public.operation add numero integer;
comment on column public.operation.numero is 'Numéro de vente gardé par une vente refusée.';

-- Attendu et compté de chaque modèle, au moment où l'inventaire arrive.
create function prive.comptage(point uuid, contenu jsonb) returns jsonb
  language sql stable set search_path = '' as $$
  with x as (
    select u.modele, 1 as attendu, 0 as compte
    from public.unite u join public.envoi e on e.id = u.envoi
    where e.point_de_vente = point and u.statut = 'en_stock'
    union all
    select s.modele, s.quantite, 0 from public.stock_accessoire s where s.point_de_vente = point
    union all
    select u.modele, 0, 1
    from (select distinct upper(btrim(c)) as code from jsonb_array_elements_text(contenu -> 'telephones') c) l
      join public.unite u on u.code = l.code join public.envoi e on e.id = u.envoi
    where not (e.point_de_vente = point and u.statut in ('retourne', 'defectueux'))
    union all
    select (a ->> 'modele')::uuid, 0, (a ->> 'quantite')::integer
    from jsonb_array_elements(contenu -> 'accessoires') a),
  y as (
    select modele, sum(attendu) as attendu, sum(compte) as compte from x group by modele
    having sum(attendu) > 0 or sum(compte) > 0)
  select coalesce(jsonb_agg(jsonb_build_object('modele', modele, 'attendu', attendu, 'compte', compte)), '[]')
  from y $$;

create function prive.figer_comptage() returns trigger language plpgsql set search_path = '' as $$
begin
  new.modeles := prive.comptage(new.point_de_vente,
    coalesce((select o.contenu from public.operation o where o.id = new.id), '{}'));
  return new;
end $$;
create trigger inventaire_comptage before insert on public.inventaire
  for each row execute function prive.figer_comptage();

update public.inventaire i set modeles = prive.comptage(i.point_de_vente, o.contenu)
  from public.operation o where o.id = i.id;

-- Une vente refusée prend son numéro au refus et le garde si elle est enregistrée ensuite.
create function prive.numeroter_refus() returns trigger language plpgsql set search_path = '' as $$
begin
  if new.nature = 'vente' and new.refus is not null and new.numero is null then
    new.numero := nextval('prive.numero_vente');
  end if;
  return new;
end $$;
create trigger operation_numero before update of refus on public.operation
  for each row execute function prive.numeroter_refus();

create function prive.reprendre_numero() returns trigger language plpgsql set search_path = '' as $$
begin
  new.numero := coalesce((select o.numero from public.operation o where o.id = new.id), new.numero);
  return new;
end $$;
create trigger vente_numero before insert on public.vente
  for each row execute function prive.reprendre_numero();

update public.operation o set numero = nextval('prive.numero_vente')
  where o.nature = 'vente' and o.refus is not null and not exists (select from public.vente v where v.id = o.id);

create function prive.reference(prefixe text, numero integer) returns text
  language sql immutable set search_path = '' as $$
  select prefixe || '-' || case when length(numero::text) < 4 then lpad(numero::text, 4, '0') else numero::text end $$;

drop function public.inventaires();
create function public.inventaires(point uuid default null) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(to_jsonb(x) order by x.le desc), '[]')
    from (select i.id, i.numero, i.fait_le as le, i.point_de_vente as point_id, pv.nom as point, p.nom as vendeur,
        i.attendus, i.comptes, i.recomptage_le, (select r.devise_reference from public.reglage r) as devise,
        (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'modele', l.modele, 'nom', m.nom,
            'description', m.description, 'photo', m.photo, 'code', l.code, 'attendu', l.attendu,
            'compte', l.compte, 'statut', u.statut, 'decision', l.decision, 'commentaire', l.commentaire,
            'cout', case when l.attendu > l.compte then coalesce(l.cout,
              case when l.unite is null
                then (l.attendu - l.compte) * prive.cout_accessoire(i.point_de_vente, l.modele, l.attendu - l.compte)
                else prive.cout_unitaire(u.envoi, u.modele) end) end)
            order by m.nom, l.code), '[]')
          from public.ligne_inventaire l
            left join public.modele m on m.id = l.modele left join public.unite u on u.id = l.unite
          where l.inventaire = i.id) as lignes,
        (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'nom', m.nom, 'description', m.description,
            'photo', m.photo, 'attendu', c.attendu, 'compte', c.compte) order by m.nom), '[]')
          from jsonb_to_recordset(i.modeles) c (modele uuid, attendu integer, compte integer)
            join public.modele m on m.id = c.modele) as modeles
      from public.inventaire i
        join public.point_de_vente pv on pv.id = i.point_de_vente
        join public.profil p on p.id = i.vendeur
      where point is null or i.point_de_vente = point
      order by i.fait_le desc limit 30) x);
end $$;
grant execute on function public.inventaires(uuid) to authenticated;

-- La décision et le commentaire du responsable, ensemble ou pas du tout.
create function public.corriger_ecart(ligne uuid, choix text, commentaire text default null) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  if length(btrim(coalesce(commentaire, ''))) > 200 then
    raise exception 'Le commentaire tient en 200 caractères.';
  end if;
  perform public.decider_ecart(ligne, choix);
  update public.ligne_inventaire l set commentaire = nullif(btrim(commentaire), '') where l.id = ligne;
end $$;
grant execute on function public.corriger_ecart(uuid, text, text) to authenticated;

-- Les écarts restent ouverts : le prochain comptage de la boutique les remplace.
create function public.demander_recomptage(inventaire uuid) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  update public.inventaire i set recomptage_le = now()
    where i.id = inventaire and i.recomptage_le is null
      and exists (select from public.ligne_inventaire l where l.inventaire = i.id and l.decision is null);
  if not found then
    raise exception 'Le recomptage est déjà demandé, ou il n''y a plus d''écart à vérifier.';
  end if;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'recomptage demandé', inventaire);
end $$;
grant execute on function public.demander_recomptage(uuid) to authenticated;

drop function public.retours();
create function public.retours(point uuid default null) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  return jsonb_build_object(
    'retours', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.decision is not null, x.le desc), '[]')
      from (select r.id, r.numero, r.retourne_le as le, u.code, m.marque || ' ' || m.nom as nom, m.photo as image,
          v.id as vente, v.numero as vente_numero, pv.nom as point, p.nom as vendeur, r.motif, r.commentaire,
          r.photo, r.montant, l.prix, r.devise, r.par_vendeur, r.decision
        from public.retour r
          join public.ligne_vente l on l.id = r.ligne
          join public.vente v on v.id = l.vente
          join public.unite u on u.id = r.unite
          join public.modele m on m.id = u.modele
          join public.point_de_vente pv on pv.id = r.point_de_vente
          join public.profil p on p.id = r.vendeur
        where point is null or r.point_de_vente = point
        order by r.decision is not null, r.retourne_le desc limit 100) x),
    'defauts', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.le desc), '[]')
      from (select d.id, d.declare_le as le, u.code, m.nom, d.quantite,
          pv.nom as point, p.nom as vendeur, d.commentaire
        from public.defaut d
          join public.modele m on m.id = d.modele
          join public.point_de_vente pv on pv.id = d.point_de_vente
          join public.profil p on p.id = d.vendeur
          left join public.unite u on u.id = d.unite
        where point is null or d.point_de_vente = point
        order by d.declare_le desc limit 100) x));
end $$;
grant execute on function public.retours(uuid) to authenticated;

-- Comme avant, avec la boutique, et ce que la période a remboursé et confirmé.
create or replace function public.comptes_vendeurs(debut date, fin date) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  depuis timestamptz := debut::timestamp at time zone 'Europe/Paris';
  jusque timestamptz := (fin + 1)::timestamp at time zone 'Europe/Paris';
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(jsonb_build_object('vendeur', p.id, 'nom', p.nom, 'point', pv.nom,
      'point_id', pv.id, 'devise', pv.devise, 'encaisse', s.encaisse, 'encaisse_total', s.encaisse_total,
      'verse', s.verse,
      'rembourse', (select coalesce(sum(r.montant), 0) from public.retour r
        where r.vendeur = p.id and r.devise = pv.devise and r.par_vendeur
          and r.retourne_le >= depuis and r.retourne_le < jusque),
      'verse_periode', (select coalesce(sum(v.montant_du), 0) from public.versement v
        where v.vendeur = p.id and v.devise_due = pv.devise and v.confirme_le is not null
          and v.date_versement between debut and fin))
      order by p.nom, p.id), '[]')
    from public.profil p
      join public.point_de_vente pv on pv.id = p.point_de_vente
      cross join lateral prive.solde(p.id, pv.devise, depuis, jusque) s
    where p.role = 'vendeur');
end $$;

-- Comme avant, avec le numéro de la vente refusée, sa boutique et la vente retenue.
create or replace function public.ventes_refusees() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(x.vente order by x.recue_le desc), '[]')
    from (select o.recue_le, jsonb_build_object('id', o.id, 'numero', o.numero, 'point_id', p.point_de_vente,
        'faite_le', o.faite_le, 'refus', o.refus, 'vendeur', p.nom, 'devise', pv.devise, 'articles', a.articles,
        'conflits', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code,
              'modele', m.marque || ' ' || m.nom, 'vendeur', pr.nom, 'vendue_le', v.vendue_le,
              'numero', v.numero, 'montant', l.prix * l.quantite,
              'remplacants', (select coalesce(jsonb_agg(r.code order by r.code), '[]')
                from public.unite r join public.envoi re on re.id = r.envoi
                where r.modele = u.modele and r.statut = 'en_stock' and re.point_de_vente = e.point_de_vente)
            ) order by u.code), '[]')
          from jsonb_array_elements(a.articles) article
            join public.unite u on u.code = upper(btrim(article ->> 'code')) and u.statut = 'vendu'
            join public.envoi e on e.id = u.envoi and e.point_de_vente = p.point_de_vente
            join public.modele m on m.id = u.modele
            join public.ligne_vente l on l.unite = u.id
              and not exists (select from public.retour r where r.ligne = l.id)
            join public.vente v on v.id = l.vente and v.annulee_le is null
            join public.profil pr on pr.id = v.vendeur)) as vente
      from public.operation o
        join public.profil p on p.id = o.auteur
        left join public.point_de_vente pv on pv.id = p.point_de_vente
        cross join lateral (select case when jsonb_typeof(o.contenu -> 'articles') = 'array'
          then o.contenu -> 'articles' else '[]' end as articles) a
      where o.nature = 'vente' and o.refus is not null and o.traite_le is null
      order by o.recue_le desc limit 100) x);
end $$;

-- Les opérations des téléphones, la dernière reçue d'abord. Une réception, saisie téléphone par
-- téléphone, ne fait qu'une ligne par envoi et par vendeur.
create function public.historique_operations(
  point uuid default null, genre text default null, etat text default null,
  debut date default null, fin date default null, recherche text default null)
  returns jsonb language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  return (
    with reception as (
      select min(o.id::text) as id, 'reception' as genre, o.auteur,
        'Réception ' || coalesce(e.reference, '') as libelle,
        greatest(0, count(*) filter (where o.nature = 'telephone_recu' and o.refus is null)
          - count(*) filter (where o.nature = 'reception_annulee' and o.refus is null))
          + coalesce(sum(case when o.nature = 'accessoires_recus' and o.refus is null
              and o.contenu ->> 'quantite' ~ '^[0-9]{1,6}$' then (o.contenu ->> 'quantite')::integer end), 0) as articles,
        max(o.faite_le) as faite_le, max(o.recue_le) as recue_le,
        case when bool_or(o.refus is not null and o.traite_le is null) then 'refusee' else 'synchronisee' end as etat
      from public.operation o left join public.envoi e on e.id::text = o.contenu ->> 'envoi'
      where o.nature in ('telephone_recu', 'reception_annulee', 'accessoires_recus', 'produit_inconnu',
        'reception_cloturee')
      group by o.auteur, e.reference),
    autre as (
      select o.id::text as id,
        case o.nature when 'annulation' then 'vente' else o.nature end as genre, o.auteur,
        case o.nature
          when 'vente' then coalesce('Vente ' || prive.reference('V', coalesce(v.numero, o.numero)), 'Vente')
          when 'annulation' then coalesce('Annulation ' || prive.reference('V', annulee.numero), 'Annulation')
          when 'versement' then coalesce('Versement ' || prive.reference('VR', ve.numero), 'Versement')
          when 'retour' then coalesce('Retour ' || prive.reference('R', r.numero), 'Retour')
          when 'inventaire' then coalesce('Inventaire ' || prive.reference('INV', i.numero), 'Inventaire')
          when 'defectueux' then 'Produit défectueux'
          when 'imeis' then 'IMEI saisis'
          else 'Opération inconnue' end as libelle,
        case o.nature
          when 'vente' then coalesce(
            (select case when count(*) = 1 then concat_ws(' · ', min(u.code), min(m.nom)
                  || case when min(l.quantite) > 1 then ' x ' || min(l.quantite) else '' end)
                when count(*) > 1 then sum(l.quantite) || ' articles' end
              from public.ligne_vente l join public.modele m on m.id = l.modele
                left join public.unite u on u.id = l.unite where l.vente = o.id),
            (select case when count(*) = 1 then concat_ws(' · ', min(upper(btrim(a ->> 'code'))), min(m.nom))
                when count(*) > 1 then count(*) || ' articles' end
              from jsonb_array_elements(case when jsonb_typeof(o.contenu -> 'articles') = 'array'
                  then o.contenu -> 'articles' else '[]' end) a
                left join public.unite u on u.code = upper(btrim(a ->> 'code'))
                left join public.modele m on m.id = u.modele or m.id::text = a ->> 'modele'))
          when 'retour' then concat_ws(' · ', ru.code, rm.nom)
          when 'defectueux' then concat_ws(' · ', du.code, dm.nom)
          when 'inventaire' then i.comptes || ' articles'
          when 'imeis' then o.contenu ->> 'code'
          when 'annulation' then o.contenu ->> 'motif' end as detail,
        ve.montant, ve.devise, o.faite_le, o.recue_le,
        case
          when o.nature = 'vente' and v.id is not null then case when v.annulee_le is null then 'validee' else 'annulee' end
          when o.refus is not null and o.traite_le is not null then 'reglee'
          when o.nature = 'vente' and o.refus like '%déjà vendu%' then 'conflit'
          when o.refus is not null then 'refusee'
          when o.nature = 'vente' then 'validee'
          else 'synchronisee' end as etat
      from public.operation o
        left join public.vente v on v.id = o.id
        left join public.vente annulee on o.nature = 'annulation' and annulee.id::text = o.contenu ->> 'vente'
        left join public.versement ve on ve.id = o.id
        left join public.retour r on r.id = o.id
        left join public.unite ru on ru.id = r.unite
        left join public.modele rm on rm.id = ru.modele
        left join public.defaut d on d.id = o.id
        left join public.unite du on du.id = d.unite
        left join public.modele dm on dm.id = d.modele
        left join public.inventaire i on i.id = o.id
      where o.nature not in ('telephone_recu', 'reception_annulee', 'accessoires_recus', 'produit_inconnu',
        'reception_cloturee')),
    tout as (
      select r.id, r.genre, r.auteur, r.libelle, r.articles || ' articles' as detail, null::numeric as montant,
        null::text as devise, r.faite_le, r.recue_le, r.etat from reception r
      union all
      select a.id, a.genre, a.auteur, a.libelle, a.detail, a.montant, a.devise, a.faite_le, a.recue_le, a.etat
      from autre a)
    select coalesce(jsonb_agg(to_jsonb(x) order by x.etat <> 'conflit', x.recue_le desc, x.faite_le desc, x.id), '[]')
    from (select t.id, t.libelle, t.detail, t.montant, t.devise, p.nom as auteur, t.faite_le, t.recue_le, t.etat
      from tout t join public.profil p on p.id = t.auteur
      where (point is null or p.point_de_vente = point)
        and (genre is null or t.genre = genre)
        and (etat is null or t.etat = etat)
        and (debut is null or t.faite_le >= debut::timestamp at time zone 'Europe/Paris')
        and (fin is null or t.faite_le < (fin + 1)::timestamp at time zone 'Europe/Paris')
        and (recherche is null
          or strpos(lower(concat_ws(' ', t.libelle, t.detail, p.nom)), lower(recherche)) > 0)
      order by t.etat <> 'conflit', t.recue_le desc, t.faite_le desc, t.id limit 200) x);
end $$;
grant execute on function public.historique_operations(uuid, text, text, date, date, text) to authenticated;
