-- Les listes du vendeur suivent l'ordre du catalogue ; une vente commence par son article le plus cher.
CREATE OR REPLACE FUNCTION prive.mes_ventes()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(x.vente order by x.faite_le desc), '[]')
  from (select o.faite_le, jsonb_build_object('id', v.id, 'numero', v.numero, 'faite_le', o.faite_le, 'devise', v.devise,
      'paiement', v.paiement, 'annulee', v.annulee_le is not null,
      'lignes', (select jsonb_agg(jsonb_build_object('modele', l.modele, 'nom', m.nom,
          'code', u.code, 'quantite', l.quantite, 'prix', l.prix, 'prix_affiche', l.prix_affiche,
          'decision', l.decision, 'reponse', l.reponse,
          'retourne', exists (select from public.retour r where r.ligne = l.id)) order by l.prix * l.quantite desc, m.marque, m.nom, u.code)
        from public.ligne_vente l join public.modele m on m.id = l.modele
          left join public.unite u on u.id = l.unite where l.vente = v.id)) as vente
    from public.vente v join public.operation o on o.id = v.id
    where v.vendeur = auth.uid() and v.vendue_le > now() - interval '7 days'
    order by v.vendue_le desc limit 50) x $function$
;
CREATE OR REPLACE FUNCTION prive.receptions(point uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', e.id, 'reference', e.reference, 'date_envoi', e.date_envoi,
    'lignes', (
      select jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.nom,
        'par_unite', m.suivi = 'unite', 'attendue', l.quantite, 'recue', l.recue,
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id))
        order by m.cree_le, lower(m.marque || ' ' || m.nom), m.id)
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
        'nom', (select m.nom from public.modele m where m.id = s.modele)) order by s.cree_le, s.code), '[]')
      from public.signalement s where s.envoi = e.id)
    ) order by e.date_envoi, e.reference), '[]')
  from public.envoi e where e.point_de_vente = point and e.statut = 'attendu' $function$
;
CREATE OR REPLACE FUNCTION prive.stock_sans_fiche(point uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with presente as (
    select u.id, u.code, u.modele, u.statut, u.statut_le
    from public.unite u join public.envoi e on e.id = u.envoi where e.point_de_vente = point)
  select jsonb_build_object('devise', d.code, 'decimales', d.decimales,
    'modeles', (
      select coalesce(jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.nom, 'marque', m.marque, 'description', m.description,
        'par_unite', m.suivi = 'unite', 'photo', m.photo, 'prix', prive.prix_local(m.id, d.code), 'seuil', m.seuil_alerte,
        'categorie', (select coalesce(p.nom || ' / ', '') || c.nom
          from public.categorie c left join public.categorie p on p.id = c.parent where c.id = m.categorie),
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id),
        'quantite', coalesce((select s.quantite from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id), 0),
        'telephones', (select coalesce(jsonb_agg(jsonb_build_object('code', u.code, 'imeis',
            (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
            order by u.code), '[]')
          from presente u where u.modele = m.id and u.statut = 'en_stock'))
        order by m.cree_le, lower(m.marque || ' ' || m.nom), m.id), '[]')
      from public.modele m
      where exists (select from presente u where u.modele = m.id and u.statut = 'en_stock')
        or exists (select from public.stock_accessoire s
          where s.point_de_vente = point and s.modele = m.id and s.quantite > 0)
        or exists (select from public.ligne_envoi l join public.envoi e on e.id = l.envoi
          where l.modele = m.id and e.point_de_vente = point and e.statut = 'attendu')
        or exists (select from public.ligne_vente l join public.vente v on v.id = l.vente
          where l.modele = m.id and v.point_de_vente = point and v.vendue_le > now() - interval '2 days')
        or (m.seuil_alerte is not null
          and exists (select from prive.stock_point s where s.point_de_vente = point and s.modele = m.id))),
    -- Pour dire « déjà vendu » plutôt que « inconnu ».
    'vendus', (select coalesce(jsonb_agg(u.code), '[]') from presente u
      where u.statut = 'vendu' and u.statut_le > now() - interval '90 days'))
  from public.point_de_vente p join public.devise d on d.code = p.devise where p.id = point $function$
;
