-- F19 : la clôture, puis ce que l'administrateur décide des manquants.
alter table public.envoi add column recu_le timestamptz,
  add constraint envoi_recu check ((statut = 'recu') = (recu_le is not null));
alter table public.unite add column recue_le timestamptz;
comment on column public.unite.recue_le is
  'Vide tant que le téléphone n''est pas arrivé. Un manquant déclaré perdu garde ce champ vide.';
update public.unite set recue_le = statut_le where statut = 'en_stock';

create or replace function prive.exiger_attendu(envoi uuid, point uuid) returns void
  language plpgsql set search_path = '' as $$
declare
  statut public.statut_envoi;
begin
  select e.statut into statut from public.envoi e
    where e.id = exiger_attendu.envoi and e.point_de_vente = point for update;
  if statut = 'recu' then
    raise exception 'La réception de cet envoi est clôturée. Demandez à votre administrateur de la rouvrir.';
  elsif statut is distinct from 'attendu' then
    raise exception 'Cet envoi n''est pas attendu dans votre point de vente.';
  end if;
end $$;

-- Le rapport tel qu'il était à la clôture, gardé dans l'historique.
create function prive.rapport_ecarts(envoi uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'lignes', (select jsonb_agg(jsonb_build_object('modele', l.modele, 'attendue', l.quantite,
        'recue', case when m.suivi = 'quantite' then l.recue else
          (select count(*) from public.unite u
            where u.envoi = l.envoi and u.modele = l.modele and u.recue_le is not null) end) order by l.modele)
      from public.ligne_envoi l join public.modele m on m.id = l.modele where l.envoi = rapport_ecarts.envoi),
    'manquants', (select coalesce(jsonb_agg(u.code order by u.code), '[]')
      from public.unite u where u.envoi = rapport_ecarts.envoi and u.recue_le is null)) $$;

-- Deux vendeurs peuvent clôturer pendant la même coupure : la seconde clôture ne change rien.
create function prive.cloturer_reception(envoi uuid, point uuid) returns void
  language plpgsql set search_path = '' as $$
begin
  perform from public.envoi e
    where e.id = cloturer_reception.envoi and e.point_de_vente = point and e.statut = 'recu' for update;
  if found then return; end if;
  perform prive.exiger_attendu(cloturer_reception.envoi, point);
  update public.envoi e set statut = 'recu', recu_le = now() where e.id = cloturer_reception.envoi;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'réception clôturée', cloturer_reception.envoi, prive.rapport_ecarts(cloturer_reception.envoi));
end $$;

create function prive.exiger_cloture(envoi uuid) returns void
  language plpgsql set search_path = '' as $$
begin
  if prive.verrouiller_envoi(envoi) <> 'recu' then
    raise exception 'La réception de cet envoi n''est pas clôturée.';
  end if;
end $$;

-- Un carton arrivé en retard : le vendeur reprend ses scans.
create function public.rouvrir_reception(envoi uuid) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_cloture(rouvrir_reception.envoi);
  update public.envoi e set statut = 'attendu', recu_le = null where e.id = rouvrir_reception.envoi;
  insert into public.historique (auteur, action, cible)
    values (auth.uid(), 'réception rouverte', rouvrir_reception.envoi);
end $$;

-- `perdu` à faux défait une déclaration : le téléphone redevient en transit.
create function public.declarer_manquant(envoi uuid, code text, perdu boolean) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  manquant public.unite;
begin
  perform prive.exiger_cloture(declarer_manquant.envoi);
  select * into manquant from public.unite u
    where u.envoi = declarer_manquant.envoi and u.code = declarer_manquant.code and u.recue_le is null;
  if not found then
    raise exception 'Le téléphone % ne manque pas dans cet envoi.', left(declarer_manquant.code, 48);
  end if;
  if (manquant.statut = 'perdu') = declarer_manquant.perdu then return; end if;
  update public.unite u set statut = (case when declarer_manquant.perdu then 'perdu' else 'en_transit' end)::public.statut_unite,
    statut_le = now() where u.id = manquant.id;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), case when declarer_manquant.perdu then 'téléphone déclaré perdu' else 'perte annulée' end,
      manquant.id, to_jsonb(manquant));
end $$;
grant execute on function public.rouvrir_reception(uuid), public.declarer_manquant(uuid, text, boolean) to authenticated;

