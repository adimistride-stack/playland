create type public.statut_envoi as enum ('preparation', 'attendu');
comment on type public.statut_envoi is 'preparation : modifiable ; attendu : parti, en attente de réception.';

create sequence prive.numero_envoi;

create table public.envoi (
  id uuid primary key default gen_random_uuid(),
  reference text not null check (btrim(reference) <> '' and length(reference) <= 40),
  point_de_vente uuid not null references public.point_de_vente,
  date_envoi date not null,
  statut public.statut_envoi not null default 'preparation',
  parti_le timestamptz,
  cree_le timestamptz not null default now(),
  check ((statut = 'preparation') = (parti_le is null))
);
create unique index envoi_reference_unique on public.envoi (lower(btrim(reference)));
create index envoi_point_de_vente on public.envoi (point_de_vente);

create table public.ligne_envoi (
  id uuid primary key default gen_random_uuid(),
  envoi uuid not null references public.envoi,
  modele uuid not null references public.modele,
  quantite integer not null check (quantite between 1 and 9999),
  unique (envoi, modele)
);
create index ligne_envoi_modele on public.ligne_envoi (modele);

-- F10 : tout ce qui touche au coût vit à part, dans des tables qu'un vendeur ne lit jamais.
create table public.cout_ligne (
  ligne uuid primary key references public.ligne_envoi on delete cascade,
  prix_achat numeric(14, 3) not null check (prix_achat > 0),
  devise text not null references public.devise
);
create table public.cout_frais (
  envoi uuid not null references public.envoi,
  nature text not null check (nature in ('transport', 'douane', 'autres')),
  montant numeric(14, 3) not null check (montant > 0),
  devise text not null references public.devise,
  primary key (envoi, nature)
);
create table public.cout_taux (
  envoi uuid not null references public.envoi,
  devise text not null references public.devise,
  taux numeric(18, 6) not null check (taux > 0),
  primary key (envoi, devise)
);
comment on table public.cout_taux is 'Taux figés au départ de l''envoi (F13) : ce que valait 1 euro.';

alter table public.envoi enable row level security;
alter table public.ligne_envoi enable row level security;
alter table public.cout_ligne enable row level security;
alter table public.cout_frais enable row level security;
alter table public.cout_taux enable row level security;
grant select on public.envoi, public.ligne_envoi, public.cout_ligne, public.cout_frais, public.cout_taux
  to authenticated;

-- F15 : un vendeur voit les envois partis vers son point de vente, jamais ceux en préparation.
create policy envoi_lecture on public.envoi for select to authenticated
  using ((select prive.role_courant()) = 'administrateur'
    or (statut <> 'preparation' and point_de_vente = (select prive.point_de_vente_courant())));
create policy ligne_envoi_lecture on public.ligne_envoi for select to authenticated
  using (exists (select from public.envoi e where e.id = ligne_envoi.envoi));
create policy cout_ligne_lecture on public.cout_ligne for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy cout_frais_lecture on public.cout_frais for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy cout_taux_lecture on public.cout_taux for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- Le type de suivi commande le parcours d'un envoi : il ne change plus une fois le modèle envoyé.
create function prive.suivi_fige() returns trigger
  language plpgsql set search_path = '' as $$
begin
  if exists (select from public.ligne_envoi l where l.modele = new.id) then
    raise exception 'Le type de suivi ne change plus : ce modèle figure dans un envoi.';
  end if;
  return new;
end $$;
create trigger suivi_fige before update on public.modele
  for each row when (old.suivi is distinct from new.suivi) execute function prive.suivi_fige();

