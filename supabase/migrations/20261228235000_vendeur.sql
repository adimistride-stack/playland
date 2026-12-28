alter table public.profil
  add column point_de_vente uuid references public.point_de_vente,
  add column mot_de_passe_provisoire boolean not null default false,
  add constraint profil_nom_longueur check (length(nom) <= 80);

-- F47 : rien ne s'y modifie ni ne s'y supprime. Seules les fonctions de la base y écrivent.
create table public.historique (
  id bigint generated always as identity primary key,
  fait_le timestamptz not null default now(),
  auteur uuid not null references public.profil,
  action text not null,
  cible uuid not null
);
alter table public.historique enable row level security;
grant select on public.historique to authenticated;
create policy historique_lecture on public.historique
  for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- Un mot de passe provisoire n'ouvre rien d'autre que son propre changement.
create or replace function prive.role_courant() returns public.role_compte
  language sql stable security definer set search_path = '' as
  'select role from public.profil where id = auth.uid() and actif and not mot_de_passe_provisoire';

create function prive.point_de_vente_courant() returns uuid
  language sql stable security definer set search_path = '' as
  'select point_de_vente from public.profil where id = auth.uid() and prive.role_courant() is not null';
grant execute on function prive.point_de_vente_courant() to authenticated;

drop policy point_de_vente_lecture on public.point_de_vente;
create policy point_de_vente_lecture on public.point_de_vente
  for select to authenticated
  using ((select prive.role_courant()) = 'administrateur'
    or id = (select prive.point_de_vente_courant()));

create function prive.exiger_administrateur() returns void
  language plpgsql stable set search_path = '' as $$
begin
  if prive.role_courant() is distinct from 'administrateur' then
    raise insufficient_privilege using message = 'Réservé à l''administrateur.';
  end if;
end $$;

-- Un administrateur ne se désactive pas et ne se réinitialise pas par ces fonctions.
create function prive.exiger_vendeur(compte uuid) returns void
  language plpgsql stable set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  if not exists (select from public.profil p where p.id = compte and p.role = 'vendeur') then
    raise no_data_found using message = 'Vendeur inconnu.';
  end if;
end $$;

create function public.lister_vendeurs()
  returns table (id uuid, nom text, actif boolean, mot_de_passe_provisoire boolean,
    telephone text, email text, point_de_vente text)
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return query
    select p.id, p.nom, p.actif, p.mot_de_passe_provisoire, u.phone::text, u.email::text, v.nom
    from public.profil p
    join auth.users u on u.id = p.id
    left join public.point_de_vente v on v.id = p.point_de_vente
    where p.role = 'vendeur'
    order by p.actif desc, lower(p.nom), p.id;
end $$;

-- Le compte vient d'être créé par le site auprès du service auth, seul à savoir le faire.
create function public.creer_vendeur(compte uuid, nom text, point_de_vente uuid) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  if point_de_vente is null then
    raise not_null_violation using message = 'Un vendeur est rattaché à un point de vente.';
  end if;
  insert into public.profil (id, role, nom, point_de_vente, mot_de_passe_provisoire)
    values (compte, 'vendeur', btrim(creer_vendeur.nom), creer_vendeur.point_de_vente, true);
  insert into public.historique (auteur, action, cible)
    values (auth.uid(), 'vendeur créé', compte);
end $$;

-- banned_until est lu par le service auth : ni connexion ni renouvellement de session.
create function public.activer_vendeur(compte uuid, actif boolean) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_vendeur(compte);
  update public.profil p set actif = activer_vendeur.actif
    where p.id = compte and p.actif <> activer_vendeur.actif;
  if not found then return; end if;
  update auth.users u
    set banned_until = case when activer_vendeur.actif then null else now() + interval '100 years' end
    where u.id = compte;
  if not activer_vendeur.actif then
    delete from auth.sessions s where s.user_id = compte;
  end if;
  insert into public.historique (auteur, action, cible) values
    (auth.uid(), case when activer_vendeur.actif then 'vendeur réactivé' else 'vendeur désactivé' end, compte);
end $$;

-- À appeler après le changement du mot de passe auprès du service auth, qui ferme les sessions.
create function public.imposer_changement_mot_de_passe(compte uuid) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_vendeur(compte);
  update public.profil p set mot_de_passe_provisoire = true where p.id = compte;
  insert into public.historique (auteur, action, cible)
    values (auth.uid(), 'mot de passe réinitialisé', compte);
end $$;

grant execute on function public.lister_vendeurs(), public.creer_vendeur(uuid, text, uuid),
  public.activer_vendeur(uuid, boolean), public.imposer_changement_mot_de_passe(uuid) to authenticated;

-- Seul un vrai changement de mot de passe lève l'obligation, jamais une déclaration du téléphone.
create function prive.mot_de_passe_change() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  update public.profil set mot_de_passe_provisoire = false
    where id = new.id and mot_de_passe_provisoire;
  return null;
end $$;
create trigger mot_de_passe_change after update on auth.users
  for each row when (old.encrypted_password is distinct from new.encrypted_password)
  execute function prive.mot_de_passe_change();
