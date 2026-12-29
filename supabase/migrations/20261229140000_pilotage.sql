-- F36, F38, F40 : ce que le tableau de bord et les analyses additionnent. Les montants sont rendus
-- dans la devise de référence, au taux du jour de chaque vente. Réservé à l'administrateur.

-- Null tant qu'un des deux taux manque.
create function prive.en_reference(montant numeric, devise text, jour timestamptz) returns numeric
  language sql stable set search_path = '' as $$
  select en_reference.montant * case when en_reference.devise = r.devise_reference then 1
    else prive.taux_du(r.devise_reference, jour) / prive.taux_du(en_reference.devise, jour) end
  from public.reglage r $$;

-- Une ligne par jour (heure de l'administrateur), modèle, vendeur et boutique. Les ventes annulées ne
-- comptent pas. `sans_benefice` : articles dont le coût ou un taux manque encore.
create function public.analyser(debut date, fin date) returns jsonb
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
        group by 1, m.id, c.id, parente.nom, v.vendeur, p.nom, v.point_de_vente, pv.nom) x),
    -- En stock, et sans une seule vente sur la période (F40).
    'invendus', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'stock', s.disponible) order by s.disponible desc, m.nom), '[]')
      from (select modele, sum(disponible) as disponible from prive.stock_point group by modele) s
        join public.modele m on m.id = s.modele
      where s.disponible > 0 and not exists (
        select from public.ligne_vente l join public.vente v on v.id = l.vente
        where l.modele = m.id and v.annulee_le is null and v.vendue_le >= depuis and v.vendue_le < jusque)));
end $$;
grant execute on function public.analyser(date, date) to authenticated;

-- Valeur au coût d'achat, frais compris. `inconnus` : articles sans coût calculable, non comptés.
create function public.valeur_stock() returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
begin
  perform prive.exiger_administrateur();
  return (
    select jsonb_build_object(
      'devise', (select r.devise_reference from public.reglage r),
      'valeur', coalesce(sum(x.quantite * x.cout), 0),
      'pieces', coalesce(sum(x.quantite), 0),
      'inconnus', coalesce(sum(x.quantite) filter (where x.cout is null), 0))
    from (
      select 1 as quantite, prive.cout_unitaire(u.envoi, u.modele) as cout
      from public.unite u where u.statut = 'en_stock'
      union all
      select s.quantite, prive.cout_accessoire(s.point_de_vente, s.modele, 0)
      from public.stock_accessoire s where s.quantite > 0) x);
end $$;
grant execute on function public.valeur_stock() to authenticated;
