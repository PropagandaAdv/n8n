-- Import da Lead Radar senza sito web: il dominio diventa facoltativo all'inizio,
-- la chiave provvisoria di deduplica è il nome normalizzato (name_key).
-- Dopo il match su Apollo si salva il dominio, che resta la chiave definitiva.

alter table public.clients add column import_folder_id text;
comment on column public.clients.import_folder_id is 'Cartella Drive da cui leggere i CSV di Lead Radar di questo cliente.';

alter table public.companies alter column domain drop not null;
alter table public.companies
  add column name_key text check (name_key is null or (name_key = lower(name_key) and name_key <> ''));
comment on column public.companies.name_key is 'Ragione sociale normalizzata (src/company-name.mjs). Chiave provvisoria finché manca il dominio.';
alter table public.companies
  add constraint companies_domain_or_name_key check (domain is not null or name_key is not null);
create unique index companies_client_name_key on public.companies (client_id, name_key) where name_key is not null;
