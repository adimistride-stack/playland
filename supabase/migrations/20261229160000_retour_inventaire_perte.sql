-- F32, F33, F34, F39, F41 : retours, produits défectueux, inventaires et pertes.

-- Le retour porte l'identifiant de l'opération du téléphone, donc ne compte qu'une fois. La vente
-- reste lisible mais sa ligne ne compte plus dans les analyses.
create table public.retour (
  id uuid primary key references public.operation,
  ligne uuid not null unique references public.ligne_vente,
  unite uuid not null references public.unite,
  point_de_vente uuid not null references public.point_de_vente,
  vendeur uuid not null references public.profil,
  motif text not null,
  montant numeric(14, 3) not null check (montant >= 0),
  devise text not null references public.devise,
  -- Remboursé avec l'argent des ventes : déduit de ce que le vendeur doit (F43).
  par_vendeur boolean not null,
  retourne_le timestamptz not null,
  decision text check (decision in ('stock', 'defectueux')),
  decide_le timestamptz,
  decide_par uuid references public.profil
);
create index retour_vendeur on public.retour (vendeur, retourne_le);
create index retour_unite on public.retour (unite);

create table public.defaut (
  id uuid primary key references public.operation,
  point_de_vente uuid not null references public.point_de_vente,
  vendeur uuid not null references public.profil,
  modele uuid not null references public.modele,
  unite uuid references public.unite,
  quantite integer not null check (quantite between 1 and 99999),
  commentaire text not null,
  declare_le timestamptz not null,
  cout numeric(18, 6)
);
comment on column public.defaut.cout is
  'Accessoire : coût de la quantité, dans la devise de référence. Un téléphone garde celui de son arrivage.';

create table public.inventaire (
  id uuid primary key references public.operation,
  point_de_vente uuid not null references public.point_de_vente,
  vendeur uuid not null references public.profil,
  fait_le timestamptz not null,
  attendus integer not null,
  comptes integer not null
);

-- Les seuls écarts. `code` : ce qui a été lu, même inconnu du serveur.
create table public.ligne_inventaire (
  id uuid primary key default gen_random_uuid(),
  inventaire uuid not null references public.inventaire,
  modele uuid references public.modele,
  unite uuid references public.unite,
  code text,
  attendu integer not null check (attendu >= 0),
  compte integer not null check (compte >= 0 and compte <> attendu),
  decision text check (decision in ('perte', 'vol', 'erreur', 'corrige', 'remplace')),
  decide_le timestamptz,
  decide_par uuid references public.profil,
  cout numeric(18, 6)
);
create index ligne_inventaire_inventaire on public.ligne_inventaire (inventaire);
create index ligne_inventaire_unite on public.ligne_inventaire (unite);

alter table public.retour enable row level security;
alter table public.defaut enable row level security;
alter table public.inventaire enable row level security;
alter table public.ligne_inventaire enable row level security;
grant select on public.retour, public.defaut, public.inventaire, public.ligne_inventaire to authenticated;
create policy retour_lecture on public.retour for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy defaut_lecture on public.defaut for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy inventaire_lecture on public.inventaire for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy ligne_inventaire_lecture on public.ligne_inventaire for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- La photo d'un produit défectueux porte l'identifiant de sa déclaration.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('defauts', 'defauts', false, 1048576, '{image/jpeg}');
create policy defauts_lecture on storage.objects for select to authenticated
  using (bucket_id = 'defauts' and (select prive.role_courant()) = 'administrateur');
create policy defauts_depot on storage.objects for insert to authenticated
  with check (bucket_id = 'defauts' and (select prive.role_courant()) = 'vendeur');

-- L'heure du geste, corrigée si l'horloge du téléphone était fausse.
create function prive.heure(operation uuid) returns timestamptz
  language sql stable set search_path = '' as $$
  select least(o.faite_le - case when o.horloge_decalee then o.decalage else interval '0' end, now())
  from public.operation o where o.id = operation $$;