-- Un téléphone déclaré perdu puis scanné dans une réception rouverte est retrouvé.
create or replace function prive.recevoir_telephone(envoi uuid, code text, modele uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
declare
  etiquette record;
  porteur public.unite;
  choisi uuid;
begin
  select e.modele, p.envoi into etiquette from public.etiquette e join public.planche p on p.id = e.planche
    where e.code = recevoir_telephone.code for update of e;
  if not found then
    raise exception 'Étiquette inconnue : %.', left(recevoir_telephone.code, 48);
  end if;
  select * into porteur from public.unite u where u.code = recevoir_telephone.code;
  if found then
    if porteur.envoi <> recevoir_telephone.envoi then
      raise exception 'Le téléphone % appartient à un autre envoi.', recevoir_telephone.code;
    end if;
    if porteur.recue_le is not null then
      raise exception 'Le téléphone % est déjà réceptionné.', recevoir_telephone.code;
    end if;
    update public.unite u set statut = 'en_stock', statut_le = now(), recue_le = now() where u.id = porteur.id;
  else
    if etiquette.envoi <> recevoir_telephone.envoi then
      raise exception 'L''étiquette % est préparée pour un autre envoi.', recevoir_telephone.code;
    end if;
    choisi := coalesce(etiquette.modele, recevoir_telephone.modele);
    if not exists (select from public.ligne_envoi l join public.modele m on m.id = l.modele
        where l.envoi = recevoir_telephone.envoi and l.modele = choisi and m.suivi = 'unite') then
      raise exception 'Le modèle du téléphone % ne figure pas dans cet envoi.', recevoir_telephone.code;
    end if;
    insert into public.unite (code, modele, envoi, statut, au_depart, recue_le)
      values (recevoir_telephone.code, choisi, recevoir_telephone.envoi, 'en_stock', false, now())
      returning * into porteur;
  end if;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'téléphone reçu', porteur.id);
end $$;

create or replace function prive.annuler_reception(envoi uuid, code text) returns void
  language plpgsql set search_path = '' as $$
declare
  recue public.unite;
begin
  select * into recue from public.unite u
    where u.envoi = annuler_reception.envoi and u.code = annuler_reception.code and u.statut = 'en_stock';
  if not found then
    raise exception 'Le téléphone % n''est pas en stock dans cet envoi.', left(annuler_reception.code, 48);
  end if;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'réception annulée', recue.id, to_jsonb(recue));
  if recue.au_depart then
    update public.unite u set statut = 'en_transit', statut_le = now(), recue_le = null where u.id = recue.id;
  else
    delete from public.unite u where u.id = recue.id;
  end if;
end $$;

-- F18 : un code que l'envoi ne connaît pas, signalé avec une photo du même identifiant.
create table public.signalement (
  id uuid primary key references public.operation,
  envoi uuid not null references public.envoi,
  code text not null check (length(code) between 1 and 200),
  commentaire text not null default '' check (length(commentaire) <= 500),
  auteur uuid not null references public.profil,
  cree_le timestamptz not null default now(),
  modele uuid references public.modele,
  traite_le timestamptz,
  check (modele is null or traite_le is not null),
  unique (envoi, code)
);
comment on column public.signalement.modele is 'Le modèle reconnu. Vide une fois traité : classé sans suite.';
create index signalement_modele on public.signalement (modele);
create index signalement_auteur on public.signalement (auteur);

alter table public.signalement enable row level security;
grant select on public.signalement to authenticated;
create policy signalement_lecture on public.signalement for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('signalements', 'signalements', false, 1048576, '{image/jpeg}');
create policy signalements_lecture on storage.objects for select to authenticated
  using (bucket_id = 'signalements' and (select prive.role_courant()) = 'administrateur');
