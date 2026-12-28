create type public.statut_unite as enum ('en_transit', 'en_stock', 'vendu', 'retourne', 'defectueux', 'perdu');

-- Des étiquettes préparées ensemble : pour un envoi, ou à l'avance quand l'envoi est vide.
create table public.planche (
  id uuid primary key default gen_random_uuid(),
  envoi uuid references public.envoi,
  cree_le timestamptz not null default now(),
  auteur uuid not null default auth.uid() references public.profil
);
create index planche_envoi on public.planche (envoi);

create table public.etiquette (
  code text primary key check (code ~ '^PL[0-9A-HJKMNP-TV-Z]{8}$'),
  planche uuid not null references public.planche,
  modele uuid references public.modele
);
comment on column public.etiquette.modele is 'Vide pour une étiquette préparée à l''avance.';
create index etiquette_planche on public.etiquette (planche);

-- F29 : un téléphone précis, créé au premier scan de son étiquette.
create table public.unite (
  id uuid primary key default gen_random_uuid(),
  code text not null unique references public.etiquette,
  modele uuid not null references public.modele,
  envoi uuid not null references public.envoi,
  statut public.statut_unite not null default 'en_transit',
  statut_le timestamptz not null default now()
);
comment on column public.unite.envoi is 'Son arrivage, dont il garde le coût.';
create index unite_envoi on public.unite (envoi, modele);

alter table public.planche enable row level security;
alter table public.etiquette enable row level security;
alter table public.unite enable row level security;
grant select on public.planche, public.etiquette, public.unite to authenticated;
create policy planche_lecture on public.planche for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy etiquette_lecture on public.etiquette for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy unite_lecture on public.unite for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- Une étiquette préparée à l'avance prend le modèle du téléphone qui la porte.
create view public.etiquette_imprimable with (security_invoker = true) as
  select e.code, e.planche, p.envoi, m.marque, m.nom
  from public.etiquette e
  join public.planche p on p.id = e.planche
  left join public.unite u on u.code = e.code
  left join public.modele m on m.id = coalesce(u.modele, e.modele);
grant select on public.etiquette_imprimable to authenticated;

-- Huit caractères au hasard, sans I, L, O ni U qui se confondent à la lecture.
create function prive.code_aleatoire(prefixe text) returns text
  language sql volatile set search_path = '' as $$
  select prefixe || string_agg(substr('0123456789ABCDEFGHJKMNPQRSTVWXYZ', get_byte(a.octets, i) % 32 + 1, 1), '')
  from (select uuid_send(gen_random_uuid()) as octets) a
  cross join unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) as i $$;

create function prive.ajouter_etiquettes(planche uuid, modele uuid, quantite integer) returns void
  language plpgsql set search_path = '' as $$
declare
  reste integer := quantite;
begin
  while reste > 0 loop
    insert into public.etiquette (code, planche, modele)
      values (prive.code_aleatoire('PL'), ajouter_etiquettes.planche, ajouter_etiquettes.modele)
      on conflict do nothing;
    if found then reste := reste - 1; end if;
  end loop;
end $$;

-- Complète les étiquettes d'un envoi : une par téléphone attendu, celles déjà faites restent.
create function public.preparer_etiquettes(envoi uuid) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  manque record;
  nouvelle uuid;
begin
  perform prive.exiger_preparation(preparer_etiquettes.envoi);
  for manque in
    select l.modele, l.quantite - (
        select count(*) from public.etiquette e join public.planche p on p.id = e.planche
        where p.envoi = l.envoi and e.modele = l.modele)::integer - (
        -- Un téléphone scanné avec une étiquette préparée à l'avance n'en attend pas une autre.
        select count(*) from public.unite u join public.etiquette e on e.code = u.code
        where u.envoi = l.envoi and u.modele = l.modele and e.modele is null)::integer as quantite
    from public.ligne_envoi l join public.modele m on m.id = l.modele
    where l.envoi = preparer_etiquettes.envoi and m.suivi = 'unite'
  loop
    continue when manque.quantite <= 0;
    if nouvelle is null then
      insert into public.planche (envoi) values (preparer_etiquettes.envoi) returning id into nouvelle;
      insert into public.historique (auteur, action, cible) values (auth.uid(), 'étiquettes préparées', nouvelle);
    end if;
    perform prive.ajouter_etiquettes(nouvelle, manque.modele, manque.quantite);
  end loop;
end $$;

create function public.preparer_etiquettes_libres(quantite integer) returns uuid
  language plpgsql security definer set search_path = '' as $$
declare
  nouvelle uuid;
begin
  perform prive.exiger_administrateur();
  if quantite is null or quantite not between 1 and 500 then
    raise check_violation using message = 'De 1 à 500 étiquettes à la fois.';
  end if;
  insert into public.planche default values returning id into nouvelle;
  perform prive.ajouter_etiquettes(nouvelle, null, quantite);
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'étiquettes préparées', nouvelle);
  return nouvelle;
end $$;

