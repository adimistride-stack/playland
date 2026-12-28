-- Prix et taux s'ajoutent sans jamais se modifier : l'ancien reste lisible (F13, F14).
create table public.prix_vente (
  id uuid primary key default gen_random_uuid(),
  modele uuid not null references public.modele,
  montant numeric(14, 3) not null check (montant > 0),
  devise text not null references public.devise,
  debut timestamptz not null default clock_timestamp(),
  auteur uuid not null default auth.uid() references public.profil
);
create index prix_vente_en_vigueur on public.prix_vente (modele, debut desc);

create table public.taux_change (
  id uuid primary key default gen_random_uuid(),
  devise text not null references public.devise check (devise <> 'EUR'),
  taux numeric(18, 6) not null check (taux > 0),
  debut timestamptz not null default clock_timestamp(),
  auteur uuid default auth.uid() references public.profil
);
comment on column public.taux_change.taux is 'Ce que vaut 1 euro dans cette devise.';
comment on column public.taux_change.auteur is 'Vide pour les parités fixes posées à l''installation.';
create index taux_change_en_vigueur on public.taux_change (devise, debut desc);

create table public.reglage (
  seul boolean primary key default true check (seul),
  devise_reference text not null references public.devise
);
comment on table public.reglage is 'Une seule ligne. Les bénéfices se calculent dans la devise de référence.';
insert into public.reglage (devise_reference) values ('EUR');

-- Parité fixe des deux francs CFA avec l'euro.
insert into public.taux_change (devise, taux) values ('XAF', 655.957), ('XOF', 655.957);

alter table public.prix_vente enable row level security;
alter table public.taux_change enable row level security;
alter table public.reglage enable row level security;
grant select on public.prix_vente, public.taux_change, public.reglage to authenticated;
create policy prix_vente_lecture on public.prix_vente for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy taux_change_lecture on public.taux_change for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy reglage_lecture on public.reglage for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

create view public.prix_actuel with (security_invoker = true) as
  select distinct on (modele) modele, montant, devise, debut
  from public.prix_vente order by modele, debut desc;
grant select on public.prix_actuel to authenticated;

create trigger journal after insert on public.prix_vente
  for each row execute function prive.journaliser('prix de vente fixé');
create trigger journal after insert on public.taux_change
  for each row execute function prive.journaliser('taux de change fixé');
-- Un réglage général ne vise aucune fiche.
alter table public.historique alter column cible drop not null;

create function public.fixer_prix(modele uuid, montant numeric, devise text) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform prive.exiger_administrateur();
  if fixer_prix.montant <> round(fixer_prix.montant,
      (select d.decimales from public.devise d where d.code = fixer_prix.devise)) then
    raise check_violation using message = 'Trop de décimales pour cette devise.';
  end if;
  -- Le même prix envoyé deux fois n'ajoute rien à l'historique.
  if not exists (select from public.prix_actuel a where a.modele = fixer_prix.modele
      and a.montant = fixer_prix.montant and a.devise = fixer_prix.devise) then
    insert into public.prix_vente (modele, montant, devise)
      values (fixer_prix.modele, fixer_prix.montant, fixer_prix.devise);
  end if;
end $$;
grant execute on function public.fixer_prix(uuid, numeric, text) to authenticated;

create function prive.taux_actuel(devise text) returns numeric
  language sql stable set search_path = '' as $$
  select case when taux_actuel.devise = 'EUR' then 1 else
    (select t.taux from public.taux_change t where t.devise = taux_actuel.devise order by t.debut desc limit 1) end $$;

create function public.fixer_taux(devise text, taux numeric) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  if prive.taux_actuel(fixer_taux.devise) is distinct from round(fixer_taux.taux, 6) then
    insert into public.taux_change (devise, taux) values (fixer_taux.devise, fixer_taux.taux);
  end if;
end $$;
grant execute on function public.fixer_taux(text, numeric) to authenticated;

create function public.choisir_devise_reference(devise text) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  ancienne text;
begin
  perform prive.exiger_administrateur();
  select r.devise_reference into ancienne from public.reglage r for update;
  if ancienne is distinct from choisir_devise_reference.devise then
    update public.reglage set devise_reference = choisir_devise_reference.devise where seul;
    insert into public.historique (auteur, action, avant)
      values (auth.uid(), 'devise de référence changée', jsonb_build_object('devise_reference', ancienne));
  end if;
end $$;
grant execute on function public.choisir_devise_reference(text) to authenticated;

-- Null si un taux manque : jamais de montant inventé.
create function prive.convertir(montant numeric, de text, vers text) returns numeric
  language sql stable set search_path = '' as $$
  select case when de = vers then montant else
    round(montant * prive.taux_actuel(vers) / prive.taux_actuel(de),
      (select d.decimales from public.devise d where d.code = vers)) end $$;

-- Le prix en vigueur dans la devise de référence et dans celle de chaque point de vente (F12, F43).
create function public.prix_convertis(modele uuid) returns table (devise text, montant numeric)
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform prive.exiger_administrateur();
  return query
    select u.code, prive.convertir(a.montant, a.devise, u.code)
    from public.prix_actuel a
    cross join (select v.devise as code from public.point_de_vente v
      union select r.devise_reference from public.reglage r) u
    where a.modele = prix_convertis.modele and u.code <> a.devise
    order by u.code;
end $$;
grant execute on function public.prix_convertis(uuid) to authenticated;

create view public.taux_en_vigueur with (security_invoker = true) as
  select distinct on (devise) devise, taux, debut
  from public.taux_change order by devise, debut desc;
grant select on public.taux_en_vigueur to authenticated;
