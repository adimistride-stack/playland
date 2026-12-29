-- Téléphones d'occasion : chacun a sa batterie, son état et une remarque.
create table public.fiche_telephone (
  code text primary key references public.unite (code),
  batterie smallint check (batterie between 0 and 100),
  etat text check (length(etat) <= 80),
  -- Peut parler de prix ou de personnes : jamais envoyée au vendeur.
  remarque text check (length(remarque) <= 500)
);
alter table public.fiche_telephone enable row level security;
grant select, insert, update on public.fiche_telephone to authenticated;
create policy fiche_administrateur on public.fiche_telephone for all to authenticated
  using ((select prive.role_courant()) = 'administrateur')
  with check ((select prive.role_courant()) = 'administrateur');

-- Le stock du vendeur, avec la batterie et l'état de ses téléphones : {code: « Batterie 76 %, BG »}.
alter function prive.stock(uuid) rename to stock_sans_fiche;
create function prive.stock(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select case when s.donnees is null then null else jsonb_set(s.donnees, '{modeles}', (
    select coalesce(jsonb_agg(m.modele || coalesce((
        select jsonb_build_object('fiches', jsonb_object_agg(f.code, concat_ws(', ', 'Batterie ' || f.batterie || ' %', f.etat)))
        from jsonb_array_elements(m.modele -> 'telephones') t
          join public.fiche_telephone f on f.code = t ->> 'code'
        where f.batterie is not null or f.etat is not null
        having count(*) > 0), '{}') order by m.rang), '[]')
    from jsonb_array_elements(s.donnees -> 'modeles') with ordinality m (modele, rang))) end
  from (select prive.stock_sans_fiche(point) as donnees) s $$;
