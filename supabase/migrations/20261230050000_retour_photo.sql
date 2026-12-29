-- Planche 09 : le commentaire et la photo d'un retour. Planche 08 : le numéro d'un inventaire est
-- connu pendant le comptage. Des déclencheurs lisent l'opération du téléphone, qui porte ces champs.
alter table public.retour
  add column if not exists commentaire text not null default '',
  add column if not exists photo boolean not null default false;

create function prive.completer_retour() returns trigger language plpgsql set search_path = '' as $$
begin
  select left(btrim(coalesce(o.contenu ->> 'commentaire', '')), 500),
      coalesce(o.contenu ->> 'photo' = 'true', false)
    into new.commentaire, new.photo
    from public.operation o where o.id = new.id;
  return new;
end $$;
create trigger completer before insert on public.retour
  for each row execute function prive.completer_retour();

-- La photo porte l'identifiant de son retour.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('retours', 'retours', false, 1048576, '{image/jpeg}');
create policy retours_lecture on storage.objects for select to authenticated
  using (bucket_id = 'retours' and (select prive.role_courant()) = 'administrateur');
create policy retours_depot on storage.objects for insert to authenticated
  with check (bucket_id = 'retours' and (select prive.role_courant()) = 'vendeur');

create function public.reserver_numero_inventaire() returns integer
  language plpgsql security definer set search_path = '' as $$
begin
  if prive.role_courant() is distinct from 'vendeur' then
    raise insufficient_privilege using message = 'Réservé aux vendeurs.';
  end if;
  return nextval('prive.numero_inventaire');
end $$;
grant execute on function public.reserver_numero_inventaire() to authenticated;

-- Le numéro réservé est repris s'il a bien été donné et reste libre ; sinon le suivant.
alter table public.inventaire alter column numero drop default;
create function prive.numeroter_inventaire() returns trigger language plpgsql set search_path = '' as $$
declare
  reserve integer;
begin
  select case when o.contenu ->> 'numero' ~ '^[1-9][0-9]{0,8}$' then (o.contenu ->> 'numero')::integer end
    into reserve from public.operation o where o.id = new.id;
  if reserve > (select s.last_value from prive.numero_inventaire s)
    or exists (select from public.inventaire i where i.numero = reserve) then
    reserve := null;
  end if;
  new.numero := coalesce(reserve, new.numero, nextval('prive.numero_inventaire'));
  return new;
end $$;
create trigger numeroter before insert on public.inventaire
  for each row execute function prive.numeroter_inventaire();