create function prive.declarer_retour(operation uuid, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  code text := upper(btrim(contenu ->> 'code'));
  motif text := btrim(coalesce(contenu ->> 'motif', ''));
  montant numeric := contenu ->> 'montant';
  telephone record;
  vendu record;
begin
  select u.id, u.statut, e.point_de_vente into telephone
    from public.unite u join public.envoi e on e.id = u.envoi where u.code = code for update of u;
  if not found or telephone.point_de_vente <> point then
    raise exception 'Le téléphone % n''a pas été vendu par votre point de vente.', left(code, 48);
  end if;
  select l.id, l.prix, v.devise, d.decimales into vendu
    from public.ligne_vente l join public.vente v on v.id = l.vente join public.devise d on d.code = v.devise
    where l.unite = telephone.id and v.annulee_le is null
      and not exists (select from public.retour r where r.ligne = l.id)
    order by v.vendue_le desc limit 1;
  if telephone.statut <> 'vendu' or vendu.id is null then
    raise exception 'Le téléphone % n''est pas vendu : il ne peut pas être retourné.', code;
  end if;
  if length(motif) not between 1 and 200 then
    raise exception 'Indiquez le motif du retour.';
  end if;
  if montant is null or montant < 0 or montant > vendu.prix or montant <> round(montant, vendu.decimales) then
    raise exception 'Le montant remboursé va de zéro au prix payé.';
  end if;
  update public.unite u set statut = 'retourne', statut_le = now() where u.id = telephone.id;
  insert into public.retour (id, ligne, unite, point_de_vente, vendeur, motif, montant, devise, par_vendeur, retourne_le)
    values (operation, vendu.id, telephone.id, point, auth.uid(), motif, montant, vendu.devise,
      coalesce((contenu ->> 'rembourse')::boolean, false), prive.heure(operation));
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'retour déclaré', operation);
end $$;

create function prive.declarer_defaut(operation uuid, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  code text := upper(btrim(contenu ->> 'code'));
  commentaire text := btrim(coalesce(contenu ->> 'commentaire', ''));
  modele uuid := contenu ->> 'modele';
  quantite integer := coalesce((contenu ->> 'quantite')::integer, 1);
  unite uuid;
  cout numeric;
begin
  if length(commentaire) not between 1 and 500 then
    raise exception 'Décrivez le défaut.';
  end if;
  if code is not null then
    select u.id, u.modele into unite, modele
      from public.unite u join public.envoi e on e.id = u.envoi
      where u.code = code and e.point_de_vente = point and u.statut = 'en_stock' for update of u;
    if not found then
      raise exception 'Le téléphone % n''est pas dans votre stock.', left(code, 48);
    end if;
    quantite := 1;
    update public.unite u set statut = 'defectueux', statut_le = now() where u.id = unite;
  else
    update public.stock_accessoire s set quantite = s.quantite - quantite
      where s.point_de_vente = point and s.modele = modele and s.quantite >= quantite and quantite > 0;
    if not found then
      raise exception 'Le stock ne contient pas cette quantité.';
    end if;
    cout := quantite * prive.cout_accessoire(point, modele, quantite);
  end if;
  insert into public.defaut (id, point_de_vente, vendeur, modele, unite, quantite, commentaire, declare_le, cout)
    values (operation, point, auth.uid(), modele, unite, quantite, commentaire, prive.heure(operation), cout);
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'produit défectueux déclaré', operation);
end $$;

