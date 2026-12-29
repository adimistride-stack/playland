-- F35 : un transfert est un envoi d'une boutique vers une autre. Le vendeur qui reçoit le scanne
-- comme un arrivage, hors ligne compris, et le coût des appareils les suit.
alter table public.envoi add column origine uuid references public.point_de_vente,
  add constraint envoi_origine check (origine <> point_de_vente),
  add column etiquetage text not null default 'depart' check (etiquetage in ('depart', 'reception'));
comment on column public.envoi.origine is 'La boutique de départ d''un transfert. Vide pour un arrivage.';

-- Les téléphones partis d'un arrivage par un transfert : ils comptent toujours comme reçus là-bas.
create table public.transfert_telephone (
  envoi uuid not null references public.envoi,
  unite uuid not null references public.unite on delete cascade,
  arrivage uuid not null references public.envoi,
  primary key (envoi, unite)
);
create index transfert_telephone_arrivage on public.transfert_telephone (arrivage);
create index transfert_telephone_unite on public.transfert_telephone (unite);
alter table public.transfert_telephone enable row level security;
grant select on public.transfert_telephone to authenticated;
create policy transfert_telephone_lecture on public.transfert_telephone for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- L'historique d'un téléphone dit dans quel envoi il était à chaque statut.
alter table public.statut_telephone add column envoi uuid references public.envoi;
update public.statut_telephone s set envoi = u.envoi from public.unite u where u.id = s.unite;
create or replace function prive.dater_statut() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.statut <> old.statut then
    insert into public.statut_telephone (unite, statut, le, envoi)
      values (new.id, new.statut, new.statut_le, new.envoi);
  end if;
  return null;
end $$;

create sequence prive.numero_transfert;

create function public.transferer(origine uuid, destination uuid, codes text[], accessoires jsonb) returns uuid
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  cle uuid;
  monnaie text := (select r.devise_reference from public.reglage r);
  boutique text;
  manquant text;
  a record;
  ligne uuid;
begin
  perform prive.exiger_administrateur();
  if origine = destination then
    raise exception 'Choisissez deux boutiques différentes.';
  end if;
  select p.nom into boutique from public.point_de_vente p where p.id = origine;
  if boutique is null or not exists (select from public.point_de_vente p where p.id = destination) then
    raise exception 'Choisissez la boutique de départ et celle d''arrivée.';
  end if;
  codes := coalesce(codes, '{}');
  accessoires := coalesce(accessoires, '[]');
  if cardinality(codes) = 0 and jsonb_array_length(accessoires) = 0 then
    raise exception 'Choisissez au moins un article à transférer.';
  end if;

  perform from public.unite u where u.code = any (codes) for update;
  select c into manquant from unnest(codes) as c
    where not exists (select from public.unite u join public.envoi e on e.id = u.envoi
      where u.code = c and u.statut = 'en_stock' and e.point_de_vente = origine)
    limit 1;
  if manquant is not null then
    raise exception 'Le téléphone % n''est pas en stock à %.', left(manquant, 48), boutique;
  end if;
  perform from public.stock_accessoire s where s.point_de_vente = origine for update;
  if exists (select from jsonb_to_recordset(accessoires) as x (modele uuid, quantite integer)
      where x.quantite is null or x.quantite < 1 or x.quantite > coalesce((select s.quantite
        from public.stock_accessoire s where s.point_de_vente = origine and s.modele = x.modele), 0)) then
    raise exception 'La quantité dépasse le stock de %.', boutique;
  end if;

  insert into public.envoi (reference, point_de_vente, date_envoi, statut, parti_le, origine)
    values ('TRF-' || lpad(nextval('prive.numero_transfert')::text, 4, '0'), destination, current_date,
      'attendu', now(), origine)
    returning id into cle;

  -- Le coût est lu avant le départ : il devient le prix d'achat de l'envoi, sans nouveaux frais.
  for a in
    select u.modele, count(*)::integer as quantite,
        case when count(prive.cout_unitaire(u.envoi, u.modele)) = count(*)
          then avg(prive.cout_unitaire(u.envoi, u.modele)) end as cout
      from public.unite u where u.code = any (codes) group by u.modele
    union all
    select x.modele, x.quantite, prive.cout_accessoire(origine, x.modele, 0)
      from jsonb_to_recordset(accessoires) as x (modele uuid, quantite integer)
  loop
    insert into public.ligne_envoi (envoi, modele, quantite) values (cle, a.modele, a.quantite)
      returning id into ligne;
    if round(a.cout, 3) > 0 then
      insert into public.cout_ligne (ligne, prix_achat, devise) values (ligne, round(a.cout, 3), monnaie);
    end if;
  end loop;
  update public.stock_accessoire s set quantite = s.quantite - x.quantite
    from jsonb_to_recordset(accessoires) as x (modele uuid, quantite integer)
    where s.point_de_vente = origine and s.modele = x.modele;
  perform prive.figer_taux(cle);

  insert into public.transfert_telephone (envoi, unite, arrivage)
    select cle, u.id, u.envoi from public.unite u where u.code = any (codes);
  update public.unite u set envoi = cle, statut = 'en_transit', statut_le = now(), recue_le = null, au_depart = true
    where u.code = any (codes);
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'transfert entre boutiques', cle,
      jsonb_build_object('origine', origine, 'codes', codes, 'accessoires', accessoires));
  return cle;