-- Un accessoire porte le code de son modèle : celui de la boîte, ou un code interne s'il n'en a pas.
create function public.code_accessoire(modele uuid) returns text
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  code text;
begin
  perform prive.exiger_administrateur();
  perform from public.modele m where m.id = code_accessoire.modele and m.suivi = 'quantite' for update;
  if not found then
    raise no_data_found using message = 'Accessoire inconnu.';
  end if;
  select min(c.code) into code from public.code_barres c where c.modele = code_accessoire.modele;
  if code is null then
    code := prive.code_aleatoire('PA');
    insert into public.code_barres (code, modele) values (code, code_accessoire.modele);
    insert into public.historique (auteur, action, cible)
      values (auth.uid(), 'code interne attribué', code_accessoire.modele);
  end if;
  return code;
end $$;

-- F15, F17 : rend le modèle du téléphone et s'il était déjà scanné. Scanner deux fois la même
-- étiquette ne compte qu'une fois. `modele` ne sert qu'aux étiquettes préparées à l'avance.
create function public.scanner_depart(envoi uuid, code text, modele uuid default null)
  returns table (modele_scanne uuid, deja boolean)
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  lu text := upper(btrim(scanner_depart.code));
  etiquette record;
  porteur record;
  choisi uuid;
  attendus integer;
  cle uuid;
begin
  perform prive.exiger_preparation(scanner_depart.envoi);
  select e.code, e.modele, p.envoi, v.reference into etiquette
    from public.etiquette e join public.planche p on p.id = e.planche left join public.envoi v on v.id = p.envoi
    where e.code = lu for update of e;
  if not found then
    if exists (select from public.code_barres c where upper(c.code) = lu) then
      raise exception 'Ce code est celui d''un modèle. Scannez l''étiquette Playland du téléphone.';
    end if;
    raise exception 'Étiquette inconnue : %.', left(lu, 48);
  end if;
  select u.modele, u.envoi, v.reference into porteur
    from public.unite u join public.envoi v on v.id = u.envoi where u.code = lu;
  if found then
    if porteur.envoi <> scanner_depart.envoi then
      raise exception 'L''étiquette % est déjà celle d''un téléphone de l''envoi %.', lu, porteur.reference;
    end if;
    return query select porteur.modele, true;
    return;
  end if;
  if etiquette.envoi <> scanner_depart.envoi then
    raise exception 'L''étiquette % est préparée pour l''envoi %.', lu, etiquette.reference;
  end if;
  choisi := coalesce(etiquette.modele, scanner_depart.modele);
  if choisi is null then
    raise exception 'L''étiquette % est préparée à l''avance. Choisissez le modèle du téléphone, puis scannez-la.', lu;
  end if;
  select l.quantite into attendus from public.ligne_envoi l join public.modele m on m.id = l.modele
    where l.envoi = scanner_depart.envoi and l.modele = choisi and m.suivi = 'unite';
  if not found then
    raise exception 'Le modèle de l''étiquette % ne figure pas dans cet envoi.', lu;
  end if;
  if (select count(*) from public.unite u where u.envoi = scanner_depart.envoi and u.modele = choisi) >= attendus then
    raise exception 'Tous les téléphones attendus de ce modèle sont déjà scannés (%).', attendus;
  end if;
  insert into public.unite (code, modele, envoi) values (lu, choisi, scanner_depart.envoi) returning id into cle;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'téléphone scanné au départ', cle);
  return query select choisi, false;
end $$;

-- Un téléphone scanné par erreur sort de l'envoi avant le départ ; l'historique en garde la trace
-- et son étiquette peut resservir.
create function public.retirer_du_depart(envoi uuid, code text) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  retiree public.unite;
begin
  perform prive.exiger_preparation(retirer_du_depart.envoi);
  delete from public.unite u where u.envoi = retirer_du_depart.envoi and u.code = retirer_du_depart.code
    returning * into retiree;
  if found then
    insert into public.historique (auteur, action, cible, avant)
      values (auth.uid(), 'téléphone retiré du départ', retiree.id, to_jsonb(retiree));
  end if;
end $$;

grant execute on function public.preparer_etiquettes(uuid), public.preparer_etiquettes_libres(integer),
  public.code_accessoire(uuid), public.scanner_depart(uuid, text, uuid), public.retirer_du_depart(uuid, text)
  to authenticated;

-- Un envoi modifié garde la place de ses téléphones déjà scannés.
create function prive.scannes_gardes() returns trigger
  language plpgsql security definer set search_path = '' as $$
declare
  scannes integer;
begin
  select count(*) into scannes from public.unite u where u.envoi = old.envoi and u.modele = old.modele;
  if scannes > (case when tg_op = 'DELETE' then 0 else new.quantite end) then
    raise exception 'Des téléphones de ce modèle sont déjà scannés (%) : retirez-les d''abord du départ.', scannes;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
create trigger scannes_gardes before update or delete on public.ligne_envoi
  for each row execute function prive.scannes_gardes();
