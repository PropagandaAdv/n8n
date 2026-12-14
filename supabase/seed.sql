-- Dati fittizi per sviluppo e test. Nessun dato reale. Domini .example (RFC 2606).
-- Il cliente demo resta in dry_run.

insert into public.clients (id, name, domain, sender_email, dry_run, daily_send_limit, apollo_weekly_credit_cap,
  apollo_credit_cost_eur, apollo_weekly_budget_eur, target_roles, report_recipients, report_anchor_date)
values ('00000000-0000-0000-0000-00000000c001', 'Cliente Demo S.r.l.', 'cliente-demo.example', 'demo@cliente-demo.example',
  true, 30, 50, 0.20, 8.00, array['Titolare','Responsabile Marketing'], array['report@cliente-demo.example'], date '2026-12-21');

insert into public.brand_profiles (client_id, version, tone_of_voice, value_proposition, do_say, dont_say)
values ('00000000-0000-0000-0000-00000000c001', 1, 'Diretto, cordiale, dare del Lei.', 'Impianti su misura per PMI.', 'Concretezza, tempi chiari.', 'Superlativi, promesse generiche.');

insert into public.companies (id, client_id, domain, name_raw, first_seen_at, last_seen_at)
select ('00000000-0000-0000-0000-0000000c01' || lpad(g::text, 2, '0'))::uuid,
  '00000000-0000-0000-0000-00000000c001',
  'azienda' || g || '.example', 'Azienda Finta ' || g || ' S.r.l.',
  timestamptz '2026-12-07 09:00+01' + (g || ' hours')::interval,
  timestamptz '2026-12-07 09:00+01' + (g || ' hours')::interval
from generate_series(1, 10) g;

insert into public.radar_visits (client_id, company_id, external_id, visited_at, pages)
select '00000000-0000-0000-0000-00000000c001', id, 'seed-' || domain, first_seen_at, '["/","/servizi"]'::jsonb
from public.companies;

-- Contatti per le prime 6 aziende
insert into public.contacts (id, client_id, company_id, full_name, job_title, email, email_status, credits_used, found_at)
select ('00000000-0000-0000-0000-0000000d01' || lpad(g::text, 2, '0'))::uuid,
  '00000000-0000-0000-0000-00000000c001',
  ('00000000-0000-0000-0000-0000000c01' || lpad(g::text, 2, '0'))::uuid,
  'Contatto Finto ' || g, 'Titolare', 'contatto' || g || '@azienda' || g || '.example', 'verified', 1,
  timestamptz '2026-12-08 10:00+01'
from generate_series(1, 6) g;

insert into public.apollo_credit_log (client_id, company_id, occurred_at, action, credits)
select client_id, company_id, found_at, 'email_reveal', 1 from public.contacts;

insert into public.sequences (id, client_id, company_id, contact_id)
select ('00000000-0000-0000-0000-0000000e01' || lpad(row_number() over ()::text, 2, '0'))::uuid, client_id, company_id, id
from public.contacts;

-- Prima email in dry_run per le sequenze 1-4, pianificata per 5-6
insert into public.messages (client_id, sequence_id, step, scheduled_for, status, subject, body)
select s.client_id, s.id, 0, date '2026-12-09',
  case when row_number() over (order by s.id) <= 4 then 'dry_run' else 'pianificata' end,
  'Oggetto di prova', 'Corpo di prova (anteprima, non inviato).'
from public.sequences s;
