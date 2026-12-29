-- Le prix d'un téléphone dépend de son état : chacun peut avoir son prix de vente, sinon celui du
-- modèle s'applique. Les accessoires gardent un prix par modèle.
create table public.prix_unite (
  code text primary key references public.unite (code) on delete cascade,
  montant numeric(14, 3) not null check (montant > 0),
  devise text not null references public.devise
);
alter table public.prix_unite enable row level security;
grant select, insert, update, delete on public.prix_unite to authenticated;
create policy prix_unite_administrateur on public.prix_unite for all to authenticated
  using ((select prive.role_courant()) = 'administrateur')
  with check ((select prive.role_courant()) = 'administrateur');

-- Le vendeur reçoit le prix de vente propre à ses téléphones : {code: montant}, dans sa devise.
alter function prive.stock(uuid) rename to stock_sans_prix;
create function prive.stock(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select case when s.donnees is null then null else jsonb_set(s.donnees, '{modeles}', (
    select coalesce(jsonb_agg(m.modele || coalesce((
        select jsonb_build_object('prix_telephones',
          jsonb_object_agg(p.code, prive.convertir(p.montant, p.devise, s.donnees ->> 'devise')))
        from jsonb_array_elements(m.modele -> 'telephones') t
          join public.prix_unite p on p.code = t ->> 'code'
        where prive.convertir(p.montant, p.devise, s.donnees ->> 'devise') is not null
        having count(*) > 0), '{}') order by m.rang), '[]')
    from jsonb_array_elements(s.donnees -> 'modeles') with ordinality m (modele, rang))) end
  from (select prive.stock_sans_prix(point) as donnees) s $$;

CREATE OR REPLACE FUNCTION prive.enregistrer_vente(operation uuid, articles jsonb, point uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
  affiche numeric;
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
    affiche := article ->> 'prix_affiche';
    if prix is null or prix <= 0 or prix <> round(prix, monnaie.decimales) or affiche <= 0 then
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
    insert into public.ligne_vente (vente, modele, unite, quantite, prix, prix_catalogue, prix_affiche, motif_prix)
      values (operation, modele, unite, quantite, prix, coalesce((select prive.convertir(p.montant, p.devise, monnaie.code)
          from public.prix_unite p join public.unite u on u.code = p.code where u.id = unite),
        prive.prix_local(modele, monnaie.code)),
        nullif(affiche, prix), case when affiche <> prix then left(nullif(btrim(article ->> 'motif'), ''), 200) end);
  end loop;
  perform prive.figer_benefices();
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vente enregistrée', operation);
end $function$;

-- Sans point d'envoi, les appareils et les accessoires sont en boutique tout de suite ; avec, ils
-- partent en envoi et le vendeur les scanne à l'arrivée. Un envoi n'a qu'un prix d'achat par modèle :
-- deux prix différents font deux arrivages, entre lesquels les frais se partagent selon la valeur.
drop function public.ajouter_appareils(uuid, jsonb);
create function public.ajouter_appareils(point uuid, appareils jsonb, frais jsonb default null,
  envoyer boolean default false) returns integer
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  a record;
  f record;
  lot integer;
  lots integer;
  arrivage uuid;
  planche uuid;
  ligne uuid;
  categorie uuid;
  produit public.modele;
  code text;
  numero text;
  unite uuid;
  total integer := 0;
  valeur numeric;
  part numeric;
  verse numeric;
  decimales integer;
begin
  if prive.role_courant() = 'vendeur' then
    point := prive.point_de_vente_courant();
    frais := null;
    envoyer := false;
    appareils := (select jsonb_agg(v - '{prix_achat,prix_vente,devise,devise_vente,remarque,quantite}'::text[])
      from jsonb_array_elements(appareils) v);
  else
    perform prive.exiger_administrateur();
  end if;
  if not exists (select from public.point_de_vente p where p.id = point) then
    raise exception 'Choisissez la boutique.';
  end if;
  if coalesce(jsonb_array_length(appareils), 0) not between 1 and 500 then
    raise exception 'Ajoutez de 1 à 500 articles à la fois.';
  end if;

  drop table if exists ajout;
  create temp table ajout on commit drop as
    select btrim(x.marque) as marque, btrim(x.nom) as nom, x.batterie, nullif(btrim(x.etat), '') as etat,
      nullif(btrim(x.remarque), '') as remarque, nullif(btrim(x.imei), '') as imei, x.prix_achat,
      x.devise, coalesce(x.devise_vente, x.devise) as devise_vente, x.prix_vente, x.quantite, null::uuid as modele, null::boolean as par_unite, 0::bigint as lot
    from jsonb_to_recordset(appareils) x (marque text, nom text, batterie integer, etat text,
      remarque text, imei text, prix_achat numeric, devise text, prix_vente numeric, quantite integer, devise_vente text);

  if exists (select from ajout where coalesce(marque, '') = '' or coalesce(nom, '') = '') then
    raise exception 'Chaque article a besoin d''un modèle.';
  end if;

  for a in select distinct on (lower(marque), lower(nom)) marque, nom, prix_vente, devise_vente, quantite from ajout loop
    select * into produit from public.modele m
      where lower(btrim(m.marque)) = lower(a.marque) and lower(btrim(m.nom)) = lower(a.nom);
    if not found then
      select c.id into categorie from public.categorie c
        where c.parent is null and lower(btrim(c.nom)) = 'téléphones';
      if categorie is null then
        insert into public.categorie (nom) values ('Téléphones') returning id into categorie;
      end if;
      insert into public.modele (marque, nom, categorie, suivi) values (a.marque, a.nom, categorie, 'unite')
        returning * into produit;
    end if;
    if produit.suivi = 'quantite' and a.quantite is null then
      raise exception '% % est compté en quantité : indiquez combien.', a.marque, a.nom;
    elsif produit.suivi = 'unite' and a.quantite is not null then
      raise exception '% % est compté appareil par appareil.', a.marque, a.nom;
    end if;
    update ajout set modele = produit.id, par_unite = produit.suivi = 'unite'
      where lower(marque) = lower(a.marque) and lower(nom) = lower(a.nom);
    -- Le prix du modèle : celui des accessoires ; pour un téléphone, seulement le premier connu.
    if a.prix_vente is not null and (produit.suivi = 'quantite'
        or not exists (select from public.prix_actuel p where p.modele = produit.id)) then
      perform public.fixer_prix(produit.id, a.prix_vente, a.devise_vente);
    end if;
  end loop;

  if exists (select from ajout where not par_unite and quantite not between 1 and 99999) then
    raise exception 'La quantité n''est pas valable.';
  end if;

  update ajout x set lot = r.lot from (
    select ctid as place, dense_rank() over (partition by modele order by prix_achat, devise) as lot
    from ajout) r where x.ctid = r.place;
  select max(y.lot) into lots from ajout y;

  select sum(y.prix_achat * coalesce(y.quantite, 1)) into valeur from ajout y;
  if coalesce(jsonb_array_length(frais), 0) > 0 and (valeur is null
      or (select count(distinct y.devise) from ajout y where y.prix_achat is not null) > 1) then
    raise exception 'Pour répartir les frais, indiquez les prix d''achat dans une seule devise.';
  end if;

  for lot in 1 .. lots loop
    numero := case when envoyer then 'ENV-' || lpad(nextval('prive.numero_envoi')::text, 4, '0')
      else 'AJOUT-' || nextval('prive.numero_ajout') end;
    insert into public.envoi (reference, point_de_vente, date_envoi, statut, parti_le, recu_le)
      values (numero, point, current_date,
        case when envoyer then 'attendu' else 'recu' end::public.statut_envoi, now(),
        case when envoyer then null else now() end)
      returning id into arrivage;
    insert into public.planche (envoi) values (arrivage) returning id into planche;
    for a in select y.modele, y.par_unite, sum(coalesce(y.quantite, 1))::integer as quantite,
          min(y.prix_achat) as prix, min(y.devise) as devise
        from ajout y where y.lot = lot group by y.modele, y.par_unite loop
      insert into public.ligne_envoi (envoi, modele, quantite, recue)
        values (arrivage, a.modele, a.quantite, case when envoyer then 0 else a.quantite end)
        returning id into ligne;
      if a.prix is not null then
        insert into public.cout_ligne (ligne, prix_achat, devise) values (ligne, a.prix, a.devise);
      end if;
      if not a.par_unite and not envoyer then
        insert into public.stock_accessoire as s (point_de_vente, modele, quantite)
          values (point, a.modele, a.quantite)
          on conflict (point_de_vente, modele) do update set quantite = s.quantite + excluded.quantite;
      end if;
      if not a.par_unite then
        total := total + a.quantite;
      end if;
    end loop;
    select sum(y.prix_achat * coalesce(y.quantite, 1)) into part from ajout y where y.lot = lot;
    for f in select x.nature, x.montant, x.devise from jsonb_to_recordset(coalesce(frais, '[]'))
        x (nature text, montant numeric, devise text) loop
      select d.decimales into decimales from public.devise d where d.code = f.devise;
      if f.montant <> round(f.montant, decimales) then
        raise exception 'Trop de décimales pour cette devise.';
      end if;
      -- Le dernier arrivage prend le reste, pour que la somme reste exacte.
      select coalesce(sum(c.montant), 0) into verse from public.cout_frais c join public.envoi e on e.id = c.envoi
        where c.nature = f.nature and e.cree_le = now();
      verse := case when lot = lots then f.montant - verse else round(f.montant * coalesce(part, 0) / valeur, decimales) end;
      if verse > 0 then
        insert into public.cout_frais (envoi, nature, montant, devise) values (arrivage, f.nature, verse, f.devise);
      end if;
    end loop;
    if exists (select from ajout y where y.lot = lot and y.prix_achat is not null) then
      perform prive.figer_taux(arrivage);
    end if;
    for a in select * from ajout y where y.lot = lot and y.par_unite loop
      loop
        code := prive.code_aleatoire('PL');
        insert into public.etiquette (code, planche, modele) values (code, planche, a.modele)
          on conflict do nothing;
        exit when found;
      end loop;
      insert into public.unite (code, modele, envoi) values (code, a.modele, arrivage) returning id into unite;
      if not envoyer then
        update public.unite u set statut = 'en_stock', statut_le = now(), recue_le = now() where u.id = unite;
      end if;
      if a.imei is not null then
        if a.imei !~ '^\d{15}$' then
          raise exception 'Un IMEI a 15 chiffres : %.', a.imei;
        end if;
        if exists (select from public.imei i where i.numero = a.imei) then
          raise exception 'Cet IMEI est déjà enregistré : %.', a.imei;
        end if;
        insert into public.imei (numero, unite) values (a.imei, unite);
      end if;
      insert into public.fiche_telephone (code, batterie, etat, remarque)
        values (code, a.batterie, a.etat, a.remarque);
      if a.prix_vente is not null then
        insert into public.prix_unite (code, montant, devise) values (code, a.prix_vente, a.devise_vente);
      end if;
      total := total + 1;
    end loop;
    insert into public.historique (auteur, action, cible)
      values (auth.uid(), case when envoyer then 'envoi créé' else 'appareils ajoutés au stock' end, arrivage);
  end loop;
  return total;
end $$;
grant execute on function public.ajouter_appareils(uuid, jsonb, jsonb, boolean) to authenticated;

-- La valeur du stock au prix de vente suit le prix de chaque téléphone.
CREATE OR REPLACE FUNCTION public.suivre_pertes(debut date, fin date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
            coalesce((select prive.convertir(p.montant, p.devise, monnaie) from public.prix_unite p
              where p.code = u.code), prive.prix_local(u.modele, monnaie)) as prix
          from public.unite u join public.envoi e on e.id = u.envoi where u.statut = 'en_stock'
          union all
          select s.point_de_vente, s.quantite, prive.cout_accessoire(s.point_de_vente, s.modele, 0),
            prive.prix_local(s.modele, monnaie)
          from public.stock_accessoire s where s.quantite > 0) x
        join public.point_de_vente pv on pv.id = x.point
        group by pv.id) y));
end $function$;