end $$;
grant execute on function public.transferer(uuid, uuid, text[], jsonb) to authenticated;

-- F56 depuis le site : l'administrateur saisit les IMEI, où que soit le téléphone.
create function public.saisir_imeis(code text, imeis text[]) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  perform prive.enregistrer_imeis(code, coalesce(imeis, '{}'),
    (select e.point_de_vente from public.unite u join public.envoi e on e.id = u.envoi where u.code = code));
end $$;
grant execute on function public.saisir_imeis(text, text[]) to authenticated;

-- « Au départ » attribue les codes tout de suite ; « À la réception » laisse le vendeur étiqueter.
create function public.choisir_etiquetage(envoi uuid, choix text) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_preparation(envoi);
  update public.envoi e set etiquetage = choix where e.id = envoi;
  if choix = 'depart' then
    perform public.preparer_etiquettes(envoi);
  end if;
end $$;
grant execute on function public.choisir_etiquetage(uuid, text) to authenticated;

-- La planche 04 ajoute la photo, la description et ce qui est en route vers chaque boutique.
create or replace function public.consulter_stock() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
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
          from boutique b join public.point_de_vente pv on pv.id = b.point_de_vente where b.modele = m.id))
      order by lower(m.nom), m.id), '[]')
    from public.modele m
      join public.categorie c on c.id = m.categorie
      left join public.categorie p on p.id = c.parent
    where exists (select from boutique b where b.modele = m.id));
end $$;

-- L'historique du téléphone : chaque statut avec sa boutique et son envoi, et la date de l'étiquette.
create or replace function public.chercher_telephone(recherche text) returns jsonb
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
    from (select u.code, jsonb_build_object('code', u.code, 'modele_id', m.id, 'modele', m.nom,
        'description', m.description, 'photo', m.photo,
        'point_id', pv.id, 'point', pv.nom, 'envoi', e.id, 'reference', e.reference, 'statut', u.statut,
        'etiquette_le', (select p.cree_le from public.etiquette t join public.planche p on p.id = t.planche
          where t.code = u.code),
        'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id),
        'statuts', (select jsonb_agg(jsonb_build_object('statut', s.statut, 'le', s.le,
              'reference', v.reference, 'point', w.nom) order by s.id desc)
          from public.statut_telephone s
            join public.envoi v on v.id = coalesce(s.envoi, u.envoi)
            join public.point_de_vente w on w.id = v.point_de_vente
          where s.unite = u.id)) as telephone
      from public.unite u
        join public.modele m on m.id = u.modele
        join public.envoi e on e.id = u.envoi
        join public.point_de_vente pv on pv.id = e.point_de_vente
      where u.code like '%' || cherche || '%'
        or exists (select from public.imei i where i.unite = u.id and i.numero like '%' || cherche || '%')
      order by u.code limit 20) x);
end $$;