-- F34 : le stock attendu est celui du serveur quand l'inventaire arrive, donc après les ventes faites
-- avant lui sur ce téléphone.
create function prive.enregistrer_inventaire(operation uuid, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  codes text[] := array(select distinct upper(btrim(c)) from jsonb_array_elements_text(contenu -> 'telephones') c);
begin
  if cardinality(codes) > 5000 or exists (select from unnest(codes) c where length(c) not between 1 and 48)
    or exists (select from jsonb_array_elements(contenu -> 'accessoires') a
      where a ->> 'modele' is null or coalesce((a ->> 'quantite')::integer, -1) not between 0 and 99999) then
    raise exception 'Cet inventaire n''est pas valable.';
  end if;
  -- Un nouvel inventaire remplace les écarts non traités du précédent, sinon ils compteraient deux fois.
  update public.ligne_inventaire l set decision = 'remplace', decide_le = now()
    from public.inventaire i where i.id = l.inventaire and i.point_de_vente = point and l.decision is null;
  -- Un téléphone retourné ou défectueux peut être encore en boutique : il n'est pas un surplus.
  codes := array(select c from unnest(codes) c where not exists (
    select from public.unite u join public.envoi e on e.id = u.envoi
    where u.code = c and e.point_de_vente = point and u.statut in ('retourne', 'defectueux')));
  insert into public.inventaire (id, point_de_vente, vendeur, fait_le, attendus, comptes)
    values (operation, point, auth.uid(), prive.heure(operation),
      (select count(*) from public.unite u join public.envoi e on e.id = u.envoi
        where e.point_de_vente = point and u.statut = 'en_stock')
      + (select coalesce(sum(s.quantite), 0) from public.stock_accessoire s where s.point_de_vente = point),
      cardinality(codes)
      + (select coalesce(sum((a ->> 'quantite')::integer), 0) from jsonb_array_elements(contenu -> 'accessoires') a));
  insert into public.ligne_inventaire (inventaire, modele, unite, code, attendu, compte)
    select operation, u.modele, u.id, u.code, 1, 0
    from public.unite u join public.envoi e on e.id = u.envoi
    where e.point_de_vente = point and u.statut = 'en_stock' and u.code <> all (codes);
  insert into public.ligne_inventaire (inventaire, modele, unite, code, attendu, compte)
    select operation, u.modele, u.id, c, 0, 1
    from unnest(codes) c
      left join public.unite u on u.code = c
      left join public.envoi e on e.id = u.envoi
    where u.id is null or u.statut <> 'en_stock' or e.point_de_vente <> point;
  insert into public.ligne_inventaire (inventaire, modele, attendu, compte)
    select operation, modele, coalesce(s.quantite, 0), coalesce(c.quantite, 0)
    from (select x.modele, x.quantite from public.stock_accessoire x where x.point_de_vente = point) s
      full join (select (a ->> 'modele')::uuid as modele, sum((a ->> 'quantite')::integer)::integer as quantite
        from jsonb_array_elements(contenu -> 'accessoires') a group by 1) c using (modele)
    where coalesce(s.quantite, 0) <> coalesce(c.quantite, 0);
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'inventaire reçu', operation);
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
    when 'retour' then
      perform prive.declarer_retour(operation, contenu, point);
    when 'defectueux' then
      perform prive.declarer_defaut(operation, contenu, point);
    when 'inventaire' then
      perform prive.enregistrer_inventaire(operation, contenu, point);
    else
      raise exception 'Opération inconnue. Mettez l''application à jour.';
  end case;
end $$;

-- F32 : l'administrateur décide où va le téléphone retourné.
create function public.traiter_retour(retour uuid, choix text) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  telephone uuid;
begin
  perform prive.exiger_administrateur();
  if choix is null or choix not in ('stock', 'defectueux') then
    raise exception 'Choix inconnu.';
  end if;
  update public.retour r set decision = choix, decide_le = now(), decide_par = auth.uid()
    where r.id = retour and r.decision is null returning r.unite into telephone;
  if not found then
    raise exception 'Ce retour est déjà traité.';
  end if;
  update public.unite u set statut = (case choix when 'stock' then 'en_stock' else 'defectueux' end)::public.statut_unite,
      statut_le = now() where u.id = telephone and u.statut = 'retourne';
  if not found then
    raise exception 'Ce téléphone a changé de statut depuis.';
  end if;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'retour traité', retour);
end $$;
grant execute on function public.traiter_retour(uuid, text) to authenticated;

-- F34 : perte ou vol sortent du stock et comptent ; « corrige » fait suivre le stock au comptage ;
-- « erreur » de comptage ne change rien.
create function public.decider_ecart(ligne uuid, choix text) returns void
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  ecart public.ligne_inventaire;
  point uuid;
  nombre integer;
  cout numeric;
