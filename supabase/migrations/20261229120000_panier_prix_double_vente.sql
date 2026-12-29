-- F23, F24, F26, F27, F49 : paiement, annulation, prix négocié et double vente. Une vente ne
-- s'efface pas : annulée, elle reste lisible et ne compte plus, ni en argent ni en bénéfice.
alter table public.reglage add delai_annulation integer not null default 30
  check (delai_annulation between 0 and 1440);
comment on column public.reglage.delai_annulation is 'Minutes pendant lesquelles un vendeur annule sa vente.';

alter table public.vente
  add paiement text check (paiement in ('especes', 'orange_money', 'mtn_momo', 'wave', 'autre')),
  add annulee_le timestamptz,
  add annulee_par uuid references public.profil,
  add motif_annulation text;

alter table public.ligne_vente
  add prix_affiche numeric(14, 3) check (prix_affiche > 0),
  add motif_prix text,
  add decision text check (decision in ('confirme', 'conteste')),
  add reponse text,
  add decide_le timestamptz,
  add decide_par uuid references public.profil;
comment on column public.ligne_vente.prix is 'Prix unitaire payé, dans la devise du point de vente.';
comment on column public.ligne_vente.prix_affiche is
  'Renseigné quand le vendeur a négocié : le prix qu''il voyait (F27).';

alter table public.operation
  add traite_le timestamptz,
  add traite_par uuid references public.profil,
  add traitement text;
comment on column public.operation.traite_le is 'Vente refusée que quelqu''un a réglée (F49).';

create or replace function prive.enregistrer_vente(operation uuid, articles jsonb, point uuid) returns void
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
      values (operation, modele, unite, quantite, prix, prive.prix_local(modele, monnaie.code),
        nullif(affiche, prix), case when affiche <> prix then left(nullif(btrim(article ->> 'motif'), ''), 200) end);
  end loop;
  perform prive.figer_benefices();
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'vente enregistrée', operation);
end $$;

-- Remet les articles en stock et marque la vente. Les droits et le délai se contrôlent avant.
create function prive.defaire_vente(cible uuid, motif text, par uuid, quand timestamptz) returns void
  language plpgsql set search_path = '' as $$
declare
  attendus integer;
  rendus integer;
begin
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

-- F26. La durée se mesure entre deux heures du même téléphone : une horloge fausse ne la change pas,
-- et une annulation faite sans Internet reste valable quand elle arrive plus tard.
create function prive.annuler_vente(operation uuid, cible uuid, motif text) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_variable
declare
  geste public.operation;
  vendue public.operation;
  delai integer;
begin
  select * into geste from public.operation o where o.id = operation;
  select * into vendue from public.operation o
    where o.id = cible and o.auteur = geste.auteur and o.nature = 'vente' for update;
  if not found then
    raise exception 'Vente introuvable.';
  end if;
  if length(btrim(coalesce(motif, ''))) not between 1 and 200 then
    raise exception 'Indiquez le motif de l''annulation.';
  end if;
  -- Refusée par le serveur, puis annulée par le vendeur : l'administrateur n'a plus à la régler.
  if vendue.refus is not null and not exists (select from public.vente v where v.id = cible) then
    update public.operation o set traite_le = now(), traite_par = geste.auteur,
      traitement = 'annulée par le vendeur : ' || btrim(motif)
      where o.id = cible and o.traite_le is null;
    return;
  end if;
  if exists (select from public.vente v where v.id = cible and v.annulee_le is not null) then
    raise exception 'Cette vente est déjà annulée.';
  end if;
  select r.delai_annulation into delai from public.reglage r;
  if geste.faite_le < vendue.faite_le or geste.faite_le - vendue.faite_le > make_interval(mins => delai) then
    raise exception 'Le délai de % minutes pour annuler est dépassé.', delai;
  end if;
  perform prive.defaire_vente(cible, motif, geste.auteur,
    least(geste.faite_le - case when geste.horloge_decalee then geste.decalage else interval '0' end, now()));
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
    else
      raise exception 'Opération inconnue. Mettez l''application à jour.';
  end case;
