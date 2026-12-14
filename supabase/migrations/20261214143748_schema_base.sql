-- Report Propaganda Adv — schema base (BOZZA v0, vedi docs/SPECIFICA.md §5)
-- Accesso previsto solo con la service role key (n8n): RLS attiva su tutte le tabelle, nessuna policy.
-- Nessun campo telefono: da Apollo si estraggono solo email (regola di progetto).

create table public.clients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  domain text not null check (domain = lower(domain) and domain !~ '^www\.'),
  sender_email text not null,
  dry_run boolean not null default true,
  daily_send_limit integer not null default 30 check (daily_send_limit >= 0),
  apollo_weekly_credit_cap integer not null default 0 check (apollo_weekly_credit_cap >= 0),
  apollo_credit_cost_eur numeric(10,4) check (apollo_credit_cost_eur >= 0),
  apollo_weekly_budget_eur numeric(10,2) check (apollo_weekly_budget_eur >= 0),
  target_roles text[] not null default '{}',
  calendly_url text,
  drive_folder_id text,
  report_recipients text[] not null default '{}',
  report_anchor_date date check (report_anchor_date is null or extract(isodow from report_anchor_date) = 1),
  report_interval_days integer not null default 28 check (report_interval_days > 0),
  timezone text not null default 'Europe/Rome',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on column public.clients.dry_run is 'true = nessuna email reale. Si toglie solo dopo l''ok esplicito al punto di stop.';
comment on column public.clients.target_roles is 'Ruoli (job title) richiesti dal cliente: solo contatti con questi ruoli.';
comment on column public.clients.report_anchor_date is 'Primo lunedì di invio del report; i successivi ogni report_interval_days.';

create table public.brand_profiles (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  version integer not null check (version >= 1),
  tone_of_voice text not null,
  value_proposition text,
  do_say text,
  dont_say text,
  language text not null default 'it',
  is_current boolean not null default true,
  created_at timestamptz not null default now(),
  unique (client_id, version)
);
create unique index brand_profiles_one_current on public.brand_profiles (client_id) where is_current;

create table public.brand_materials (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  kind text not null check (kind in ('email_passata','brochure','sito','altro')),
  title text not null,
  content_text text,
  drive_file_id text,
  created_at timestamptz not null default now()
);

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  domain text not null check (domain = lower(domain) and domain !~ '^www\.'),
  name_raw text,
  apollo_organization_id text,
  status text not null default 'nuova' check (status in ('nuova','contattata','risposto','appuntamento','escluso')),
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  last_contacted_at timestamptz,
  unique (client_id, domain)
);

create table public.radar_visits (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete cascade,
  external_id text, -- [DA VERIFICARE] se Lead Radar fornisce un id univoco per visita
  visited_at timestamptz not null,
  pages jsonb not null default '[]',
  raw_payload jsonb,
  created_at timestamptz not null default now()
);
create unique index radar_visits_external on public.radar_visits (client_id, external_id) where external_id is not null;

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete cascade,
  apollo_person_id text,
  full_name text,
  job_title text,
  email text not null check (email = lower(email)),
  email_status text,
  credits_used integer not null default 0 check (credits_used >= 0),
  found_at timestamptz not null default now(),
  unique (client_id, email)
);

create table public.sequences (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete cascade,
  contact_id uuid not null references public.contacts(id) on delete cascade,
  cycle_no integer not null default 1 check (cycle_no >= 1),
  status text not null default 'attiva' check (status in ('attiva','conclusa','interrotta')),
  stop_reason text,
  started_at timestamptz not null default now(),
  unique (contact_id, cycle_no)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  sequence_id uuid not null references public.sequences(id) on delete cascade,
  step smallint not null check (step in (0,1,2,3)), -- 0 = prima email, 1 = +7, 2 = +21, 3 = +28
  scheduled_for date not null,
  sent_at timestamptz,
  status text not null default 'pianificata' check (status in ('pianificata','dry_run','inviata','annullata','errore')),
  subject text,
  body text,
  brand_profile_id uuid references public.brand_profiles(id),
  prompt_version text,
  gmail_message_id text,
  gmail_thread_id text,
  error_detail text,
  created_at timestamptz not null default now(),
  unique (sequence_id, step),
  check (status <> 'inviata' or sent_at is not null)
);

create table public.events (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  message_id uuid references public.messages(id) on delete set null,
  contact_id uuid references public.contacts(id) on delete set null,
  kind text not null check (kind in ('risposta','rimbalzo','disiscrizione','appuntamento')),
  occurred_at timestamptz not null default now(),
  detail jsonb
);

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  company_id uuid references public.companies(id) on delete set null,
  contact_id uuid references public.contacts(id) on delete set null,
  calendly_event_uri text unique, -- [DA VERIFICARE] formato e campi su documentazione Calendly
  starts_at timestamptz,
  status text not null default 'prenotato' check (status in ('prenotato','annullato','svolto')),
  created_at timestamptz not null default now()
);

create table public.optouts (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  email text check (email is null or email = lower(email)),
  domain text check (domain is null or domain = lower(domain)),
  created_at timestamptz not null default now(),
  check (email is not null or domain is not null),
  unique (client_id, email),
  unique (client_id, domain)
);

create table public.apollo_credit_log (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  company_id uuid references public.companies(id) on delete set null,
  occurred_at timestamptz not null default now(),
  action text not null,
  credits integer not null check (credits >= 0)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete cascade,
  period_start date not null,
  period_end date not null check (period_end >= period_start),
  status text not null default 'generato' check (status in ('generato','inviato','errore')),
  kpi jsonb, -- fotografia dei numeri al momento della generazione
  pdf_drive_file_id text, -- il PDF resta sempre scaricabile dall'admin
  sent_at timestamptz,
  error_detail text,
  created_at timestamptz not null default now(),
  unique (client_id, period_start, period_end)
);

create table public.run_logs (
  id uuid primary key default gen_random_uuid(),
  workflow text not null,
  client_id uuid references public.clients(id) on delete set null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  status text not null default 'in_corso' check (status in ('in_corso','ok','errore')),
  detail jsonb
);

-- Indici sulle chiavi esterne e sulle ricerche frequenti
create index on public.radar_visits (client_id, visited_at);
create index on public.radar_visits (company_id);
create index on public.contacts (company_id);
create index on public.sequences (client_id, status);
create index on public.messages (client_id, status, scheduled_for);
create index on public.messages (sequence_id);
create index on public.events (client_id, occurred_at);
create index on public.apollo_credit_log (client_id, occurred_at);
create index on public.appointments (client_id, created_at);

-- updated_at automatico sui clienti
create function public.set_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;
create trigger clients_updated_at before update on public.clients
  for each row execute function public.set_updated_at();

-- Rete di sicurezza: con dry_run attivo non si può registrare un messaggio come inviato.
create function public.guard_dry_run() returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = 'inviata'
     and exists (select 1 from public.clients c where c.id = new.client_id and c.dry_run) then
    raise exception 'dry_run attivo per il cliente %: invio reale non consentito', new.client_id;
  end if;
  return new;
end $$;
create trigger messages_guard_dry_run before insert or update on public.messages
  for each row execute function public.guard_dry_run();

-- RLS attiva, nessuna policy: accesso solo con service role
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;