begin
  perform prive.exiger_administrateur();
  select * into ecart from public.ligne_inventaire l where l.id = ligne for update;
  if not found or ecart.decision is not null then
    raise exception 'Cet écart est déjà traité.';
  end if;
  select i.point_de_vente into point from public.inventaire i where i.id = ecart.inventaire;
  nombre := abs(ecart.attendu - ecart.compte);
  if choix is null or (choix <> 'erreur' and case when ecart.attendu > ecart.compte
      then choix not in ('perte', 'vol') else choix <> 'corrige' end) then
    raise exception 'Choix inconnu.';
  end if;
  if choix in ('perte', 'vol') then
    if ecart.unite is not null then
      update public.unite u set statut = 'perdu', statut_le = now() where u.id = ecart.unite and u.statut = 'en_stock';
      if not found then
        raise exception 'Ce téléphone n''est plus en stock : il a changé de statut depuis l''inventaire.';
      end if;
    else
      update public.stock_accessoire s set quantite = s.quantite - nombre
        where s.point_de_vente = point and s.modele = ecart.modele and s.quantite >= nombre;
      if not found then
        raise exception 'Le stock a baissé depuis l''inventaire. Demandez un nouveau comptage.';
      end if;
      cout := nombre * prive.cout_accessoire(point, ecart.modele, nombre);
    end if;
  elsif choix = 'corrige' then
    if ecart.code is not null then
      update public.unite u set statut = 'en_stock', statut_le = now() from public.envoi e
        where u.id = ecart.unite and e.id = u.envoi and e.point_de_vente = point and u.statut = 'perdu';
      if not found then
        raise exception 'Seul un téléphone perdu de ce point de vente revient en stock. Voyez son historique.';
      end if;
    else
      insert into public.stock_accessoire as s (point_de_vente, modele, quantite) values (point, ecart.modele, nombre)
        on conflict (point_de_vente, modele) do update set quantite = s.quantite + excluded.quantite;
    end if;
  end if;
  update public.ligne_inventaire l set decision = choix, decide_le = now(), decide_par = auth.uid(), cout = cout
    where l.id = ligne;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'écart d''inventaire traité', ligne);
end $$;
grant execute on function public.decider_ecart(uuid, text) to authenticated;

-- F39 : un téléphone perdu ou défectueux est une perte tant qu'il le reste ; retrouvé, il n'en est
-- plus une. Les accessoires viennent des déclarations et des inventaires.
create function prive.pertes()
  returns table (le timestamptz, nature text, point uuid, modele uuid, code text, quantite integer, cout numeric)
  language sql stable set search_path = '' as $$
  select u.statut_le,
    case when u.statut = 'defectueux' then 'defectueux'
      when (select l.decision from public.ligne_inventaire l where l.unite = u.id and l.decision in ('perte', 'vol')
        order by l.decide_le desc limit 1) = 'vol' then 'vol' else 'perdu' end,
    e.point_de_vente, u.modele, u.code, 1, prive.cout_unitaire(u.envoi, u.modele)
  from public.unite u join public.envoi e on e.id = u.envoi
  where u.statut in ('defectueux', 'perdu')
  union all
  select d.declare_le, 'defectueux', d.point_de_vente, d.modele, null, d.quantite,
    coalesce(d.cout, d.quantite * prive.cout_accessoire(d.point_de_vente, d.modele, d.quantite))
  from public.defaut d where d.unite is null
  union all
  select l.decide_le, case l.decision when 'vol' then 'vol' else 'perdu' end, i.point_de_vente, l.modele, null,
    l.attendu - l.compte,
    coalesce(l.cout, (l.attendu - l.compte) * prive.cout_accessoire(i.point_de_vente, l.modele, l.attendu - l.compte))
  from public.ligne_inventaire l join public.inventaire i on i.id = l.inventaire
  where l.unite is null and l.decision in ('perte', 'vol') $$;

