-- Supprimer une boutique ou un article : jamais utilisé, il disparaît ; sinon il est retiré des
-- listes et les anciennes ventes restent justes.

alter table public.point_de_vente add column retire_le timestamptz;
alter table public.modele add column retire_le timestamptz;

-- Le nom d'une boutique ou d'un article retiré redevient libre.
drop index public.point_de_vente_nom_unique;
create unique index point_de_vente_nom_unique on public.point_de_vente (lower(btrim(nom)))
  where retire_le is null;
drop index public.modele_nom_unique;
create unique index modele_nom_unique on public.modele (lower(btrim(marque)), lower(btrim(nom)))
  where retire_le is null;

create function public.supprimer_point_de_vente(point uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  ancien public.point_de_vente;
  issue text := 'supprime';
begin
  perform prive.exiger_administrateur();
  select * into ancien from public.point_de_vente p where p.id = point and p.retire_le is null for update;
  if not found then
    raise exception 'point de vente introuvable' using errcode = 'P0002';
  end if;
  if exists (select from public.profil p where p.point_de_vente = point and p.actif) then
    return 'vendeurs';
  end if;
  if exists (select from public.unite u join public.envoi e on e.id = u.envoi
      where e.point_de_vente = point and u.statut in ('en_stock', 'en_transit'))
    or exists (select from public.stock_accessoire s where s.point_de_vente = point and s.quantite > 0)
    or exists (select from public.envoi e
      where (e.point_de_vente = point or e.origine = point) and e.statut <> 'recu')
  then
    return 'stock';
  end if;
  begin
    delete from public.point_de_vente p where p.id = point;
  exception when foreign_key_violation then
    update public.point_de_vente p set retire_le = now() where p.id = point;
    issue := 'retire';
  end;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'point de vente supprimé', point, to_jsonb(ancien));
  return issue;
end $$;

create function public.supprimer_modele(article uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  ancien public.modele;
  issue text := 'supprime';
begin
  perform prive.exiger_administrateur();
  select * into ancien from public.modele m where m.id = article and m.retire_le is null for update;
  if not found then
    raise exception 'article introuvable' using errcode = 'P0002';
  end if;
  if exists (select from public.unite u where u.modele = article and u.statut in ('en_stock', 'en_transit'))
    or exists (select from public.stock_accessoire s where s.modele = article and s.quantite > 0)
    or exists (select from public.ligne_envoi l join public.envoi e on e.id = l.envoi
      where l.modele = article and e.statut <> 'recu')
  then
    return 'stock';
  end if;
  begin
    delete from public.code_barres c where c.modele = article;
    delete from public.prix_vente p where p.modele = article;
    delete from public.modele m where m.id = article;
  exception when foreign_key_violation then
    -- Son code-barres redevient libre ; ses prix restent, pour les anciennes ventes.
    delete from public.code_barres c where c.modele = article;
    update public.modele m set retire_le = now() where m.id = article;
    issue := 'retire';
  end;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'modèle supprimé', article, to_jsonb(ancien));
  return issue;
end $$;

revoke all on function public.supprimer_point_de_vente(uuid), public.supprimer_modele(uuid) from public, anon;
grant execute on function public.supprimer_point_de_vente(uuid), public.supprimer_modele(uuid) to authenticated;

CREATE OR REPLACE FUNCTION prive.stock_sans_fiche(point uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with presente as (
    select u.id, u.code, u.modele, u.statut, u.statut_le
    from public.unite u join public.envoi e on e.id = u.envoi where e.point_de_vente = point)
  select jsonb_build_object('devise', d.code, 'decimales', d.decimales,
    'modeles', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.nom, 'marque', m.marque, 'description', m.description,
        'par_unite', m.suivi = 'unite', 'photo', m.photo, 'prix', prive.prix_local(m.id, d.code), 'seuil', m.seuil_alerte,
        'categorie', (select coalesce(p.nom || ' / ', '') || c.nom
          from public.categorie c left join public.categorie p on p.id = c.parent where c.id = m.categorie),
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id),
        'quantite', coalesce((select s.quantite from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id), 0),
        'telephones', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code, 'imeis',
            (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
            order by u.code), '[]')
          from presente u where u.modele = m.id and u.statut = 'en_stock'))
        order by m.cree_le, lower(m.marque || ' ' || m.nom), m.id), '[]')
      from public.modele m
      where m.retire_le is null and (exists (select from presente u where u.modele = m.id and u.statut = 'en_stock')
        or exists (select from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id and s.quantite > 0)
        or exists (select from public.ligne_envoi l join public.envoi e on e.id = l.envoi
          where l.modele = m.id and e.point_de_vente = point and e.statut = 'attendu')
        or exists (select from public.ligne_vente l join public.vente v on v.id = l.vente
          where l.modele = m.id and v.point_de_vente = point and v.vendue_le > now() - interval '2 days')
        or (m.seuil_alerte is not null
          and exists (select from prive.stock_point s where s.point_de_vente = point and s.modele = m.id)))),
    -- Pour dire « déjà vendu » plutôt que « inconnu ».
    'vendus', (select coalesce(jsonb_agg(u.code), '[]') from presente u
      where u.statut = 'vendu' and u.statut_le > now() - interval '90 days'))
  from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point $function$;

CREATE OR REPLACE FUNCTION public.consulter_stock()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform prive.exiger_administrateur();
  return (
    with transit as (
      select e.point_de_vente, l.modele,
        sum(greatest(l.quantite - case when m.suivi = 'quantite' then l.recue else
          (select count(*) from public.unite u
            where u.envoi = e.id and u.modele = l.modele and u.recue_le is not null) end, 0))::integer as transit
      from public.envoi e
        join public.ligne_envoi l on l.envoi = e.id
        join public.modele m on m.id = l.modele
      where e.statut = 'attendu'
      group by e.point_de_vente, l.modele),
    boutique as (
      select point_de_vente, modele from prive.stock_point
      union select point_de_vente, modele from transit where transit > 0
      -- La boutique d'où tout est parti reste visible, pour pouvoir alerter.
      union select e.origine, l.modele from public.envoi e join public.ligne_envoi l on l.envoi = e.id
        where e.origine is not null)
    select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.nom, 'description', m.description,
        'photo', m.photo, 'categorie', m.categorie, 'categorie_parente', c.parent,
        'categorie_nom', coalesce(p.nom || ' / ', '') || c.nom,
        'par_unite', m.suivi = 'unite', 'seuil', m.seuil_alerte,
        'points', (
          select jsonb_agg(jsonb_build_object('point', pv.id, 'nom', pv.nom,
              'disponible', coalesce((select sum(s.disponible) from prive.stock_point s
                where s.point_de_vente = pv.id and s.modele = m.id), 0),
              'transit', coalesce((select t.transit from transit t
                where t.point_de_vente = pv.id and t.modele = m.id), 0),
              'telephones', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code,
                    'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
                    order by u.code), '[]')
                from public.unite u join public.envoi e on e.id = u.envoi
                where u.modele = m.id and e.point_de_vente = pv.id and u.statut = 'en_stock'))
              order by pv.nom)
          from boutique b join public.point_de_vente pv on pv.id = b.point_de_vente where b.modele = m.id and pv.retire_le is null))
      order by lower(m.nom), m.id), '[]')
    from public.modele m
      join public.categorie c on c.id = m.categorie
      left join public.categorie p on p.id = c.parent
    where m.retire_le is null and exists (select from boutique b where b.modele = m.id));
end $function$;
