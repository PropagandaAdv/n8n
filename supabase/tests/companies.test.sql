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