-- F39, F41 : les pertes et les ventes à perte d'une période, et la valeur du stock par boutique.
create function public.suivre_pertes(debut date, fin date) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  depuis timestamptz := debut::timestamp at time zone 'Europe/Paris';
  jusque timestamptz := (fin + 1)::timestamp at time zone 'Europe/Paris';
  monnaie text := (select r.devise_reference from public.reglage r);
begin
  perform prive.exiger_administrateur();
  return jsonb_build_object(
    'devise', monnaie,
    'pertes', (
      select coalesce(jsonb_agg(jsonb_build_object('le', p.le, 'nature', p.nature, 'point', pv.nom,
          'nom', m.marque || ' ' || m.nom, 'code', p.code, 'quantite', p.quantite, 'cout', p.cout)
          order by p.le desc, m.nom, p.code), '[]')
      from prive.pertes() p
        join public.modele m on m.id = p.modele join public.point_de_vente pv on pv.id = p.point
      where p.le >= depuis and p.le < jusque),
    'a_perte', (
      select coalesce(jsonb_agg(jsonb_build_object('le', v.vendue_le, 'point', pv.nom,
          'nom', m.marque || ' ' || m.nom, 'code', u.code, 'quantite', l.quantite,
          'perte', -prive.en_reference(cv.benefice, cv.devise, v.vendue_le)) order by v.vendue_le desc), '[]')
      from public.vente v
        join public.ligne_vente l on l.vente = v.id
        join public.cout_vente cv on cv.ligne = l.id and cv.benefice < 0
        join public.modele m on m.id = l.modele
        join public.point_de_vente pv on pv.id = v.point_de_vente
        left join public.unite u on u.id = l.unite
      where v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque
        and not exists (select from public.retour r where r.ligne = l.id)),
    'benefice', (
      select coalesce(sum(prive.en_reference(cv.benefice, cv.devise, v.vendue_le)), 0)
      from public.vente v join public.ligne_vente l on l.vente = v.id join public.cout_vente cv on cv.ligne = l.id
      where v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque
        and not exists (select from public.retour r where r.ligne = l.id)),
    'stock', (
      select coalesce(jsonb_agg(to_jsonb(y) order by y.nom), '[]')
      from (
        select pv.id as point, pv.nom,
          sum(x.quantite) as pieces,
          coalesce(sum(x.quantite * x.cout), 0) as cout,
          coalesce(sum(x.quantite * x.prix), 0) as vente,
          coalesce(sum(x.quantite * (x.prix - x.cout)), 0) as potentiel,
          coalesce(sum(x.quantite) filter (where x.cout is null or x.prix is null), 0) as inconnus
        from (
          select e.point_de_vente as point, 1 as quantite, prive.cout_unitaire(u.envoi, u.modele) as cout,
            prive.prix_local(u.modele, monnaie) as prix
          from public.unite u join public.envoi e on e.id = u.envoi where u.statut = 'en_stock'
          union all
          select s.point_de_vente, s.quantite, prive.cout_accessoire(s.point_de_vente, s.modele, 0),
            prive.prix_local(s.modele, monnaie)
          from public.stock_accessoire s where s.quantite > 0) x
        join public.point_de_vente pv on pv.id = x.point
        group by pv.id) y));
end $$;
grant execute on function public.suivre_pertes(date, date) to authenticated;

-- Les retours et les défectueux, ceux qui attendent une décision d'abord.
create function public.retours() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return jsonb_build_object(
    'retours', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.decision is not null, x.le desc), '[]')
      from (select r.id, r.retourne_le as le, u.code, m.marque || ' ' || m.nom as nom, pv.nom as point,
          p.nom as vendeur, r.motif, r.montant, l.prix, r.devise, r.par_vendeur, r.decision
        from public.retour r
          join public.ligne_vente l on l.id = r.ligne
          join public.unite u on u.id = r.unite
          join public.modele m on m.id = u.modele
          join public.point_de_vente pv on pv.id = r.point_de_vente
          join public.profil p on p.id = r.vendeur
        order by r.decision is not null, r.retourne_le desc limit 100) x),
    'defauts', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.le desc), '[]')
      from (select d.id, d.declare_le as le, u.code, m.marque || ' ' || m.nom as nom, d.quantite,
          pv.nom as point, p.nom as vendeur, d.commentaire
        from public.defaut d
          join public.modele m on m.id = d.modele
          join public.point_de_vente pv on pv.id = d.point_de_vente
          join public.profil p on p.id = d.vendeur
          left join public.unite u on u.id = d.unite
        order by d.declare_le desc limit 100) x));
