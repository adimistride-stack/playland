-- F29, F30, F31 : la date de chaque statut, la consultation du stock et le seuil d'alerte.
alter table public.modele add seuil_alerte integer check (seuil_alerte between 1 and 100000);
comment on column public.modele.seuil_alerte is
  'Une boutique qui en a moins est signalée (F31). Vide : aucune alerte.';

create table public.statut_telephone (
  id bigint generated always as identity primary key,
  unite uuid not null references public.unite on delete cascade,
  statut public.statut_unite not null,
  le timestamptz not null
);
create index statut_telephone_unite on public.statut_telephone (unite);
alter table public.statut_telephone enable row level security;
grant select on public.statut_telephone to authenticated;
create policy statut_telephone_lecture on public.statut_telephone for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

create function prive.dater_statut() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.statut <> old.statut then
    insert into public.statut_telephone (unite, statut, le) values (new.id, new.statut, new.statut_le);
  end if;
  return null;
end $$;
create trigger unite_statut after insert or update of statut on public.unite
  for each row execute function prive.dater_statut();
insert into public.statut_telephone (unite, statut, le) select id, statut, statut_le from public.unite;

-- Ce que chaque boutique a reçu : une ligne à zéro reste, pour pouvoir alerter.
create view prive.stock_point as
  select e.point_de_vente, u.modele, count(*) filter (where u.statut = 'en_stock')::integer as disponible
    from public.unite u join public.envoi e on e.id = u.envoi
    where u.statut <> 'en_transit' group by e.point_de_vente, u.modele
  union all
  select point_de_vente, modele, quantite from public.stock_accessoire;

create function public.choisir_seuil(modele uuid, seuil integer) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  ancien integer;
begin
  perform prive.exiger_administrateur();
  if seuil not between 1 and 100000 then
    raise exception 'Le seuil va de 1 à 100 000.';
  end if;
  select m.seuil_alerte into ancien from public.modele m where m.id = modele for update;
  if not found then
    raise exception 'Modèle introuvable.';
  end if;
  if ancien is distinct from seuil then
    update public.modele m set seuil_alerte = seuil where m.id = modele;
    insert into public.historique (auteur, action, cible, avant)
      values (auth.uid(), 'seuil d''alerte changé', modele, jsonb_build_object('seuil_alerte', ancien));
  end if;
end $$;
grant execute on function public.choisir_seuil(uuid, integer) to authenticated;

-- Une fonction plutôt qu'une vue : la liste des téléphones n'est pas coupée à 1000 lignes.
create function public.consulter_stock() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'categorie', m.categorie, 'categorie_parente', c.parent, 'categorie_nom', coalesce(p.nom || ' / ', '') || c.nom,
        'par_unite', m.suivi = 'unite', 'seuil', m.seuil_alerte,
        'points', (
          select jsonb_agg(jsonb_build_object('point', pv.id, 'nom', pv.nom, 'disponible', s.disponible,
              'telephones', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code,
                    'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
                    order by u.code), '[]')
                from public.unite u join public.envoi e on e.id = u.envoi
                where u.modele = m.id and e.point_de_vente = pv.id and u.statut = 'en_stock'))
              order by pv.nom)
          from prive.stock_point s join public.point_de_vente pv on pv.id = s.point_de_vente where s.modele = m.id))
      order by lower(m.marque || ' ' || m.nom), m.id), '[]')
    from public.modele m
      join public.categorie c on c.id = m.categorie
      left join public.categorie p on p.id = c.parent
    where exists (select from prive.stock_point s where s.modele = m.id));
end $$;
grant execute on function public.consulter_stock() to authenticated;

-- F30 : par code interne ou par IMEI, quel que soit le statut.
create function public.chercher_telephone(recherche text) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
declare
  cherche text := upper(regexp_replace(coalesce(recherche, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  perform prive.exiger_administrateur();
  if length(cherche) < 4 then
    return '[]';
  end if;
  return (
    select coalesce(jsonb_agg(x.telephone order by x.code), '[]')
    from (select u.code, jsonb_build_object('code', u.code, 'modele', m.marque || ' ' || m.nom,
        'point', pv.nom, 'envoi', e.id, 'reference', e.reference, 'statut', u.statut,
        'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id),
        'statuts', (select jsonb_agg(jsonb_build_object('statut', s.statut, 'le', s.le) order by s.id desc)
          from public.statut_telephone s where s.unite = u.id)) as telephone
      from public.unite u
        join public.modele m on m.id = u.modele
        join public.envoi e on e.id = u.envoi
        join public.point_de_vente pv on pv.id = e.point_de_vente
      where u.code like '%' || cherche || '%'
        or exists (select from public.imei i where i.unite = u.id and i.numero like '%' || cherche || '%')
      order by u.code limit 20) x);
end $$;
grant execute on function public.chercher_telephone(text) to authenticated;

-- Comme avant, avec la catégorie et le seuil ; un modèle épuisé qui a un seuil reste visible.
create or replace function prive.stock(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  with presente as (
    select u.id, u.code, u.modele, u.statut, u.statut_le
    from public.unite u join public.envoi e on e.id = u.envoi where e.point_de_vente = point)
  select jsonb_build_object('devise', d.code, 'decimales', d.decimales,
    'modeles', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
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
        order by lower(m.marque || ' ' || m.nom), m.id), '[]')
      from public.modele m
      where exists (select from presente u where u.modele = m.id and u.statut = 'en_stock')
        or exists (select from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id and s.quantite > 0)
        or exists (select from public.ligne_envoi l join public.envoi e on e.id = l.envoi
          where l.modele = m.id and e.point_de_vente = point and e.statut = 'attendu')
        or exists (select from public.ligne_vente l join public.vente v on v.id = l.vente
          where l.modele = m.id and v.point_de_vente = point and v.vendue_le > now() - interval '2 days')
        or (m.seuil_alerte is not null
          and exists (select from prive.stock_point s where s.point_de_vente = point and s.modele = m.id))),
    -- Pour dire « déjà vendu » plutôt que « inconnu ».
    'vendus', (select coalesce(jsonb_agg(u.code), '[]') from presente u
      where u.statut = 'vendu' and u.statut_le > now() - interval '90 days'))
  from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point $$;
