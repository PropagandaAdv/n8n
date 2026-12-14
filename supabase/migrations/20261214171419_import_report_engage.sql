-- Il report di Lead Radar (ShinyStat "Engage B2B") è un riepilogo per azienda e per periodo, non un elenco di visite.
-- Chiavi di deduplica: partita IVA, poi dominio, poi nome normalizzato.
-- Telefoni, PEC, email e social del file NON vengono salvati (decisione di progetto).

alter table public.clients add column leadradar_account text;
comment on column public.clients.leadradar_account is 'Nome account del report Lead Radar (cella "Nome account"): serve a controllare che il file sia del cliente giusto.';

alter table public.companies add column vat_number text check (vat_number is null or vat_number ~ '^[0-9]{11}$');
alter table public.companies add column profile jsonb not null default '{}';
comment on column public.companies.profile is 'Dati anagrafici dal report: regione, città, provincia, CAP, indirizzo, ATECO, dipendenti, fatturato, rischio.';
create unique index companies_client_vat on public.companies (client_id, vat_number) where vat_number is not null;

alter table public.companies drop constraint companies_domain_or_name_key;
alter table public.companies add constraint companies_domain_or_name_or_vat
  check (domain is not null or name_key is not null or vat_number is not null);

-- radar_visits ora contiene una riga per azienda e per periodo di export.
alter table public.radar_visits
  add column period_from date,
  add column period_to date,
  add column visits integer check (visits is null or visits >= 0),
  add column pages_viewed integer check (pages_viewed is null or pages_viewed >= 0),
  add column avg_session_seconds integer check (avg_session_seconds is null or avg_session_seconds >= 0),
  add constraint radar_visits_period_order check (period_from is null or period_to is null or period_to >= period_from);
comment on column public.radar_visits.visited_at is 'Per i report aggregati coincide con la fine del periodo (period_to).';
create unique index radar_visits_company_period on public.radar_visits (client_id, company_id, period_from, period_to)
  where period_from is not null and period_to is not null;