end $$;
grant execute on function public.retours() to authenticated;

create function public.inventaires() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(to_jsonb(x) order by x.le desc), '[]')
    from (select i.id, i.fait_le as le, pv.nom as point, p.nom as vendeur, i.attendus, i.comptes,
        (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'nom', m.marque || ' ' || m.nom, 'code', l.code,
            'attendu', l.attendu, 'compte', l.compte, 'statut', u.statut, 'decision', l.decision)
            order by m.marque, m.nom, l.code), '[]')
          from public.ligne_inventaire l
            left join public.modele m on m.id = l.modele left join public.unite u on u.id = l.unite
          where l.inventaire = i.id) as lignes
      from public.inventaire i
        join public.point_de_vente pv on pv.id = i.point_de_vente
        join public.profil p on p.id = i.vendeur
      order by i.fait_le desc limit 30) x);
end $$;
grant execute on function public.inventaires() to authenticated;

-- F43 : les remboursements faits par le vendeur sortent de ce qu'il a encaissé.
create or replace function prive.solde(vendeur uuid, devise text, depuis timestamptz, jusque timestamptz)
  returns table (encaisse numeric, encaisse_total numeric, verse numeric)
  language sql stable set search_path = '' as $$
  with e as (
    select l.quantite * l.prix as montant, v.vendue_le as le
    from public.vente v join public.ligne_vente l on l.vente = v.id
    where v.vendeur = solde.vendeur and v.devise = solde.devise and v.annulee_le is null
    union all
    select -r.montant, r.retourne_le from public.retour r
    where r.vendeur = solde.vendeur and r.devise = solde.devise and r.par_vendeur)
  select
    coalesce((select sum(montant) from e where le >= depuis and le < jusque), 0),
    coalesce((select sum(montant) from e), 0),
    coalesce((select sum(x.montant_du) from public.versement x
      where x.vendeur = solde.vendeur and x.devise_due = solde.devise and x.confirme_le is not null), 0) $$;

-- F32, F39 : comme avant, sans les ventes retournées, avec les pertes de chaque jour.
create or replace function public.analyser(debut date, fin date) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  depuis timestamptz := debut::timestamp at time zone 'Europe/Paris';
  jusque timestamptz := (fin + 1)::timestamp at time zone 'Europe/Paris';
