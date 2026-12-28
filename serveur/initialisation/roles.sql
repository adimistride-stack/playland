\set mot_de_passe `echo "$POSTGRES_PASSWORD"`

alter user authenticator with password :'mot_de_passe';
alter user supabase_auth_admin with password :'mot_de_passe';
alter user supabase_storage_admin with password :'mot_de_passe';
