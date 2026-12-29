-- F43, F44, F45 : ce que chaque vendeur a encaissé, ce qu'il déclare avoir remis, ce qu'il doit.
-- Le versement porte l'identifiant de l'opération du téléphone, donc ne compte qu'une fois.
create table public.versement (
  id uuid primary key references public.operation,
  vendeur uuid not null references public.profil,
  montant numeric(14, 3) not null check (montant > 0),
  devise text not null references public.devise,
  date_versement date not null,
  moyen text not null check (moyen in ('especes', 'orange_money', 'mtn_momo', 'wave', 'virement', 'autre')),
  -- La devise de la boutique du vendeur, dans laquelle il doit l'argent.
  devise_due text not null references public.devise,
  -- Le vendeur a joint une photo du reçu.
  recu boolean not null default false,
  -- Fixé à la confirmation, au taux du jour du versement, et conservé.
  montant_du numeric(14, 3),
  confirme_le timestamptz,
  refuse_le timestamptz,
  motif_refus text,
  decide_par uuid references public.profil,
  check (confirme_le is null or refuse_le is null),
  check ((confirme_le is null) = (montant_du is null))
);
create index versement_vendeur on public.versement (vendeur, date_versement desc);
alter table public.versement enable row level security;
grant select on public.versement to authenticated;
create policy versement_lecture on public.versement for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- La photo du reçu, facultative. Elle porte l'identifiant du versement.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('recus', 'recus', false, 1048576, '{image/jpeg}');
create policy recus_lecture on storage.objects for select to authenticated
  using (bucket_id = 'recus' and (select prive.role_courant()) = 'administrateur');
create policy recus_depot on storage.objects for insert to authenticated
  with check (bucket_id = 'recus' and (select prive.role_courant()) = 'vendeur');

create function prive.declarer_versement(operation uuid, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  monnaie public.devise;
  montant numeric := contenu ->> 'montant';
  jour date := contenu ->> 'date';
begin
  select * into monnaie from public.devise d where d.code = contenu ->> 'devise';
  if monnaie.code is null or montant is null or montant <= 0 or montant >= 1e11
    or montant <> round(montant, monnaie.decimales) then
    raise exception 'Le montant du versement n''est pas valable.';
  end if;
  if jour is null or jour > current_date + 1 or jour < current_date - 366 then
    raise exception 'La date du versement n''est pas valable.';
  end if;
  insert into public.versement (id, vendeur, montant, devise, date_versement, moyen, devise_due, recu)
    select o.id, o.auteur, montant, monnaie.code, jour, contenu ->> 'moyen', p.devise,
      coalesce((contenu ->> 'recu')::boolean, false)
    from public.operation o, public.point_de_vente p where o.id = operation and p.id = point;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'versement déclaré', operation);
end $$;

create or replace function prive.appliquer_operation(operation uuid, nature text, contenu jsonb, point uuid)
  returns void language plpgsql set search_path = '' as $$
declare
  envoi uuid := contenu ->> 'envoi';
  code text := upper(btrim(contenu ->> 'code'));
begin
  if nature in ('telephone_recu', 'reception_annulee', 'accessoires_recus', 'produit_inconnu') then
    perform prive.exiger_attendu(envoi, point);
  end if;
  case nature
    when 'telephone_recu' then
      perform prive.recevoir_telephone(envoi, code, (contenu ->> 'modele')::uuid);
    when 'reception_annulee' then
      perform prive.annuler_reception(envoi, code);
    when 'accessoires_recus' then
      perform prive.recevoir_accessoires(envoi, (contenu ->> 'modele')::uuid, (contenu ->> 'quantite')::integer, point);
    when 'produit_inconnu' then
      perform prive.signaler_produit(operation, envoi, code, contenu ->> 'commentaire');
    when 'reception_cloturee' then
      perform prive.cloturer_reception(envoi, point);
    when 'imeis' then
      perform prive.enregistrer_imeis(code, array(select jsonb_array_elements_text(contenu -> 'imeis')), point);
    when 'vente' then
      perform prive.enregistrer_vente(operation, contenu -> 'articles', point);
      update public.vente v set paiement = contenu ->> 'paiement' where v.id = operation;
    when 'annulation' then
      perform prive.annuler_vente(operation, (contenu ->> 'vente')::uuid, contenu ->> 'motif');
    when 'versement' then
      perform prive.declarer_versement(operation, contenu, point);
    else
      raise exception 'Opération inconnue. Mettez l''application à jour.';
  end case;
end $$;

-- F43, F45. Encaissé : les ventes au prix payé, sans les annulées. Dû : encaissé moins confirmé.
create function prive.solde(vendeur uuid, devise text, depuis timestamptz, jusque timestamptz)
  returns table (encaisse numeric, encaisse_total numeric, verse numeric)
  language sql stable set search_path = '' as $$
  with e as (
    select l.quantite * l.prix as montant, v.vendue_le
    from public.vente v join public.ligne_vente l on l.vente = v.id
    where v.vendeur = solde.vendeur and v.devise = solde.devise and v.annulee_le is null)
  select
    coalesce((select sum(montant) from e where vendue_le >= depuis and vendue_le < jusque), 0),
    coalesce((select sum(montant) from e), 0),
    coalesce((select sum(x.montant_du) from public.versement x
      where x.vendeur = solde.vendeur and x.devise_due = solde.devise and x.confirme_le is not null), 0) $$;