begin
  perform prive.exiger_administrateur();
  return jsonb_build_object(
    'devise', (select r.devise_reference from public.reglage r),
    'lignes', (
      select coalesce(jsonb_agg(to_jsonb(x) order by x.jour, x.nom, x.vendeur_nom), '[]')
      from (
        select (v.vendue_le at time zone 'Europe/Paris')::date as jour,
          m.id as modele, m.marque || ' ' || m.nom as nom,
          c.id as categorie, concat_ws(' / ', parente.nom, c.nom) as categorie_nom,
          v.vendeur, p.nom as vendeur_nom, v.point_de_vente as point, pv.nom as point_nom,
          sum(l.quantite) as quantite,
          coalesce(sum(prive.en_reference(l.quantite * l.prix, v.devise, v.vendue_le)), 0) as ca,
          coalesce(sum(prive.en_reference(cv.benefice, cv.devise, v.vendue_le)), 0) as benefice,
          coalesce(sum(l.quantite) filter (where cv.ligne is null), 0) as sans_benefice,
          coalesce(sum(l.quantite)
            filter (where prive.en_reference(l.prix, v.devise, v.vendue_le) is null), 0) as sans_ca
        from public.vente v
          join public.ligne_vente l on l.vente = v.id
          join public.modele m on m.id = l.modele
          join public.categorie c on c.id = m.categorie
          left join public.categorie parente on parente.id = c.parent
          join public.profil p on p.id = v.vendeur
          join public.point_de_vente pv on pv.id = v.point_de_vente
          left join public.cout_vente cv on cv.ligne = l.id
        where v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque
          and not exists (select from public.retour r where r.ligne = l.id)
        group by 1, m.id, c.id, parente.nom, v.vendeur, p.nom, v.point_de_vente, pv.nom) x),
    'pertes', (
      select coalesce(jsonb_agg(to_jsonb(y) order by y.jour), '[]')
      from (select (p.le at time zone 'Europe/Paris')::date as jour, coalesce(sum(p.cout), 0) as cout
        from prive.pertes() p where p.le >= depuis and p.le < jusque group by 1) y),
    -- En stock, et sans une seule vente sur la période (F40).
    'invendus', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'stock', s.disponible) order by s.disponible desc, m.nom), '[]')
      from (select modele, sum(disponible) as disponible from prive.stock_point group by modele) s
        join public.modele m on m.id = s.modele
      where s.disponible > 0 and not exists (
        select from public.ligne_vente l join public.vente v on v.id = l.vente
        where l.modele = m.id and v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque
          and not exists (select from public.retour r where r.ligne = l.id))));
end $$;

create or replace function prive.defaire_vente(cible uuid, motif text, par uuid, quand timestamptz) returns void
  language plpgsql set search_path = '' as $$
declare
  attendus integer;
  rendus integer;
begin
  if exists (select from public.retour r join public.ligne_vente l on l.id = r.ligne where l.vente = cible) then
    raise exception 'Un article de cette vente a été retourné.';
  end if;
  select count(l.unite) into attendus from public.ligne_vente l where l.vente = cible;
  update public.unite u set statut = 'en_stock', statut_le = now()
    from public.ligne_vente l where l.vente = cible and u.id = l.unite and u.statut = 'vendu';
  get diagnostics rendus = row_count;
  if rendus <> attendus then
    raise exception 'Un téléphone de cette vente a changé de statut depuis.';
  end if;
  update public.stock_accessoire s set quantite = s.quantite + x.quantite
    from public.vente v,
      (select l.modele, sum(l.quantite) as quantite from public.ligne_vente l
        where l.vente = cible and l.unite is null group by l.modele) x
    where v.id = cible and s.point_de_vente = v.point_de_vente and s.modele = x.modele;
  update public.vente v set annulee_le = quand, annulee_par = par, motif_annulation = btrim(motif)
    where v.id = cible;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vente annulée', cible);
end $$;

create or replace function prive.mes_ventes() returns jsonb
  language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(x.vente order by x.faite_le desc), '[]')
  from (select o.faite_le, jsonb_build_object('id', v.id, 'faite_le', o.faite_le, 'devise', v.devise,
      'paiement', v.paiement, 'annulee', v.annulee_le is not null,
      'lignes', (select jsonb_agg(jsonb_build_object('modele', l.modele, 'nom', m.marque || ' ' || m.nom,
          'code', u.code, 'quantite', l.quantite, 'prix', l.prix, 'prix_affiche', l.prix_affiche,
          'decision', l.decision, 'reponse', l.reponse,
          'retourne', exists (select from public.retour r where r.ligne = l.id)) order by m.marque, m.nom, u.code)
        from public.ligne_vente l join public.modele m on m.id = l.modele
          left join public.unite u on u.id = l.unite where l.vente = v.id)) as vente
    from public.vente v join public.operation o on o.id = v.id
    where v.vendeur = auth.uid() and v.vendue_le > now() - interval '7 days'
    order by v.vendue_le desc limit 50) x $$;

