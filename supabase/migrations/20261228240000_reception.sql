-- F16 : ce qui est reçu d'un modèle suivi par quantité. Les téléphones se comptent dans unite.
alter table public.ligne_envoi add column recue integer not null default 0 check (recue >= 0);
alter table public.unite add column au_depart boolean not null default true;
comment on column public.unite.au_depart is 'Faux pour un téléphone entré dans le suivi à la réception.';

-- Recevoir ne touche pas à la quantité attendue : un surplus reste possible, l'écart se verra.
drop trigger scannes_gardes on public.ligne_envoi;
create trigger scannes_gardes before update of quantite or delete on public.ligne_envoi
  for each row execute function prive.scannes_gardes();

create table public.stock_accessoire (
  point_de_vente uuid not null references public.point_de_vente,
  modele uuid not null references public.modele,
  quantite integer not null check (quantite >= 0),
  primary key (point_de_vente, modele)
);
create index stock_accessoire_modele on public.stock_accessoire (modele);

-- F56 : quinze chiffres, dont le dernier contrôle les autres (clé de Luhn).
create function prive.imei_valide(numero text) returns boolean
  language sql immutable set search_path = '' as $$
  select case when numero ~ '^[0-9]{15}$' then (
    select sum(case when i % 2 = 0 then chiffre * 2 / 10 + chiffre * 2 % 10 else chiffre end) % 10 = 0
    from (select i, substr(numero, i, 1)::integer as chiffre from generate_series(1, 15) as i) c)
  else false end $$;

create table public.imei (
  numero text primary key check (prive.imei_valide(numero)),
  unite uuid not null references public.unite on delete cascade
);
create index imei_unite on public.imei (unite);

alter table public.stock_accessoire enable row level security;
alter table public.imei enable row level security;
grant select on public.stock_accessoire, public.imei to authenticated;
create policy stock_accessoire_lecture on public.stock_accessoire for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');
create policy imei_lecture on public.imei for select to authenticated
  using ((select prive.role_courant()) = 'administrateur');

-- Verrouille l'envoi : deux vendeurs qui reçoivent ensemble passent l'un après l'autre.
create function prive.exiger_attendu(envoi uuid, point uuid) returns void
  language plpgsql set search_path = '' as $$
begin
  perform from public.envoi e where e.id = exiger_attendu.envoi and e.point_de_vente = point
    and e.statut = 'attendu' for update;
  if not found then
    raise exception 'Cet envoi n''est pas attendu dans votre point de vente.';
  end if;
end $$;

-- F16, F17 : `modele` ne sert qu'aux étiquettes préparées à l'avance.
create function prive.recevoir_telephone(envoi uuid, code text, modele uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
declare
  etiquette record;
  porteur public.unite;
  choisi uuid;
begin
  select e.modele, p.envoi into etiquette from public.etiquette e join public.planche p on p.id = e.planche
    where e.code = recevoir_telephone.code for update of e;
  if not found then
    raise exception 'Étiquette inconnue : %.', left(recevoir_telephone.code, 48);
  end if;
  select * into porteur from public.unite u where u.code = recevoir_telephone.code;
  if found then
    if porteur.envoi <> recevoir_telephone.envoi then
      raise exception 'Le téléphone % appartient à un autre envoi.', recevoir_telephone.code;
    end if;
    if porteur.statut <> 'en_transit' then
      raise exception 'Le téléphone % est déjà réceptionné.', recevoir_telephone.code;
    end if;
    update public.unite u set statut = 'en_stock', statut_le = now() where u.id = porteur.id;
  else
    if etiquette.envoi <> recevoir_telephone.envoi then
      raise exception 'L''étiquette % est préparée pour un autre envoi.', recevoir_telephone.code;
    end if;
    choisi := coalesce(etiquette.modele, recevoir_telephone.modele);
    if not exists (select from public.ligne_envoi l join public.modele m on m.id = l.modele
        where l.envoi = recevoir_telephone.envoi and l.modele = choisi and m.suivi = 'unite') then
      raise exception 'Le modèle du téléphone % ne figure pas dans cet envoi.', recevoir_telephone.code;
    end if;
    insert into public.unite (code, modele, envoi, statut, au_depart)
      values (recevoir_telephone.code, choisi, recevoir_telephone.envoi, 'en_stock', false)
      returning * into porteur;
  end if;
  insert into public.historique (auteur, action, cible) values (auth.uid(), 'téléphone reçu', porteur.id);
end $$;

-- Un scan fait par erreur : le téléphone redevient en transit, ou quitte le suivi s'il y était entré
-- à la réception. Son étiquette peut alors resservir.
create function prive.annuler_reception(envoi uuid, code text) returns void
  language plpgsql set search_path = '' as $$
declare
  recue public.unite;
begin
  select * into recue from public.unite u
    where u.envoi = annuler_reception.envoi and u.code = annuler_reception.code and u.statut = 'en_stock';
  if not found then
    raise exception 'Le téléphone % n''est pas en stock dans cet envoi.', left(annuler_reception.code, 48);
  end if;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'réception annulée', recue.id, to_jsonb(recue));
  if recue.au_depart then
    update public.unite u set statut = 'en_transit', statut_le = now() where u.id = recue.id;
  else
    delete from public.unite u where u.id = recue.id;
  end if;