end $$;

-- Les ventes récentes du vendeur connecté, pour les annuler et lire la réponse sur un prix.
create function prive.mes_ventes() returns jsonb
  language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(x.vente order by x.faite_le desc), '[]')
  from (select o.faite_le, jsonb_build_object('id', v.id, 'faite_le', o.faite_le, 'devise', v.devise,
      'paiement', v.paiement, 'annulee', v.annulee_le is not null,
      'lignes', (select jsonb_agg(jsonb_build_object('modele', l.modele, 'nom', m.marque || ' ' || m.nom,
          'code', u.code, 'quantite', l.quantite, 'prix', l.prix, 'prix_affiche', l.prix_affiche,
          'decision', l.decision, 'reponse', l.reponse) order by m.marque, m.nom, u.code)
        from public.ligne_vente l join public.modele m on m.id = l.modele
          left join public.unite u on u.id = l.unite where l.vente = v.id)) as vente
    from public.vente v join public.operation o on o.id = v.id
    where v.vendeur = auth.uid() and v.vendue_le > now() - interval '7 days'
    order by v.vendue_le desc limit 50) x $$;

-- Un modèle vendu récemment reste dans le stock, à zéro : une annulation faite sans Internet l'y remet.
create or replace function prive.stock(point uuid) returns jsonb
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
          where l.modele = m.id and e.point_de_vente = point and e.statut = 'attendu')
        or exists (select from public.ligne_vente l join public.vente v on v.id = l.vente
          where l.modele = m.id and v.point_de_vente = point and v.vendue_le > now() - interval '2 days')),
    -- Pour dire « déjà vendu » plutôt que « inconnu ».
    'vendus', (select coalesce(jsonb_agg(u.code), '[]') from presente u
      where u.statut = 'vendu' and u.statut_le > now() - interval '90 days'))
  from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point $$;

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
    'delai_annulation', (select r.delai_annulation from public.reglage r));
end $$;

create function public.choisir_delai_annulation(minutes integer) returns void
  language plpgsql security definer set search_path = '' as $$
declare
  ancien integer;
begin
  perform prive.exiger_administrateur();
  if minutes is null or minutes not between 0 and 1440 then
    raise exception 'Le délai va de 0 à 1440 minutes.';
  end if;
  select r.delai_annulation into ancien from public.reglage r for update;
  if ancien <> minutes then
    update public.reglage set delai_annulation = minutes where seul;
    insert into public.historique (auteur, action, avant)
      values (auth.uid(), 'délai d''annulation changé', jsonb_build_object('delai_annulation', ancien));
  end if;
end $$;
grant execute on function public.choisir_delai_annulation(integer) to authenticated;

-- F27 : la vente reste telle quelle, confirmée ou contestée.
create function public.repondre_prix(ligne uuid, accepte boolean, reponse text default null) returns void
  language plpgsql security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  update public.ligne_vente l set decision = case when accepte then 'confirme' else 'conteste' end,
      reponse = left(nullif(btrim(repondre_prix.reponse), ''), 200), decide_le = now(), decide_par = auth.uid()
    from public.vente v
    where l.id = repondre_prix.ligne and v.id = l.vente and v.annulee_le is null
      and l.prix_affiche is not null and l.decision is null;
  if not found then
    raise exception 'Ce prix a déjà reçu une réponse, ou la vente est annulée.';
  end if;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'prix négocié examiné', ligne);
end $$;
grant execute on function public.repondre_prix(uuid, boolean, text) to authenticated;

-- F49 : les ventes refusées à régler. `conflits` : les téléphones qu'une autre vente détient déjà.
create function public.ventes_refusees() returns jsonb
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
grant execute on function public.ventes_refusees() to authenticated;

-- F49. `classer` : la vente n'a pas lieu. `remplacer` : un autre téléphone a été remis. `retenir` :
-- c'est la première vente qui était fausse.
create function public.traiter_vente_refusee(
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
        join public.ligne_vente l on l.unite = u.id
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
grant execute on function public.traiter_vente_refusee(uuid, text, text, text, text) to authenticated;