create or replace function public.ventes_refusees() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return (
    select coalesce(jsonb_agg(x.vente order by x.recue_le desc), '[]')
    from (select o.recue_le, jsonb_build_object('id', o.id, 'faite_le', o.faite_le, 'refus', o.refus,
        'vendeur', p.nom, 'devise', pv.devise, 'articles', a.articles,
        'conflits', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code,
              'modele', m.marque || ' ' || m.nom, 'vendeur', pr.nom, 'vendue_le', v.vendue_le,
              'remplacants', (select coalesce(jsonb_agg(r.code order by r.code), '[]')
                from public.unite r join public.envoi re on re.id = r.envoi
                where r.modele = u.modele and r.statut = 'en_stock' and re.point_de_vente = e.point_de_vente)
            ) order by u.code), '[]')
          from jsonb_array_elements(a.articles) article
            join public.unite u on u.code = upper(btrim(article ->> 'code')) and u.statut = 'vendu'
            join public.envoi e on e.id = u.envoi and e.point_de_vente = p.point_de_vente
            join public.modele m on m.id = u.modele
            join public.ligne_vente l on l.unite = u.id
              and not exists (select from public.retour r where r.ligne = l.id)
            join public.vente v on v.id = l.vente and v.annulee_le is null
            join public.profil pr on pr.id = v.vendeur)) as vente
      from public.operation o
        join public.profil p on p.id = o.auteur
        left join public.point_de_vente pv on pv.id = p.point_de_vente
        cross join lateral (select case when jsonb_typeof(o.contenu -> 'articles') = 'array'
          then o.contenu -> 'articles' else '[]' end as articles) a
      where o.nature = 'vente' and o.refus is not null and o.traite_le is null
      order by o.recue_le desc limit 100) x);
end $$;

create or replace function public.traiter_vente_refusee(
  operation uuid, choix text, ancien text default null, nouveau text default null, motif text default null)
  returns void language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  geste public.operation;
  point uuid;
  articles jsonb;
  premiere uuid;
begin
  perform prive.exiger_administrateur();
  select * into geste from public.operation o
    where o.id = operation and o.nature = 'vente' and o.refus is not null and o.traite_le is null for update;
  if not found then
    raise exception 'Cette vente est déjà réglée.';
  end if;
  select p.point_de_vente into point from public.profil p where p.id = geste.auteur;
  articles := geste.contenu -> 'articles';
  if choix = 'classer' then
    if length(btrim(coalesce(motif, ''))) = 0 then
      raise exception 'Indiquez ce qui a été décidé.';
    end if;
  elsif choix = 'remplacer' then
    select jsonb_agg(case when upper(btrim(a.valeur ->> 'code')) = upper(btrim(ancien))
        then a.valeur || jsonb_build_object('code', nouveau) else a.valeur end order by a.rang)
      into articles from jsonb_array_elements(articles) with ordinality a (valeur, rang);
  elsif choix = 'retenir' then
    for premiere in
      select distinct v.id from jsonb_array_elements(articles) article
        join public.unite u on u.code = upper(btrim(article ->> 'code')) and u.statut = 'vendu'
        join public.ligne_vente l on l.unite = u.id and not exists (select from public.retour r where r.ligne = l.id)
        join public.vente v on v.id = l.vente and v.annulee_le is null and v.point_de_vente = point
    loop
      if (select count(*) from public.ligne_vente l where l.vente = premiere) > 1 then
        raise exception 'La première vente contient d''autres articles : elle ne peut pas être remplacée.';
      end if;
      perform prive.defaire_vente(premiere, 'Remplacée par la vente en double', auth.uid(), now());
    end loop;
  else
    raise exception 'Choix inconnu.';
  end if;
  if choix <> 'classer' then
    perform prive.enregistrer_vente(operation, articles, point);
    update public.vente v set paiement = geste.contenu ->> 'paiement' where v.id = operation;
  end if;
  update public.operation o set traite_le = now(), traite_par = auth.uid(),
    traitement = case choix when 'classer' then btrim(motif) when 'remplacer' then 'autre téléphone remis'
      else 'retenue à la place de la première' end
    where o.id = operation;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vente refusée réglée', operation);
end $$;