end $$;

-- `quantite` s'ajoute à ce qui est déjà reçu ; négative, elle corrige une erreur de saisie.
create function prive.recevoir_accessoires(envoi uuid, modele uuid, quantite integer, point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
declare
  ligne record;
begin
  select l.id, l.recue into ligne from public.ligne_envoi l join public.modele m on m.id = l.modele
    where l.envoi = recevoir_accessoires.envoi and l.modele = recevoir_accessoires.modele and m.suivi = 'quantite';
  if not found then
    raise exception 'Cet accessoire ne figure pas dans cet envoi.';
  end if;
  if ligne.recue + recevoir_accessoires.quantite not between 0 and 99999 then
    raise exception 'La quantité reçue n''est pas valable.';
  end if;
  update public.ligne_envoi l set recue = l.recue + recevoir_accessoires.quantite where l.id = ligne.id;
  insert into public.stock_accessoire (point_de_vente, modele, quantite) values (point, recevoir_accessoires.modele, 0)
    on conflict do nothing;
  update public.stock_accessoire s set quantite = s.quantite + recevoir_accessoires.quantite
    where s.point_de_vente = point and s.modele = recevoir_accessoires.modele;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'accessoires reçus', ligne.id, jsonb_build_object('recue', ligne.recue));
end $$;

-- F56 : remplace les IMEI d'un téléphone, deux au plus pour un double SIM.
create function prive.enregistrer_imeis(code text, imeis text[], point uuid) returns void
  language plpgsql set search_path = '' as $$
#variable_conflict use_column
declare
  porteur uuid;
  avant jsonb;
  pris text;
begin
  select u.id into porteur from public.unite u join public.envoi e on e.id = u.envoi
    where u.code = enregistrer_imeis.code and e.point_de_vente = point for update of u;
  if not found then
    raise exception 'Le téléphone % n''est pas dans votre point de vente.', left(enregistrer_imeis.code, 48);
  end if;
  if cardinality(imeis) > 2 or exists (select from unnest(imeis) n where prive.imei_valide(n) is not true) then
    raise exception 'Un téléphone a deux IMEI au plus, de 15 chiffres.';
  end if;
  select min(i.numero) into pris from public.imei i where i.numero = any (imeis) and i.unite <> porteur;
  if pris is not null then
    raise exception 'L''IMEI % est déjà celui d''un autre téléphone.', pris;
  end if;
  select coalesce(jsonb_agg(i.numero order by i.numero), '[]') into avant from public.imei i where i.unite = porteur;
  delete from public.imei i where i.unite = porteur;
  insert into public.imei (numero, unite) select distinct n, porteur from unnest(imeis) n;
  insert into public.historique (auteur, action, cible, avant)
    values (auth.uid(), 'IMEI enregistrés', porteur, avant);
end $$;

-- Ce qu'un téléphone de vendeur garde pour travailler sans Internet. Aucun coût n'y figure.
create function prive.receptions(point uuid) returns jsonb
  language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', e.id, 'reference', e.reference, 'date_envoi', e.date_envoi,
    'lignes', (
      select jsonb_agg(jsonb_build_object('modele', m.id, 'nom', m.marque || ' ' || m.nom,
        'par_unite', m.suivi = 'unite', 'attendue', l.quantite, 'recue', l.recue,
        'codes', (select coalesce(jsonb_agg(upper(c.code)), '[]') from public.code_barres c where c.modele = m.id))
        order by lower(m.marque || ' ' || m.nom), m.id)
      from public.ligne_envoi l join public.modele m on m.id = l.modele where l.envoi = e.id),
    'telephones', (
      select coalesce(jsonb_agg(t.telephone), '[]') from (
        select jsonb_build_object('code', u.code, 'modele', u.modele, 'recu', u.statut <> 'en_transit',
          'libre', not u.au_depart and x.modele is null,
          'imeis', (select coalesce(jsonb_agg(i.numero order by i.numero), '[]') from public.imei i where i.unite = u.id))
        from public.unite u join public.etiquette x on x.code = u.code where u.envoi = e.id
        union all
        select jsonb_build_object('code', x.code, 'modele', x.modele, 'recu', false, 'libre', false, 'imeis', '[]'::jsonb)
        from public.planche p join public.etiquette x on x.planche = p.id
        where p.envoi = e.id and not exists (select from public.unite u where u.code = x.code)
      ) as t (telephone))
    ) order by e.date_envoi, e.reference), '[]')
  from public.envoi e where e.point_de_vente = point and e.statut = 'attendu' $$;
