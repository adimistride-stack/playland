-- F21, F25 : la vente porte l'identifiant de l'opération du téléphone, donc ne compte qu'une fois.
create table public.vente (
  id uuid primary key references public.operation,
  point_de_vente uuid not null references public.point_de_vente,
  vendeur uuid not null references public.profil,
  devise text not null references public.devise,
  vendue_le timestamptz not null,
  recue_le timestamptz not null default now()
);
comment on column public.vente.vendue_le is 'Heure du téléphone, corrigée si son horloge était fausse.';
create index vente_date on public.vente (vendue_le desc);
create index vente_point_de_vente on public.vente (point_de_vente, vendue_le desc);
create index vente_vendeur on public.vente (vendeur);

create table public.ligne_vente (
  id uuid primary key default gen_random_uuid(),
  vente uuid not null references public.vente,
  modele uuid not null references public.modele,
  unite uuid references public.unite,
  quantite integer not null check (quantite between 1 and 99999),
  prix numeric(14, 3) not null check (prix > 0),
  prix_catalogue numeric(14, 3),
  check (unite is null or quantite = 1)
);
comment on column public.ligne_vente.prix is 'Prix unitaire affiché au vendeur, dans la devise du point de vente.';
comment on column public.ligne_vente.prix_catalogue is
  'Prix en vigueur à l''arrivée sur le serveur : différent s''il a changé pendant une coupure (F55).';
create index ligne_vente_vente on public.ligne_vente (vente);
create index ligne_vente_modele on public.ligne_vente (modele);
create index ligne_vente_unite on public.ligne_vente (unite);

-- F37 : figé à la vente, dans la devise de référence de ce jour. Aucun vendeur ne le lit.
create table public.cout_vente (
  ligne uuid primary key references public.ligne_vente,
  cout numeric(18, 6) not null,
  benefice numeric(18, 6) not null,
  devise text not null references public.devise
);
comment on table public.cout_vente is 'Pour toute la quantité. Pas de ligne tant qu''un taux manque.';

alter table public.vente enable row level security;
alter table public.ligne_vente enable row level security;
alter table public.cout_vente enable row level security;
grant select on public.vente, public.ligne_vente, public.cout_vente to authenticated;
create policy vente_lecture on public.vente for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy ligne_vente_lecture on public.ligne_vente for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy cout_vente_lecture on public.cout_vente for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- F21 : le vendeur voit la photo de ce qu'il vend.
drop policy modeles_lecture on storage.objects;
create policy modeles_lecture on storage.objects for select to authenticated
  using (bucket_id = 'modeles' and (select prive.role_courant()) is not null);

-- Le calcul de couts_envoi, sans contrôle du compte : une vente s'en sert au nom du vendeur.
create function prive.couts_envoi(envoi uuid)
  returns table (modele uuid, valeur numeric, frais numeric, cout_unitaire numeric)
  language sql stable set search_path = '' as $$
  with r as (select g.devise_reference as devise from public.reglage g),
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
  from v cross join total cross join f $$;

create or replace function public.couts_envoi(envoi uuid)
  returns table (modele uuid, valeur numeric, frais numeric, cout_unitaire numeric)
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return query select * from prive.couts_envoi(couts_envoi.envoi);
end $$;

create function prive.cout_unitaire(envoi uuid, modele uuid) returns numeric
  language sql stable set search_path = '' as $$
  select c.cout_unitaire from prive.couts_envoi(cout_unitaire.envoi) c where c.modele = cout_unitaire.modele $$;

