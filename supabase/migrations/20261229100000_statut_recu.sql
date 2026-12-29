-- À part : une valeur ajoutée à un type ne sert qu'une fois sa transaction terminée.
alter type public.statut_envoi add value 'recu';
comment on type public.statut_envoi is
  'preparation : modifiable ; attendu : parti, en attente de réception ; recu : réception clôturée.';
