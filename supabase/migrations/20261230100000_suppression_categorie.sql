-- Une catégorie vide se supprime ; si des articles retirés la citent encore, elle est retirée.

alter table public.categorie add column retire_le timestamptz;

drop index public.categorie_nom_unique;
create unique index categorie_nom_unique on public.categorie (parent, lower(btrim(nom))) nulls not distinct
  where retire_le is null;

create function public.supprimer_categorie(rayon uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  ancien public.categorie;
  issue text := 'supprime';
begin
  perform prive.exiger_administrateur();
  select * into ancien from public.categorie c where c.id = rayon and c.retire_le is null for update;
  if not found then
    raise exception 'catégorie introuvable' using errcode = 'P0002';
  end if;
  if exists (select from public.modele m where m.categorie = rayon and m.retire_le is null)
    or exists (select from public.categorie c where c.parent = rayon and c.retire_le is null)
  then
    return 'contenu';
  end if;
  begin
    delete from public.categorie c where c.id = rayon;
  exception when foreign_key_violation then
    update public.categorie c set retire_le = now() where c.id = rayon;
    issue := 'retire';
  end;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'catégorie supprimée', rayon, to_jsonb(ancien));
  return issue;
end $$;

revoke all on function public.supprimer_categorie(uuid) from public, anon;
grant execute on function public.supprimer_categorie(uuid) to authenticated;
