-- Numéros lisibles de la maquette : V-2842, R-0124, VR-0183, INV-0042.
create sequence prive.numero_vente;
create sequence prive.numero_retour;
create sequence prive.numero_versement;
create sequence prive.numero_inventaire;

alter table public.vente add column numero integer;
alter table public.retour add column numero integer;
alter table public.versement add column numero integer;
alter table public.inventaire add column numero integer;

with n as (select id, row_number() over (order by vendue_le, id) as r from public.vente)
  update public.vente t set numero = n.r from n where t.id = n.id;
with n as (select id, row_number() over (order by retourne_le, id) as r from public.retour)
  update public.retour t set numero = n.r from n where t.id = n.id;
with n as (select id, row_number() over (order by date_versement, id) as r from public.versement)
  update public.versement t set numero = n.r from n where t.id = n.id;
with n as (select id, row_number() over (order by fait_le, id) as r from public.inventaire)
  update public.inventaire t set numero = n.r from n where t.id = n.id;

select setval('prive.numero_vente', coalesce(max(numero), 0) + 1, false) from public.vente;
select setval('prive.numero_retour', coalesce(max(numero), 0) + 1, false) from public.retour;
select setval('prive.numero_versement', coalesce(max(numero), 0) + 1, false) from public.versement;
select setval('prive.numero_inventaire', coalesce(max(numero), 0) + 1, false) from public.inventaire;

-- Les saisies passent par des fonctions qui s'exécutent au nom du propriétaire.
alter table public.vente alter column numero set not null,
  alter column numero set default nextval('prive.numero_vente');
alter table public.retour alter column numero set not null,
  alter column numero set default nextval('prive.numero_retour');
alter table public.versement alter column numero set not null,
  alter column numero set default nextval('prive.numero_versement');
alter table public.inventaire alter column numero set not null,
  alter column numero set default nextval('prive.numero_inventaire');