-- F37 : coût moyen du stock d'un accessoire. Les pièces en stock sont supposées venir des derniers
-- arrivages. `vendues` : ce que la vente en cours vient d'en sortir. Null si un coût est inconnu.
create function prive.cout_accessoire(point uuid, modele uuid, vendues integer) returns numeric
  language sql stable set search_path = '' as $$
  with lot as (
    select l.envoi, l.recue, sum(l.recue) over (order by e.date_envoi desc, e.id) - l.recue as plus_recentes
    from public.ligne_envoi l join public.envoi e on e.id = l.envoi
    where e.point_de_vente = cout_accessoire.point and l.modele = cout_accessoire.modele and l.recue > 0),
  retenu as (
    select least(lot.recue, s.quantite + vendues - lot.plus_recentes) as pieces,
      prive.cout_unitaire(lot.envoi, cout_accessoire.modele) as cout
    from lot join public.stock_accessoire s
      on s.point_de_vente = cout_accessoire.point and s.modele = cout_accessoire.modele
    where lot.plus_recentes < s.quantite + vendues)
  select case when count(cout) = count(*) then sum(pieces * cout) / sum(pieces) end from retenu $$;

-- Le taux du jour demandé ; à défaut, le premier saisi ensuite.
create function prive.taux_du(devise text, jour timestamptz) returns numeric
  language sql stable set search_path = '' as $$
  select case when taux_du.devise = 'EUR' then 1 else
    (select t.taux from public.taux_change t where t.devise = taux_du.devise
      order by t.debut > jour, abs(extract(epoch from t.debut - jour)) limit 1) end $$;

-- Fige ce qui ne l'est pas encore. Une vente sans taux l'est dès que le taux est saisi.
create function prive.figer_benefices() returns void
  language sql set search_path = '' as $$
  insert into public.cout_vente (ligne, cout, benefice, devise)
    select l.id, c.cout, p.recette - c.cout, r.devise_reference
    from public.ligne_vente l
    join public.vente v on v.id = l.vente
    cross join public.reglage r
    cross join lateral (select l.quantite * case when l.unite is null
      then prive.cout_accessoire(v.point_de_vente, l.modele, l.quantite)
      else (select prive.cout_unitaire(u.envoi, u.modele) from public.unite u where u.id = l.unite) end as cout) c
    cross join lateral (select l.quantite * l.prix * case when v.devise = r.devise_reference then 1
      else prive.taux_du(r.devise_reference, v.vendue_le) / prive.taux_du(v.devise, v.vendue_le) end as recette) p
    where c.cout is not null and p.recette is not null
      and not exists (select from public.cout_vente x where x.ligne = l.id)
    on conflict do nothing $$;

create function prive.benefices_a_figer() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.figer_benefices();
  return null;
end $$;
create trigger benefices after insert on public.taux_change
  for each statement execute function prive.benefices_a_figer();
create trigger benefices after insert on public.cout_taux
  for each statement execute function prive.benefices_a_figer();

create function prive.prix_local(modele uuid, devise text) returns numeric
  language sql stable set search_path = '' as $$
  select prive.convertir(a.montant, a.devise, prix_local.devise)
  from public.prix_actuel a where a.modele = prix_local.modele $$;

