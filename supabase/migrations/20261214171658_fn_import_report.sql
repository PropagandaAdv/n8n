-- Import del report Lead Radar in un'unica transazione (chiamata da n8n via RPC).
-- Abbinamento: partita IVA, poi dominio, poi nome normalizzato. Modalità prova (p_apply = false): esegue tutto e annulla.

alter table public.clients add column import_processed_folder_id text;
comment on column public.clients.import_processed_folder_id is 'Cartella Drive in cui spostare i file già importati ("Elaborati").';

create function public.fn_import_report(
  p_client_id uuid, p_account text, p_period_from date, p_period_to date,
  p_companies jsonb, p_apply boolean default false
) returns jsonb
language plpgsql set search_path = '' as $$
declare
  v_acc text; v_tz text; v_res jsonb;
  r jsonb; v_id uuid; v_vat text; v_dom text; v_key text; v_prof jsonb;
  v_end timestamptz; v_rows int; v_ins int;
  n_tot int := 0; n_new int := 0; n_old int := 0; n_vis_new int := 0; n_vis_dup int := 0;
begin
  select leadradar_account, timezone into v_acc, v_tz from public.clients where id = p_client_id;
  if not found then raise exception 'cliente % non trovato', p_client_id; end if;
  if v_acc is not null and p_account is distinct from v_acc then
    raise exception 'il file è dell''account "%" ma il cliente è collegato a "%"', p_account, v_acc;
  end if;
  if p_period_from is null or p_period_to is null or p_period_to < p_period_from then
    raise exception 'periodo non valido: % - %', p_period_from, p_period_to;
  end if;
  if jsonb_typeof(p_companies) <> 'array' then raise exception 'p_companies deve essere un array'; end if;
  v_end := ((p_period_to + 1)::timestamp at time zone v_tz) - interval '1 second';

  begin
    for r in select value from jsonb_array_elements(p_companies) loop
      n_tot := n_tot + 1;
      v_vat := nullif(r->>'vat_number', '');
      v_dom := nullif(r->>'domain', '');
      v_key := nullif(r->>'name_key', '');
      v_prof := coalesce(r->'profile', '{}'::jsonb);
      v_id := null;

      if v_vat is not null then
        select id into v_id from public.companies where client_id = p_client_id and vat_number = v_vat;
      end if;
      if v_id is null and v_dom is not null then
        select id into v_id from public.companies where client_id = p_client_id and domain = v_dom;
      end if;
      if v_id is null and v_key is not null then
        select id into v_id from public.companies
          where client_id = p_client_id and name_key = v_key
            and (vat_number is null or v_vat is null or vat_number = v_vat);
      end if;

      if v_id is null then
        insert into public.companies (client_id, domain, name_raw, name_key, vat_number, profile, first_seen_at, last_seen_at)
        values (p_client_id, v_dom, r->>'name_raw', v_key, v_vat, v_prof, v_end, v_end)
        returning id into v_id;
        n_new := n_new + 1;
      else
        update public.companies c set
          vat_number = coalesce(c.vat_number, case when v_vat is not null and not exists (
            select 1 from public.companies o where o.client_id = p_client_id and o.vat_number = v_vat) then v_vat end),
          domain = coalesce(c.domain, case when v_dom is not null and not exists (
            select 1 from public.companies o where o.client_id = p_client_id and o.domain = v_dom) then v_dom end),
          name_key = coalesce(c.name_key, case when v_key is not null and not exists (
            select 1 from public.companies o where o.client_id = p_client_id and o.name_key = v_key) then v_key end),
          profile = c.profile || v_prof,
          last_seen_at = greatest(c.last_seen_at, v_end)
        where c.id = v_id;
        n_old := n_old + 1;
      end if;

      insert into public.radar_visits (client_id, company_id, visited_at, period_from, period_to, visits, pages_viewed, avg_session_seconds)
      values (p_client_id, v_id, v_end, p_period_from, p_period_to,
        (r->>'visits')::int, (r->>'pages_viewed')::int, (r->>'avg_session_seconds')::int)
      on conflict (client_id, company_id, period_from, period_to)
        where period_from is not null and period_to is not null do nothing;
      get diagnostics v_ins = row_count;
      if v_ins = 1 then n_vis_new := n_vis_new + 1; else n_vis_dup := n_vis_dup + 1; end if;
    end loop;

    v_res := jsonb_build_object(
      'applicato', p_apply, 'righe', n_tot, 'aziende_nuove', n_new, 'aziende_esistenti', n_old,
      'visite_nuove', n_vis_new, 'visite_gia_presenti', n_vis_dup,
      'periodo_dal', p_period_from, 'periodo_al', p_period_to);
    if not p_apply then raise exception 'ANNULLA_PROVA'; end if;
  exception when raise_exception then
    if sqlerrm <> 'ANNULLA_PROVA' then raise; end if;
  end;

  if p_apply then
    insert into public.run_logs (workflow, client_id, finished_at, status, detail)
    values ('import_lead_radar', p_client_id, now(), 'ok', v_res);
  end if;
  return v_res;
end $$;

do $$ begin
  revoke execute on function public.fn_import_report(uuid, text, date, date, jsonb, boolean) from public;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function public.fn_import_report(uuid, text, date, date, jsonb, boolean) from anon, authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function public.fn_import_report(uuid, text, date, date, jsonb, boolean) to service_role;
  end if;
end $$;