-- L'envoi complet, coûts compris, pour l'historique que seul l'administrateur lit.
create function prive.fiche_envoi(envoi uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select to_jsonb(e) || jsonb_build_object(
    'lignes', (select jsonb_agg(jsonb_build_object('modele', l.modele, 'quantite', l.quantite,
        'prix_achat', c.prix_achat, 'devise', c.devise) order by l.modele)
      from public.ligne_envoi l left join public.cout_ligne c on c.ligne = l.id where l.envoi = e.id),
    'frais', (select jsonb_agg(jsonb_build_object('nature', f.nature, 'montant', f.montant,
        'devise', f.devise) order by f.nature)
      from public.cout_frais f where f.envoi = e.id))
  from public.envoi e where e.id = fiche_envoi.envoi $$;

-- Verrouille l'envoi jusqu'à la fin de la transaction : deux gestes simultanés passent l'un après l'autre.
create function prive.verrouiller_envoi(envoi uuid) returns public.statut_envoi
  language plpgsql set search_path = '' as $$
declare
  statut public.statut_envoi;
begin
  perform prive.exiger_administrateur();
  select e.statut into statut from public.envoi e where e.id = verrouiller_envoi.envoi for update;
  if not found then
    raise no_data_found using message = 'Envoi inconnu.';
  end if;
  return statut;
end $$;

create function prive.exiger_preparation(envoi uuid) returns void
  language plpgsql set search_path = '' as $$
begin
  if prive.verrouiller_envoi(envoi) <> 'preparation' then
    raise exception 'Cet envoi est déjà parti.';
  end if;
end $$;

create function prive.ecrire_couts(envoi uuid, lignes jsonb, frais jsonb) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
begin
  if exists (
    select from (
      select l.prix as montant, l.devise from jsonb_to_recordset(ecrire_couts.lignes) as l (prix numeric, devise text)
      union all
      select f.montant, f.devise from jsonb_to_recordset(ecrire_couts.frais) as f (montant numeric, devise text)
    ) m join public.devise d on d.code = m.devise
    where m.montant <> round(m.montant, d.decimales)
  ) then
    raise check_violation using message = 'Trop de décimales pour cette devise.';
  end if;
  insert into public.cout_ligne (ligne, prix_achat, devise)
    select l.id, n.prix, n.devise
    from jsonb_to_recordset(ecrire_couts.lignes) as n (modele uuid, prix numeric, devise text)
    join public.ligne_envoi l on l.envoi = ecrire_couts.envoi and l.modele = n.modele
    on conflict (ligne) do update set prix_achat = excluded.prix_achat, devise = excluded.devise;
  delete from public.cout_frais f where f.envoi = ecrire_couts.envoi
    and f.nature not in (select n.nature from jsonb_to_recordset(ecrire_couts.frais) as n (nature text));
  insert into public.cout_frais (envoi, nature, montant, devise)
    select ecrire_couts.envoi, n.nature, n.montant, n.devise
    from jsonb_to_recordset(ecrire_couts.frais) as n (nature text, montant numeric, devise text)
    on conflict (envoi, nature) do update set montant = excluded.montant, devise = excluded.devise;
end $$;

-- L'envoi, ses lignes et ses coûts ensemble, ou rien. Sans identifiant, l'envoi est créé ; sans
-- référence, elle est attribuée.
create function public.enregistrer_envoi(envoi uuid, reference text, point_de_vente uuid, date_envoi date,
    lignes jsonb, frais jsonb) returns uuid
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  cle uuid := enregistrer_envoi.envoi;
  ref text := btrim(coalesce(enregistrer_envoi.reference, ''));
  numero text;
  avant jsonb;
begin
  perform prive.exiger_administrateur();
  if coalesce(jsonb_array_length(enregistrer_envoi.lignes), 0) = 0 then
    raise exception 'Un envoi contient au moins un modèle.';
  end if;
  if cle is null then
    while ref = '' or (numero is not null
        and exists (select from public.envoi e where lower(btrim(e.reference)) = lower(ref))) loop
      numero := nextval('prive.numero_envoi')::text;
      ref := 'ENV-' || lpad(numero, greatest(4, length(numero)), '0');
    end loop;
    insert into public.envoi (reference, point_de_vente, date_envoi)
      values (ref, enregistrer_envoi.point_de_vente, enregistrer_envoi.date_envoi)
      returning id into cle;
  else
    perform prive.exiger_preparation(cle);
    avant := prive.fiche_envoi(cle);
    update public.envoi e set reference = coalesce(nullif(ref, ''), e.reference),
      point_de_vente = enregistrer_envoi.point_de_vente, date_envoi = enregistrer_envoi.date_envoi
      where e.id = cle;
    delete from public.ligne_envoi l where l.envoi = cle and l.modele not in
      (select n.modele from jsonb_to_recordset(enregistrer_envoi.lignes) as n (modele uuid));
  end if;
  insert into public.ligne_envoi (envoi, modele, quantite)
    select cle, n.modele, n.quantite
    from jsonb_to_recordset(enregistrer_envoi.lignes) as n (modele uuid, quantite integer)
    on conflict (envoi, modele) do update set quantite = excluded.quantite;
  perform prive.ecrire_couts(cle, enregistrer_envoi.lignes, enregistrer_envoi.frais);
  if avant is distinct from prive.fiche_envoi(cle) then
    insert into public.historique (auteur, action, cible, avant)
      values (auth.uid(), case when avant is null then 'envoi créé' else 'envoi modifié' end, cle, avant);
  end if;
  return cle;
end $$;

-- Les taux déjà figés ne bougent plus ; seuls ceux qui manquaient s'ajoutent.
create function prive.figer_taux(envoi uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
declare
  manquants text;
begin
  insert into public.cout_taux (envoi, devise, taux)
    select figer_taux.envoi, t.devise, t.taux from public.taux_en_vigueur t
    on conflict do nothing;
  select string_agg(u.devise, ', ' order by u.devise) into manquants
    from (select c.devise from public.cout_ligne c join public.ligne_envoi l on l.id = c.ligne
        where l.envoi = figer_taux.envoi
      union select f.devise from public.cout_frais f where f.envoi = figer_taux.envoi
      union select r.devise_reference from public.reglage r) u
    where u.devise <> 'EUR' and not exists (select from public.cout_taux t
      where t.envoi = figer_taux.envoi and t.devise = u.devise);
  if manquants is not null then
    raise exception 'Taux de change à saisir : %.', manquants;
  end if;
end $$;

create function public.faire_partir(envoi uuid) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_preparation(faire_partir.envoi);
  perform prive.figer_taux(faire_partir.envoi);
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'envoi parti', faire_partir.envoi, prive.fiche_envoi(faire_partir.envoi));
  update public.envoi e set statut = 'attendu', parti_le = now() where e.id = faire_partir.envoi;
end $$;

-- Les frais de douane se connaissent souvent après le départ : les coûts restent corrigeables,
-- pas les quantités.
create function public.corriger_couts(envoi uuid, lignes jsonb, frais jsonb) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  avant jsonb;
begin
  if prive.verrouiller_envoi(corriger_couts.envoi) = 'preparation' then
    raise exception 'Cet envoi est encore en préparation.';
  end if;
  avant := prive.fiche_envoi(corriger_couts.envoi);
  perform prive.ecrire_couts(corriger_couts.envoi, corriger_couts.lignes, corriger_couts.frais);
  perform prive.figer_taux(corriger_couts.envoi);
  if avant is distinct from prive.fiche_envoi(corriger_couts.envoi) then
    insert into public.historique (auteur, action, cible, avant)
      values (auth.uid(), 'coûts corrigés', corriger_couts.envoi, avant);
  end if;
end $$;

-- Au taux figé une fois l'envoi parti, au taux du jour avant. Null si un taux manque.
create function prive.convertir_cout(envoi uuid, montant numeric, de text, vers text) returns numeric
  language sql stable set search_path = '' as $$
  with e as (select e.statut from public.envoi e where e.id = convertir_cout.envoi),
  t as (
    select d.code, case when d.code = 'EUR' then 1
      when e.statut = 'preparation' then prive.taux_actuel(d.code)
      else (select c.taux from public.cout_taux c where c.envoi = convertir_cout.envoi and c.devise = d.code) end as taux
    from public.devise d cross join e where d.code in (de, vers))
  select case when de = vers then montant else
    montant * (select taux from t where code = vers) / (select taux from t where code = de) end $$;

-- Les frais se répartissent selon la valeur d'achat (F10). Tout est dans la devise de référence ;
-- un taux absent rend des montants vides, jamais un total partiel.
create function public.couts_envoi(envoi uuid)
  returns table (modele uuid, valeur numeric, frais numeric, cout_unitaire numeric)
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform prive.exiger_administrateur();
  return query
    with r as (select devise_reference as devise from public.reglage),
    v as (
      select l.modele, l.quantite,
        l.quantite * prive.convertir_cout(l.envoi, c.prix_achat, c.devise, r.devise) as valeur
      from public.ligne_envoi l join public.cout_ligne c on c.ligne = l.id cross join r
      where l.envoi = couts_envoi.envoi),
    total as (
      select case when count(v.valeur) = count(*) then sum(v.valeur) end as valeur from v),
    f as (
      select case when count(x.montant) = count(*) then coalesce(sum(x.montant), 0) end as montant
      from (select prive.convertir_cout(c.envoi, c.montant, c.devise, r.devise) as montant
        from public.cout_frais c cross join r where c.envoi = couts_envoi.envoi) x)
    select v.modele, round(v.valeur, 6), round(f.montant * v.valeur / total.valeur, 6),
      round((v.valeur + f.montant * v.valeur / total.valeur) / v.quantite, 6)
    from v cross join total cross join f;
end $$;

grant execute on function public.enregistrer_envoi(uuid, text, uuid, date, jsonb, jsonb),
  public.faire_partir(uuid), public.corriger_couts(uuid, jsonb, jsonb), public.couts_envoi(uuid) to authenticated;
