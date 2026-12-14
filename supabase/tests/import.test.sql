\set ON_ERROR_STOP on
begin;
update public.clients set leadradar_account = 'SS-test' where id = '00000000-0000-0000-0000-00000000c001';

do $$
declare
  cid constant uuid := '00000000-0000-0000-0000-00000000c001';
  rows jsonb := '[
    {"name_raw":"Rossi Impianti S.r.l.","name_key":"rossi impianti","vat_number":"00855260394","domain":"rossi.example","visits":1,"pages_viewed":3,"avg_session_seconds":16,"profile":{"citta":"Faenza"}},
    {"name_raw":"Solo Nome SPA","name_key":"solo nome","visits":2,"pages_viewed":5,"avg_session_seconds":40,"profile":{}},
    {"name_raw":"azienda1 srl","name_key":"azienda1","domain":"azienda1.example","visits":1,"pages_viewed":1,"avg_session_seconds":5,"profile":{"regione":"Lazio"}}
  ]';
  res jsonb; n0 int; n1 int;
begin
  select count(*) into n0 from public.companies;
  -- prova: restituisce i conteggi ma non scrive
  res := public.fn_import_report(cid, 'SS-test', date '2026-11-14', date '2026-12-14', rows, false);
  assert (res->>'applicato')::boolean = false and (res->>'aziende_nuove')::int = 2 and (res->>'aziende_esistenti')::int = 1, 'prova: ' || res;
  select count(*) into n1 from public.companies;
  assert n1 = n0, 'la prova non deve scrivere';
  assert (select count(*) from public.radar_visits where period_from = date '2026-11-14') = 0, 'la prova non deve scrivere visite';
  assert (select count(*) from public.run_logs where workflow = 'import_lead_radar') = 0, 'la prova non deve lasciare log';

  -- applicazione
  res := public.fn_import_report(cid, 'SS-test', date '2026-11-14', date '2026-12-14', rows, true);
  assert (res->>'aziende_nuove')::int = 2 and (res->>'visite_nuove')::int = 3, 'apply: ' || res;
  assert (select count(*) from public.companies) = n0 + 2;
  assert (select profile->>'regione' from public.companies where domain = 'azienda1.example') = 'Lazio', 'profilo aggiornato';
  assert (select count(*) from public.run_logs where workflow = 'import_lead_radar') = 1, 'log mancante';

  -- stesso file due volte: nessun duplicato
  res := public.fn_import_report(cid, 'SS-test', date '2026-11-14', date '2026-12-14', rows, true);
  assert (res->>'aziende_nuove')::int = 0 and (res->>'visite_nuove')::int = 0 and (res->>'visite_gia_presenti')::int = 3, 'reimport: ' || res;
  assert (select count(*) from public.companies) = n0 + 2, 'doppioni dopo il reimport';

  -- periodo successivo: stessa azienda, nuova visita; il nome normalizzato abbina "Solo Nome" e il dominio arricchisce
  res := public.fn_import_report(cid, 'SS-test', date '2026-12-15', date '2026-12-21',
    '[{"name_raw":"SOLO NOME S.p.A.","name_key":"solo nome","domain":"solonome.example","visits":1,"pages_viewed":2,"avg_session_seconds":9}]', true);
  assert (res->>'aziende_nuove')::int = 0 and (res->>'aziende_esistenti')::int = 1 and (res->>'visite_nuove')::int = 1, 'periodo 2: ' || res;
  assert (select domain from public.companies where name_key = 'solo nome') = 'solonome.example', 'dominio non aggiunto';

  -- la partita IVA prevale sul nome
  res := public.fn_import_report(cid, 'SS-test', date '2026-12-22', date '2026-12-28',
    '[{"name_raw":"Rossi Impianti Group","name_key":"rossi impianti group","vat_number":"00855260394","visits":1,"pages_viewed":1,"avg_session_seconds":1}]', true);
  assert (res->>'aziende_nuove')::int = 0, 'P.IVA deve abbinare: ' || res;

  -- il dominio già usato da un'altra azienda non provoca errori né viene copiato
  res := public.fn_import_report(cid, 'SS-test', date '2026-12-29', date '2027-01-04',
    '[{"name_raw":"Solo Nome SPA","name_key":"solo nome","domain":"rossi.example","visits":1,"pages_viewed":1,"avg_session_seconds":1}]', true);
  assert (select domain from public.companies where name_key = 'solo nome') = 'solonome.example';

  -- account sbagliato, periodo invalido, payload non array
  begin perform public.fn_import_report(cid, 'SS-altro', date '2026-11-14', date '2026-12-14', rows, true);
    raise exception 'ATTESO errore account'; exception when raise_exception then if sqlerrm like 'ATTESO%' then raise; end if; end;
  begin perform public.fn_import_report(cid, 'SS-test', date '2026-12-14', date '2026-11-14', rows, true);
    raise exception 'ATTESO errore periodo'; exception when raise_exception then if sqlerrm like 'ATTESO%' then raise; end if; end;
  begin perform public.fn_import_report(cid, 'SS-test', date '2026-11-14', date '2026-12-14', '{}'::jsonb, true);
    raise exception 'ATTESO errore array'; exception when raise_exception then if sqlerrm like 'ATTESO%' then raise; end if; end;
end $$;
rollback;
\echo 'TEST import OK'