create policy signalements_depot on storage.objects for insert to authenticated
  with check (bucket_id = 'signalements' and (select prive.role_courant()) = 'vendeur'
    and name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

create function prive.signaler_produit(operation uuid, envoi uuid, code text, commentaire text) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
begin
  insert into public.signalement (id, envoi, code, commentaire, auteur)
    values (signaler_produit.operation, signaler_produit.envoi, signaler_produit.code,
      btrim(coalesce(signaler_produit.commentaire, '')), auth.uid())
    on conflict (envoi, code) do nothing;
  if found then
    insert into public.historique (auteur, action, cible) values (auth.uid(), 'produit inconnu signalé', operation);
  end if;
end $$;

-- Rattache le code au modèle reconnu et, s'il manquait dans l'envoi, l'y ajoute avec son coût.
-- Sans modèle, le signalement est classé sans suite.
create function public.traiter_signalement(signalement uuid, modele uuid, quantite integer, prix numeric, devise text)
  returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  signale public.signalement;
  avant jsonb;
  proprietaire uuid;
begin
  perform prive.exiger_administrateur();
  select * into signale from public.signalement s where s.id = traiter_signalement.signalement for update;
  if signale.traite_le is not null or signale.id is null then
    raise exception 'Ce signalement est déjà traité.';
  end if;
  if traiter_signalement.modele is not null then
    perform prive.verrouiller_envoi(signale.envoi);
    select c.modele into proprietaire from public.code_barres c where upper(c.code) = signale.code;
    if proprietaire <> traiter_signalement.modele then
      raise exception 'Le code % est déjà celui d''un autre modèle.', signale.code;
    end if;
    -- Un code illisible comme code-barres ne se rattache pas : le vendeur choisira dans la liste.
    if proprietaire is null and signale.code ~ '^[A-Za-z0-9._/+-]{4,48}$' then
      insert into public.code_barres (code, modele) values (signale.code, traiter_signalement.modele);
    end if;
    if not exists (select from public.ligne_envoi l
        where l.envoi = signale.envoi and l.modele = traiter_signalement.modele) then
      if quantite is null or prix is null or devise is null then
        raise exception 'Ce modèle ne figure pas dans l''envoi : donnez la quantité envoyée et le prix d''achat.';
      end if;
      if prix <> round(prix, (select d.decimales from public.devise d where d.code = traiter_signalement.devise)) then
        raise check_violation using message = 'Trop de décimales pour cette devise.';
      end if;
      avant := prive.fiche_envoi(signale.envoi);
      with ajoutee as (
        insert into public.ligne_envoi (envoi, modele, quantite)
          values (signale.envoi, traiter_signalement.modele, traiter_signalement.quantite) returning id)
      insert into public.cout_ligne (ligne, prix_achat, devise)
        select a.id, traiter_signalement.prix, traiter_signalement.devise from ajoutee a;
      perform prive.figer_taux(signale.envoi);
      insert into public.historique (auteur, action, cible, avant)
        values (auth.uid(), 'modèle ajouté à l''envoi', signale.envoi, avant);
    end if;
  end if;
  update public.signalement s set modele = traiter_signalement.modele, traite_le = now() where s.id = signale.id;
  insert into public.historique (auteur, action, cible)
    values (auth.uid(), 'signalement traité', signale.id);
end $$;
grant execute on function public.traiter_signalement(uuid, uuid, integer, numeric, text) to authenticated;

create or replace function prive.receptions(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', e.id, 'reference', e.reference, 'date_envoi', e.date_envoi,
    'lignes', (
      select jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'par_unite', m.suivi = 'unite', 'attendue', l.quantite, 'recue', l.recue,
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id))
        order by lower(m.marque || ' ' || m.nom), m.id)
      from public.ligne_envoi l join public.modele m on m.id = l.modele where l.envoi = e.id),
    'telephones', (
      select coalesce(jsonb_agg(t.telephone), '[]') from (
        select jsonb_build_object('code', u.code, 'modele', u.modele, 'recu', u.recue_le is not null,
          'suivi', true, 'libre', not u.au_depart and x.modele is null,
          'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
        from public.unite u join public.etiquette x on x.code = u.code where u.envoi = e.id
        union all
        select jsonb_build_object('code', x.code, 'modele', x.modele, 'recu', false, 'suivi', false, 'libre', false,
          'imeis', '[]'::jsonb)
        from public.planche p join public.etiquette x on x.planche = p.id
        where p.envoi = e.id and not exists (select from public.unite u where u.code = x.code)
      ) as t (telephone)),
    'signalements', (
      select coalesce(jsonb_agg(jsonb_build_object('code', s.code, 'traite', s.traite_le is not null,
        'nom', (select m.marque || ' ' || m.nom from public.modele m where m.id = s.modele)) order by s.cree_le, s.code), '[]')
      from public.signalement s where s.envoi = e.id)
    ) order by e.date_envoi, e.reference), '[]')
  from public.envoi e where e.point_de_vente = point and e.statut = 'attendu' $$;
