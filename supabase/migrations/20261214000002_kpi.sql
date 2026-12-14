-- KPI e viste operative (BOZZA v0, vedi docs/SPECIFICA.md §7). Definizioni da confermare.

-- Tetto crediti settimanale effettivo: il minore tra il tetto in crediti e il budget in euro / costo per credito.
create function public.fn_credit_cap_effettivo(c public.clients) returns integer
language sql immutable as $$
  select case
    when c.apollo_weekly_budget_eur is not null and c.apollo_credit_cost_eur > 0
      then least(c.apollo_weekly_credit_cap, floor(c.apollo_weekly_budget_eur / c.apollo_credit_cost_eur)::integer)
    else c.apollo_weekly_credit_cap
  end
$$;

-- KPI di un cliente in un periodo (estremi inclusi, giorni calcolati nel fuso orario del cliente).
create function public.fn_kpi(p_client uuid, p_from date, p_to date)
returns table (
  client_id uuid, periodo_dal date, periodo_al date,
  aziende_rilevate bigint, contatti_trovati bigint, email_inviate bigint,
  contatti_raggiunti bigint, aziende_contattate bigint,
  risposte bigint, appuntamenti bigint,
  tasso_risposta numeric, tasso_appuntamento numeric
)
language sql stable as $$
  with c as (select id, timezone from public.clients where id = p_client),
  vis as (
    select count(distinct v.company_id) n from public.radar_visits v, c
    where v.client_id = c.id and (v.visited_at at time zone c.timezone)::date between p_from and p_to),
  con as (
    select count(*) n from public.contacts k, c
    where k.client_id = c.id and (k.found_at at time zone c.timezone)::date between p_from and p_to),
  snt as (
    select count(*) n, count(distinct s.contact_id) contatti, count(distinct s.company_id) aziende
    from public.messages m join public.sequences s on s.id = m.sequence_id, c
    where m.client_id = c.id and m.status = 'inviata'
      and (m.sent_at at time zone c.timezone)::date between p_from and p_to),
  rsp as (
    select count(distinct e.contact_id) n from public.events e, c
    where e.client_id = c.id and e.kind = 'risposta'
      and (e.occurred_at at time zone c.timezone)::date between p_from and p_to),
  app as (
    select count(*) n from public.appointments a, c
    where a.client_id = c.id and a.status <> 'annullato'
      and (a.created_at at time zone c.timezone)::date between p_from and p_to)
  select c.id, p_from, p_to,
    vis.n, con.n, snt.n, snt.contatti, snt.aziende, rsp.n, app.n,
    round(rsp.n::numeric / nullif(snt.contatti, 0), 4),
    round(app.n::numeric / nullif(snt.aziende, 0), 4)
  from c, vis, con, snt, rsp, app
$$;

-- Ultimi 28 giorni (fino a ieri) per ogni cliente attivo.
create view public.v_kpi_ultimi_28_giorni as
select k.*
from public.clients c
cross join lateral public.fn_kpi(
  c.id,
  (now() at time zone c.timezone)::date - 28,
  (now() at time zone c.timezone)::date - 1) k
where c.active;

-- Invii di oggi rispetto al limite giornaliero.
create view public.v_invii_oggi as
select c.id as client_id, c.name, c.dry_run, c.daily_send_limit as limite,
  count(m.id) filter (where m.status in ('inviata','dry_run')) as gestiti_oggi,
  greatest(c.daily_send_limit - count(m.id) filter (where m.status in ('inviata','dry_run')), 0) as residuo
from public.clients c
left join public.messages m on m.client_id = c.id
  and (coalesce(m.sent_at, m.created_at) at time zone c.timezone)::date = (now() at time zone c.timezone)::date
where c.active
group by c.id;

-- Crediti Apollo della settimana corrente (lunedì-domenica) rispetto al tetto effettivo.
create view public.v_crediti_settimana as
select c.id as client_id, c.name,
  public.fn_credit_cap_effettivo(c) as tetto,
  coalesce(sum(l.credits), 0)::integer as usati,
  greatest(public.fn_credit_cap_effettivo(c) - coalesce(sum(l.credits), 0), 0)::integer as residuo
from public.clients c
left join public.apollo_credit_log l on l.client_id = c.id
  and (l.occurred_at at time zone c.timezone)::date >= date_trunc('week', (now() at time zone c.timezone))::date
where c.active
group by c.id;

-- Messaggi da processare oggi: pianificati, sequenza attiva, nessun opt-out.
create view public.v_messaggi_da_inviare as
select m.*
from public.messages m
join public.sequences s on s.id = m.sequence_id and s.status = 'attiva'
join public.contacts k on k.id = s.contact_id
join public.clients c on c.id = m.client_id and c.active
where m.status = 'pianificata'
  and m.scheduled_for <= (now() at time zone c.timezone)::date
  and not exists (
    select 1 from public.optouts o
    where o.client_id = m.client_id and (o.email = k.email or o.domain = split_part(k.email, '@', 2)));

-- Report dovuti: ultimo periodo concluso senza report generato.
-- Il report n copre [anchor + (n-1)*I, anchor + n*I - 1] e va inviato il giorno anchor + n*I (sempre di lunedì se I è multiplo di 7).
create view public.v_report_dovuti as
select x.client_id, x.name, x.periodo_dal, x.periodo_al
from (
  select c.id as client_id, c.name,
    c.report_anchor_date + (n.n - 1) * c.report_interval_days as periodo_dal,
    c.report_anchor_date + n.n * c.report_interval_days - 1 as periodo_al
  from public.clients c
  cross join lateral (
    select ((now() at time zone c.timezone)::date - c.report_anchor_date) / c.report_interval_days as n) n
  where c.active and c.report_anchor_date is not null
    and (now() at time zone c.timezone)::date >= c.report_anchor_date
) x
where not exists (
  select 1 from public.reports r
  where r.client_id = x.client_id and r.period_start = x.periodo_dal and r.period_end = x.periodo_al);

alter view public.v_kpi_ultimi_28_giorni set (security_invoker = true);
alter view public.v_invii_oggi set (security_invoker = true);
alter view public.v_crediti_settimana set (security_invoker = true);
alter view public.v_messaggi_da_inviare set (security_invoker = true);
alter view public.v_report_dovuti set (security_invoker = true);
