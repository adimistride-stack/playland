-- Le code interne porte un tiret (ST-1021) que la saisie peut omettre.
create or replace function public.chercher_telephone(recherche text) returns jsonb
  language plpgsql stable security definer set search_path = '' as $$
declare
  cherche text := upper(regexp_replace(coalesce(recherche, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  perform prive.exiger_administrateur();
  if length(cherche) < 4 then
    return '[]';
  end if;
  return (
    select coalesce(jsonb_agg(x.telephone order by x.code), '[]')
    from (select u.code, jsonb_build_object('code', u.code, 'modele_id', m.id, 'modele', m.nom,
        'description', m.description, 'photo', m.photo,
        'point_id', pv.id, 'point', pv.nom, 'envoi', e.id, 'reference', e.reference, 'statut', u.statut,
        'etiquette_le', (select p.cree_le from public.etiquette t join public.planche p on p.id = t.planche
          where t.code = u.code),
        'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id),
        'statuts', (select jsonb_agg(jsonb_build_object('statut', s.statut, 'le', s.le,
              'reference', v.reference, 'point', w.nom) order by s.id desc)
          from public.statut_telephone s
            join public.envoi v on v.id = coalesce(s.envoi, u.envoi)
            join public.point_de_vente w on w.id = v.point_de_vente
          where s.unite = u.id)) as telephone
      from public.unite u
        join public.modele m on m.id = u.modele
        join public.envoi e on e.id = u.envoi
        join public.point_de_vente pv on pv.id = e.point_de_vente
      where replace(u.code, '-', '') like '%' || cherche || '%'
        or exists (select from public.imei i where i.unite = u.id and i.numero like '%' || cherche || '%')
      order by u.code limit 20) x);
end $$;
