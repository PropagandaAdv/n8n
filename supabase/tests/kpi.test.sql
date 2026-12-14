-- Test SQL: tutto in una transazione, con rollback finale. Un'asserzione fallita interrompe lo script.
\set ON_ERROR_STOP on
begin;
create temp table _t (nome text);

do $$ begin
  -- 1. dry_run: un messaggio non può essere segnato come inviato
  begin
    update public.messages set status = 'inviata', sent_at = now() where status = 'dry_run';
    raise exception 'ATTESO errore dry_run, invece nessuno';
  exception when others then
    if sqlerrm not like 'dry_run attivo%' then raise; end if;
  end;
end $$;

-- 2. Vincoli di deduplica
do $$ begin
  begin
    insert into public.companies (client_id, domain) values ('00000000-0000-0000-0000-00000000c001', 'azienda1.example');
    raise exception 'ATTESO errore di unicità sul dominio';
  exception when unique_violation then null; end;
  begin
    insert into public.companies (client_id, domain) values ('00000000-0000-0000-0000-00000000c001', 'www.nuova.example');
    raise exception 'ATTESO errore: dominio con www';
  exception when check_violation then null; end;
end $$;

-- 3. Tetto crediti effettivo: min(50, floor(8.00 / 0.20)=40) = 40
do $$ declare v integer; begin
  select public.fn_credit_cap_effettivo(c) into v from public.clients c where id = '00000000-0000-0000-0000-00000000c001';
  assert v = 40, 'tetto effettivo atteso 40, trovato ' || v;
  select usati into v from public.v_crediti_settimana where client_id = '00000000-0000-0000-0000-00000000c001';
  -- i crediti del seed sono dell''8 dicembre: possono rientrare o meno nella settimana corrente
  assert v >= 0;
end $$;

-- 4. KPI: con dry_run spento, due email inviate, una risposta, un appuntamento
update public.clients set dry_run = false where id = '00000000-0000-0000-0000-00000000c001';
update public.messages set status = 'inviata', sent_at = timestamptz '2026-12-09 10:00+01'
  where sequence_id in (select id from public.sequences order by id limit 2) and step = 0;
insert into public.events (client_id, contact_id, kind, occurred_at)
  select client_id, contact_id, 'risposta', timestamptz '2026-12-10 12:00+01' from public.sequences order by id limit 1;
insert into public.appointments (client_id, status, created_at)
  values ('00000000-0000-0000-0000-00000000c001', 'prenotato', timestamptz '2026-12-11 09:00+01');

do $$ declare k record; begin
  select * into k from public.fn_kpi('00000000-0000-0000-0000-00000000c001', date '2026-12-07', date '2026-12-13');
  assert k.aziende_rilevate = 10, 'aziende_rilevate: ' || k.aziende_rilevate;
  assert k.contatti_trovati = 6, 'contatti_trovati: ' || k.contatti_trovati;
  assert k.email_inviate = 2, 'email_inviate: ' || k.email_inviate;
  assert k.contatti_raggiunti = 2 and k.aziende_contattate = 2;
  assert k.risposte = 1, 'risposte: ' || k.risposte;
  assert k.appuntamenti = 1, 'appuntamenti: ' || k.appuntamenti;
  assert k.tasso_risposta = 0.5, 'tasso_risposta: ' || k.tasso_risposta;
  assert k.tasso_appuntamento = 0.5, 'tasso_appuntamento: ' || k.tasso_appuntamento;
  -- periodo vuoto: nessuna divisione per zero
  select * into k from public.fn_kpi('00000000-0000-0000-0000-00000000c001', date '2025-01-01', date '2025-01-28');
  assert k.email_inviate = 0 and k.tasso_risposta is null, 'periodo vuoto';
end $$;

-- 5. Opt-out: il messaggio pianificato di un contatto in opt-out non compare tra quelli da inviare
update public.messages set scheduled_for = date '2020-01-01' where status = 'pianificata';
do $$ declare n1 integer; n2 integer; begin
  select count(*) into n1 from public.v_messaggi_da_inviare;
  assert n1 = 2, 'messaggi da inviare attesi 2, trovati ' || n1;
  insert into public.optouts (client_id, email) values ('00000000-0000-0000-0000-00000000c001', 'contatto5@azienda5.example');
  select count(*) into n2 from public.v_messaggi_da_inviare;
  assert n2 = 1, 'dopo opt-out atteso 1, trovato ' || n2;
end $$;

-- 6. Report dovuti: ancora 21/12/2026 (lunedì), cadenza 28 giorni
do $$ begin
  assert (select extract(isodow from report_anchor_date) from public.clients limit 1) = 1;
  begin
    update public.clients set report_anchor_date = date '2026-12-22'; -- martedì
    raise exception 'ATTESO errore: ancora non di lunedì';
  exception when check_violation then null; end;
end $$;

rollback;
\echo 'TEST SQL OK'
