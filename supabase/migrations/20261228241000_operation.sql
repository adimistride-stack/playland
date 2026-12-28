-- F48, F55 : ce que les vendeurs font sur leur téléphone, avec ou sans Internet. L'identifiant vient
-- du téléphone : une opération envoyée deux fois ne compte qu'une fois.
create table public.operation (
  id uuid primary key,
  auteur uuid not null references public.profil,
  nature text not null,
  contenu jsonb not null,
  faite_le timestamptz not null,
  recue_le timestamptz not null default now(),
  decalage interval not null,
  horloge_decalee boolean not null
    generated always as (decalage not between interval '-10 minutes' and interval '10 minutes') stored,
  refus text
);
comment on column public.operation.faite_le is 'Heure du téléphone.';
comment on column public.operation.decalage is 'Avance de l''horloge du téléphone au moment de l''envoi.';
comment on column public.operation.refus is 'Motif, quand la base n''a pas pu appliquer l''opération.';
create index operation_auteur on public.operation (auteur);
create index operation_envoi on public.operation ((contenu ->> 'envoi'));

alter table public.operation enable row level security;
grant select on public.operation to authenticated;
create policy operation_lecture on public.operation for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

create function prive.appliquer_operation(nature text, contenu jsonb, point uuid) returns void
  language plpgsql set search_path = '' as $$
declare
  envoi uuid := contenu ->> 'envoi';
  code text := upper(btrim(contenu ->> 'code'));
begin
  if nature <> 'imeis' then
    perform prive.exiger_attendu(envoi, point);
  end if;
  case nature
    when 'telephone_recu' then
      perform prive.recevoir_telephone(envoi, code, (contenu ->> 'modele')::uuid);
    when 'reception_annulee' then
      perform prive.annuler_reception(envoi, code);
    when 'accessoires_recus' then
      perform prive.recevoir_accessoires(envoi, (contenu ->> 'modele')::uuid, (contenu ->> 'quantite')::integer, point);
    when 'imeis' then
      perform prive.enregistrer_imeis(code, array(select jsonb_array_elements_text(contenu -> 'imeis')), point);
    else
      raise exception 'Opération inconnue. Mettez l''application à jour.';
  end case;
end $$;

-- Applique les opérations dans l'ordre, puis rend l'état à jour. Un refus n'arrête pas les suivantes
-- et reste enregistré : l'administrateur le voit. Sans opération, sert de simple relecture.
create function public.synchroniser(operations jsonb, horloge timestamptz) returns jsonb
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
        perform prive.appliquer_operation(recue ->> 'nature', recue -> 'contenu', point);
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
    'receptions', prive.receptions(point));
end $$;
grant execute on function public.synchroniser(jsonb, timestamptz) to authenticated;