-- Ce que le vendeur connecté voit de son argent : aucun coût, aucun bénéfice.
create function prive.mon_compte(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  with mois as (
    select date_trunc('month', now() at time zone 'Europe/Paris') at time zone 'Europe/Paris' as debut)
  select jsonb_build_object('devise', d.code, 'decimales', d.decimales,
    'encaisse_mois', s.encaisse, 'encaisse_total', s.encaisse_total, 'verse', s.verse,
    'devises', (select jsonb_agg(jsonb_build_object('code', x.code, 'decimales', x.decimales) order by x.code)
      from public.devise x),
    'versements', (
      select coalesce(jsonb_agg(to_jsonb(y) order by y.date desc, y.id), '[]')
      from (select v.id, v.montant, v.devise, v.date_versement as date, v.moyen,
          case when v.confirme_le is not null then 'confirme'
            when v.refuse_le is not null then 'refuse' else 'declare' end as statut, v.motif_refus as motif
        from public.versement v where v.vendeur = auth.uid()
        order by v.date_versement desc, v.id limit 50) y))
  from public.point_de_vente p join public.devise d on d.code = p.devise
    cross join mois
    cross join lateral prive.solde(auth.uid(), d.code, mois.debut, 'infinity') s
  where p.id = point $$;

create or replace function public.synchroniser(operations jsonb, horloge timestamptz) returns jsonb
  language plpgsql security definer set search_path = '' as $$
declare
  point uuid;
  recue jsonb;
  cle uuid;
  motif text;
  resultats jsonb := '[]';
begin
  if prive.role_courant() is distinct from 'vendeur' then
    raise insufficient_privilege using message = 'Réservé aux vendeurs.';
  end if;
  point := prive.point_de_vente_courant();
  if jsonb_array_length(operations) > 100 then
    raise check_violation using message = 'Cent opérations au plus à la fois.';
  end if;
  for recue in select o.valeur from jsonb_array_elements(operations) with ordinality as o (valeur, rang) order by o.rang loop
    cle := recue ->> 'id';
    motif := null;
    insert into public.operation (id, auteur, nature, contenu, faite_le, decalage)
      values (cle, auth.uid(), recue ->> 'nature', recue -> 'contenu', (recue ->> 'faite_le')::timestamptz, horloge - now())
      on conflict do nothing;
    if found then
      begin
        perform prive.appliquer_operation(cle, recue ->> 'nature', recue -> 'contenu', point);
      exception
        when raise_exception then motif := sqlerrm;
        when data_exception or integrity_constraint_violation then motif := 'Le serveur a refusé cette opération.';
      end;
      if motif is not null then
        update public.operation o set refus = motif where o.id = cle;
      end if;
    else
      select o.refus into motif from public.operation o where o.id = cle and o.auteur = auth.uid();
    end if;
    resultats := resultats || jsonb_build_object('id', cle, 'refus', motif);
  end loop;
  return jsonb_build_object(
    'resultats', resultats,
    'horloge_decalee', horloge - now() not between interval '-10 minutes' and interval '10 minutes',
    'receptions', prive.receptions(point),
    'stock', prive.stock(point),
    'ventes', prive.mes_ventes(),
    'compte', prive.mon_compte(point),
    'delai_annulation', (select r.delai_annulation from public.reglage r));
end $$;

-- Les vendeurs et ce qu'ils doivent, dans la devise de leur boutique.
create function public.comptes_vendeurs(debut date, fin date) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(jsonb_build_object('vendeur', p.id, 'nom', p.nom, 'point', pv.nom,
      'devise', pv.devise, 'encaisse', s.encaisse, 'encaisse_total', s.encaisse_total, 'verse', s.verse)
      order by p.nom, p.id), '[]')
    from public.profil p
      join public.point_de_vente pv on pv.id = p.point_de_vente
      cross join lateral prive.solde(p.id, pv.devise, debut::timestamp at time zone 'Europe/Paris',
        (fin + 1)::timestamp at time zone 'Europe/Paris') s
    where p.role = 'vendeur');
end $$;
grant execute on function public.comptes_vendeurs(date, date) to authenticated;

-- F45. Confirmer convertit au taux du jour du versement ; refuser demande un motif. Rien ne s'efface.
create function public.traiter_versement(versement uuid, accepte boolean, motif text default null) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  declare_ public.versement;
  converti numeric;
  jour timestamptz;
begin
  perform prive.exiger_administrateur();
  select * into declare_ from public.versement v where v.id = versement for update;
  if not found or declare_.confirme_le is not null or declare_.refuse_le is not null then
    raise exception 'Ce versement est déjà traité.';
  end if;
  if accepte then
    jour := declare_.date_versement + 1;
    converti := case when declare_.devise = declare_.devise_due then declare_.montant
      else round(declare_.montant * prive.taux_du(declare_.devise_due, jour) / prive.taux_du(declare_.devise, jour),
        (select d.decimales from public.devise d where d.code = declare_.devise_due)) end;
    if converti is null then
      raise exception 'Saisissez d''abord le taux de change dans Devises et taux.';
    end if;
    update public.versement v set confirme_le = now(), montant_du = converti, decide_par = auth.uid()
      where v.id = versement;
  else
    if length(btrim(coalesce(motif, ''))) not between 1 and 200 then
      raise exception 'Indiquez le motif du refus.';
    end if;
    update public.versement v set refuse_le = now(), motif_refus = btrim(motif), decide_par = auth.uid()
      where v.id = versement;
  end if;
  insert into public.historique (auteur, action, cible)
    values (auth.uid(), case when accepte then 'versement confirmé' else 'versement refusé' end, versement);
end $$;
grant execute on function public.traiter_versement(uuid, boolean, text) to authenticated;
