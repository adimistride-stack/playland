create type public.type_suivi as enum ('unite', 'quantite');
comment on type public.type_suivi is 'unite : chaque téléphone est suivi ; quantite : seul le nombre compte.';

create table public.categorie (
  id uuid primary key default gen_random_uuid(),
  nom text not null check (btrim(nom) <> '' and length(nom) <= 80),
  parent uuid references public.categorie,
  cree_le timestamptz not null default now()
);
create unique index categorie_nom_unique on public.categorie (parent, lower(btrim(nom))) nulls not distinct;

create table public.modele (
  id uuid primary key default gen_random_uuid(),
  marque text not null check (btrim(marque) <> '' and length(marque) <= 80),
  nom text not null check (btrim(nom) <> '' and length(nom) <= 120),
  categorie uuid not null references public.categorie,
  suivi public.type_suivi not null,
  description text not null default '' check (length(description) <= 500),
  photo uuid,
  cree_le timestamptz not null default now()
);
comment on column public.modele.photo is 'Nom du fichier dans le dépôt de photos « modeles ».';
create unique index modele_nom_unique on public.modele (lower(btrim(marque)), lower(btrim(nom)));
create index modele_categorie on public.modele (categorie);

create table public.code_barres (
  code text primary key check (code ~ '^[A-Za-z0-9._/+-]{4,48}$'),
  modele uuid not null references public.modele
);
create index code_barres_modele on public.code_barres (modele);

alter table public.categorie enable row level security;
alter table public.modele enable row level security;
alter table public.code_barres enable row level security;
grant select, insert (nom, parent) on public.categorie to authenticated;
grant select on public.modele, public.code_barres to authenticated;

create policy categorie_lecture on public.categorie for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy categorie_creation on public.categorie for insert to authenticated
  with check ((select prive.role_courant()) = 'administrateur');
create policy modele_lecture on public.modele for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy code_barres_lecture on public.code_barres for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

create function prive.deux_niveaux() returns trigger
  language plpgsql set search_path = '' as $$
begin
  if exists (select from public.categorie c where c.id = new.parent and c.parent is not null) then
    raise check_violation using message = 'Une sous-catégorie ne contient pas d''autre catégorie.';
  end if;
  return new;
end $$;
create trigger deux_niveaux before insert or update on public.categorie
  for each row when (new.parent is not null) execute function prive.deux_niveaux();

-- F47 : ce qui change reste visible, avec les valeurs d'avant.
alter table public.historique add column avant jsonb;
create function prive.journaliser() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  -- Sans compte connecté, l'écriture vient d'une migration ou d'un script du serveur.
  if auth.uid() is not null then
    insert into public.historique (auteur, action, cible, avant)
      values (auth.uid(), tg_argv[0], new.id, case when tg_op = 'UPDATE' then to_jsonb(old) end);
  end if;
  return null;
end $$;
create trigger journal after insert on public.point_de_vente
  for each row execute function prive.journaliser('point de vente créé');
create trigger journal after insert on public.categorie
  for each row execute function prive.journaliser('catégorie créée');
create trigger journal_creation after insert on public.modele
  for each row execute function prive.journaliser('modèle créé');
create trigger journal_modification after update on public.modele
  for each row execute function prive.journaliser('modèle modifié');

-- Le modèle et ses codes-barres ensemble, ou rien. Sans identifiant, le modèle est créé ; sans
-- photo, celle d'avant reste.
create function public.enregistrer_modele(modele uuid, marque text, nom text, categorie uuid,
    suivi public.type_suivi, description text, photo uuid, codes text[]) returns uuid
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  cle uuid := enregistrer_modele.modele;
begin
  perform prive.exiger_administrateur();
  if cle is null then
    insert into public.modele (marque, nom, categorie, suivi, description, photo)
      values (btrim(enregistrer_modele.marque), btrim(enregistrer_modele.nom), enregistrer_modele.categorie,
        enregistrer_modele.suivi, btrim(enregistrer_modele.description), enregistrer_modele.photo)
      returning id into cle;
  else
    update public.modele m set
      marque = btrim(enregistrer_modele.marque), nom = btrim(enregistrer_modele.nom),
      categorie = enregistrer_modele.categorie, suivi = enregistrer_modele.suivi,
      description = btrim(enregistrer_modele.description), photo = coalesce(enregistrer_modele.photo, m.photo)
      where m.id = cle;
    if not found then
      raise no_data_found using message = 'Modèle inconnu.';
    end if;
  end if;
  delete from public.code_barres c where c.modele = cle and c.code <> all (codes);
  insert into public.code_barres (code, modele)
    select distinct n.code, cle from unnest(codes) as n (code)
    where not exists (select from public.code_barres c where c.code = n.code and c.modele = cle);
  return cle;
end $$;
grant execute on function public.enregistrer_modele(uuid, text, text, uuid, public.type_suivi, text, uuid, text[])
  to authenticated;

-- Photos réduites par le site avant l'envoi, toujours en JPEG.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('modeles', 'modeles', false, 1048576, '{image/jpeg}');
create policy modeles_lecture on storage.objects for select to authenticated
  using (bucket_id = 'modeles' and (select prive.role_courant()) = 'administrateur');
create policy modeles_depot on storage.objects for insert to authenticated
  with check (bucket_id = 'modeles' and (select prive.role_courant()) = 'administrateur');
create policy modeles_menage on storage.objects for delete to authenticated
  using (bucket_id = 'modeles' and (select prive.role_courant()) = 'administrateur'
    and not exists (select from public.modele m where m.photo::text = name));
