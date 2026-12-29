-- Le client retient 15 minutes (ADR-044), au lieu des 30 de départ.
alter table public.reglage alter column delai_annulation set default 15;
update public.reglage set delai_annulation = 15 where delai_annulation = 30;
