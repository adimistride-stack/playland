-- Le code interne d'un téléphone s'écrit ST-1021, comme sur la maquette. Les étiquettes PL déjà
-- imprimées restent valables.
alter table public.etiquette drop constraint etiquette_code_check;
alter table public.etiquette add constraint etiquette_code_check
  check (code ~ '^(PL[0-9A-HJKMNP-TV-Z]{8}|ST-[0-9]{4,8})$');

create sequence prive.numero_etiquette start 3001;

create or replace function prive.code_aleatoire(prefixe text) returns text
  language plpgsql volatile set search_path = '' as $$
begin
  if prefixe = 'PL' then
    return 'ST-' || nextval('prive.numero_etiquette');
  end if;
  return (select prefixe || string_agg(substr('0123456789ABCDEFGHJKMNPQRSTVWXYZ', get_byte(a.octets, i) % 32 + 1, 1), '')
    from (select uuid_send(gen_random_uuid()) as octets) a
    cross join unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) as i);
end $$;