-- F22 : tout l'article est vendable, ou la vente entière est refusée.
create function prive.enregistrer_vente(operation uuid, articles jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  monnaie public.devise;
  article jsonb;
  telephone record;
  code text;
  modele uuid;
  unite uuid;
  quantite integer;
  prix numeric;
  reste integer;
begin
  if coalesce(jsonb_array_length(articles), 0) not between 1 and 100 then
    raise exception 'Une vente contient de 1 à 100 articles.';
  end if;
  select d.* into monnaie from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point;
  insert into public.vente (id, point_de_vente, vendeur, devise, vendue_le)
    select o.id, point, o.auteur, monnaie.code,
      least(o.faite_le - case when o.horloge_decalee then o.decalage else interval '0' end, now())
    from public.operation o where o.id = operation;
  for article in select a.valeur from jsonb_array_elements(articles) with ordinality a (valeur, rang) order by a.rang loop
    prix := article ->> 'prix';
    if prix is null or prix <= 0 or prix <> round(prix, monnaie.decimales) then
      raise exception 'Le prix de vente n''est pas valable.';
    end if;
    if article ? 'code' then
      code := upper(btrim(article ->> 'code'));
      select u.id, u.modele, u.statut, e.point_de_vente into telephone
        from public.unite u join public.envoi e on e.id = u.envoi where u.code = code for update of u;
      if not found then
        raise exception 'Téléphone inconnu : %.', left(code, 48);
      elsif telephone.point_de_vente <> point then
        raise exception 'Le téléphone % appartient à un autre point de vente.', code;
      elsif telephone.statut = 'vendu' then
        raise exception 'Le téléphone % est déjà vendu.', code;
      elsif telephone.statut = 'en_transit' then
        raise exception 'Le téléphone % n''est pas encore réceptionné.', code;
      elsif telephone.statut <> 'en_stock' then
        raise exception 'Le téléphone % n''est plus en stock.', code;
      end if;
      update public.unite u set statut = 'vendu', statut_le = now() where u.id = telephone.id;
      modele := telephone.modele;
      unite := telephone.id;
      quantite := 1;
    else
      modele := article ->> 'modele';
      unite := null;
      quantite := article ->> 'quantite';
      if quantite is null or quantite < 1 then
        raise exception 'La quantité vendue n''est pas valable.';
      end if;
      select s.quantite into reste from public.stock_accessoire s
        where s.point_de_vente = point and s.modele = modele for update;
      if coalesce(reste, 0) < quantite then
        raise exception 'Stock insuffisant : il reste % % sur % demandés.', coalesce(reste, 0),
          coalesce((select m.marque || ' ' || m.nom from public.modele m where m.id = modele), 'pièce'), quantite;
      end if;
      update public.stock_accessoire s set quantite = s.quantite - quantite
        where s.point_de_vente = point and s.modele = modele;
    end if;
    insert into public.ligne_vente (vente, modele, unite, quantite, prix, prix_catalogue)
      values (operation, modele, unite, quantite, prix, prive.prix_local(modele, monnaie.code));
  end loop;
  perform prive.figer_benefices();
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vente enregistrée', operation);
end $$;

-- Ce qu'un vendeur peut vendre, au prix de sa boutique. Les modèles attendus y figurent aussi : reçus
-- sans Internet, ils se vendent aussitôt. Aucun coût.
create function prive.stock(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  with presente as (
    select u.id, u.code, u.modele, u.statut, u.statut_le
    from public.unite u join public.envoi e on e.id = u.envoi where e.point_de_vente = point)
  select jsonb_build_object('devise', d.code, 'decimales', d.decimales,
    'modeles', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'par_unite', m.suivi = 'unite', 'photo', m.photo, 'prix', prive.prix_local(m.id, d.code),
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id),
        'quantite', coalesce((select s.quantite from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id), 0),
        'telephones', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code, 'imeis',
            (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
            order by u.code), '[]')
          from presente u where u.modele = m.id and u.statut = 'en_stock'))
        order by lower(m.marque || ' ' || m.nom), m.id), '[]')
      from public.modele m
      where exists (select from presente u where u.modele = m.id and u.statut = 'en_stock')
        or exists (select from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id and s.quantite > 0)
        or exists (select from public.ligne_envoi l join public.envoi e on e.id = l.envoi
          where l.modele = m.id and e.point_de_vente = point and e.statut = 'attendu')),
    -- Pour dire « déjà vendu » plutôt que « inconnu ».
    'vendus', (select coalesce(jsonb_agg(u.code), '[]') from presente u
      where u.statut = 'vendu' and u.statut_le > now() - interval '90 days'))
  from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point $$;

drop function prive.appliquer_operation(text, jsonb, uuid);
create function prive.appliquer_operation(operation uuid, nature text, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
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
    else
      raise exception 'Opération inconnue. Mettez l''application à jour.';
  end case;
end $$;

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
    'stock', prive.stock(point));
end $$;
