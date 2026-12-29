-- Qui a l'appareil en main le met en stock, sans envoi à préparer : l'administrateur où il veut, le
-- vendeur dans sa boutique, sans prix ni remarque. Un arrivage « AJOUT » déjà reçu en garde le coût.
create sequence prive.numero_ajout;

create function public.ajouter_appareils(point uuid, appareils jsonb) returns integer
  language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  a record;
  lot integer;
  arrivage uuid;
  planche uuid;
  ligne uuid;
  categorie uuid;
  produit public.modele;
  code text;
  unite uuid;
  total integer := 0;
begin
  if prive.role_courant() = 'vendeur' then
    point := prive.point_de_vente_courant();
    appareils := (select jsonb_agg(v - '{prix_achat,prix_vente,devise,remarque}'::text[])
      from jsonb_array_elements(appareils) v);
  else
    perform prive.exiger_administrateur();
  end if;
  if not exists (select from public.point_de_vente p where p.id = point) then
    raise exception 'Choisissez la boutique.';
  end if;
  if jsonb_array_length(appareils) not between 1 and 500 then
    raise exception 'Ajoutez de 1 à 500 appareils à la fois.';
  end if;

  drop table if exists ajout;
  create temp table ajout on commit drop as
    select btrim(x.marque) as marque, btrim(x.nom) as nom, x.batterie, nullif(btrim(x.etat), '') as etat,
      nullif(btrim(x.remarque), '') as remarque, nullif(btrim(x.imei), '') as imei, x.prix_achat,
      x.devise, x.prix_vente, null::uuid as modele, 0::bigint as lot
    from jsonb_to_recordset(appareils) x (marque text, nom text, batterie integer, etat text,
      remarque text, imei text, prix_achat numeric, devise text, prix_vente numeric);

  if exists (select from ajout where coalesce(marque, '') = '' or coalesce(nom, '') = '') then
    raise exception 'Chaque appareil a besoin d''un modèle.';
  end if;

  for a in select distinct on (lower(marque), lower(nom)) marque, nom, prix_vente, devise from ajout loop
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
    elsif produit.suivi <> 'unite' then
      raise exception '% % est compté en quantité, pas appareil par appareil.', a.marque, a.nom;
    end if;
    update ajout set modele = produit.id where lower(marque) = lower(a.marque) and lower(nom) = lower(a.nom);
    if a.prix_vente is not null then
      insert into public.prix_vente (modele, montant, devise) values (produit.id, a.prix_vente, a.devise);
    end if;
  end loop;

  -- Un envoi n'a qu'un prix d'achat par modèle : deux prix différents font deux arrivages.
  update ajout x set lot = r.lot from (
    select ctid as place, dense_rank() over (partition by modele order by prix_achat, devise) as lot
    from ajout) r where x.ctid = r.place;

  for lot in select distinct y.lot from ajout y order by 1 loop
    insert into public.envoi (reference, point_de_vente, date_envoi, statut, parti_le, recu_le)
      values ('AJOUT-' || nextval('prive.numero_ajout'), point, current_date, 'recu', now(), now())
      returning id into arrivage;
    insert into public.planche (envoi) values (arrivage) returning id into planche;
    for a in select y.modele, count(*)::integer as quantite, min(y.prix_achat) as prix, min(y.devise) as devise
        from ajout y where y.lot = lot group by y.modele loop
      insert into public.ligne_envoi (envoi, modele, quantite, recue)
        values (arrivage, a.modele, a.quantite, a.quantite) returning id into ligne;
      if a.prix is not null then
        insert into public.cout_ligne (ligne, prix_achat, devise) values (ligne, a.prix, a.devise);
      end if;
    end loop;
    if exists (select from ajout y where y.lot = lot and y.prix_achat is not null) then
      perform prive.figer_taux(arrivage);
    end if;
    for a in select * from ajout y where y.lot = lot loop
      loop
        code := prive.code_aleatoire('PL');
        insert into public.etiquette (code, planche, modele) values (code, planche, a.modele)
          on conflict do nothing;
        exit when found;
      end loop;
      insert into public.unite (code, modele, envoi) values (code, a.modele, arrivage) returning id into unite;
      update public.unite u set statut = 'en_stock', statut_le = now(), recue_le = now() where u.id = unite;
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
      total := total + 1;
    end loop;
    insert into public.historique (auteur, action, cible) values (auth.uid(), 'appareils ajoutés au stock', arrivage);
  end loop;
  return total;
end $$;
grant execute on function public.ajouter_appareils(uuid, jsonb) to authenticated;
