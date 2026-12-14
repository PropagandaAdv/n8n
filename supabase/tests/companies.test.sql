\set ON_ERROR_STOP on
begin;
do $$ begin
  -- azienda solo con nome normalizzato: ammessa
  insert into public.companies (client_id, name_key, name_raw)
    values ('00000000-0000-0000-0000-00000000c001', 'rossi impianti', 'Rossi Impianti S.r.l.');
  -- stesso nome normalizzato per lo stesso cliente: rifiutato
  begin
    insert into public.companies (client_id, name_key) values ('00000000-0000-0000-0000-00000000c001', 'rossi impianti');
    raise exception 'ATTESO errore di unicità su name_key';
  exception when unique_violation then null; end;
  -- né dominio né nome: rifiutato
  begin
    insert into public.companies (client_id, name_raw) values ('00000000-0000-0000-0000-00000000c001', 'Senza chiavi');
    raise exception 'ATTESO errore: manca la chiave';
  exception when check_violation then null; end;
  -- name_key non in minuscolo: rifiutato
  begin
    insert into public.companies (client_id, name_key) values ('00000000-0000-0000-0000-00000000c001', 'Maiuscolo');
    raise exception 'ATTESO errore: name_key non minuscolo';
  exception when check_violation then null; end;
  -- stesso nome per un altro cliente: ammesso
  insert into public.clients (id, name, domain, sender_email) values ('00000000-0000-0000-0000-00000000c002', 'Altro', 'altro.example', 'a@altro.example');
  insert into public.companies (client_id, name_key) values ('00000000-0000-0000-0000-00000000c002', 'rossi impianti');
  -- dopo il match su Apollo si aggiunge il dominio
  update public.companies set domain = 'rossi-impianti.example' where name_key = 'rossi impianti' and client_id = '00000000-0000-0000-0000-00000000c001';
end $$;
rollback;
\echo 'TEST companies OK'

begin;
do $$ declare cid uuid; begin
  -- azienda solo con partita IVA: ammessa; P.IVA malformata: rifiutata
  insert into public.companies (client_id, vat_number) values ('00000000-0000-0000-0000-00000000c001', '00855260394') returning id into cid;
  begin
    insert into public.companies (client_id, vat_number) values ('00000000-0000-0000-0000-00000000c001', 'IT00855260394');
    raise exception 'ATTESO errore: P.IVA malformata';
  exception when check_violation then null; end;
  begin
    insert into public.companies (client_id, vat_number) values ('00000000-0000-0000-0000-00000000c001', '00855260394');
    raise exception 'ATTESO errore: P.IVA duplicata';
  exception when unique_violation then null; end;
  -- stesso periodo importato due volte: rifiutato (import idempotente)
  insert into public.radar_visits (client_id, company_id, visited_at, period_from, period_to, visits, pages_viewed, avg_session_seconds)
    values ('00000000-0000-0000-0000-00000000c001', cid, timestamptz '2026-12-14 23:59+01', date '2026-11-14', date '2026-12-14', 1, 3, 16);
  begin
    insert into public.radar_visits (client_id, company_id, visited_at, period_from, period_to, visits)
      values ('00000000-0000-0000-0000-00000000c001', cid, timestamptz '2026-12-14 23:59+01', date '2026-11-14', date '2026-12-14', 1);
    raise exception 'ATTESO errore: periodo duplicato';
  exception when unique_violation then null; end;
  -- periodo al contrario: rifiutato
  begin
    insert into public.radar_visits (client_id, company_id, visited_at, period_from, period_to)
      values ('00000000-0000-0000-0000-00000000c001', cid, now(), date '2026-12-14', date '2026-11-14');
    raise exception 'ATTESO errore: periodo invertito';
  exception when check_violation then null; end;
end $$;
rollback;
\echo 'TEST report engage OK'
