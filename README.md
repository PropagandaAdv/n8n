# Report Propaganda Adv

Workflow n8n multi-cliente: **Lead Radar → Apollo → Gmail → Calendly → Report ogni 28 giorni**.

Stato: **Fase 1 in corso** (database, viste KPI, utilità e test). Nessun workflow n8n ancora creato, nessuna migrazione applicata a Supabase.

- Specifica (bozza da approvare): [`docs/SPECIFICA.md`](docs/SPECIFICA.md)
- Migrazioni: `supabase/migrations/` · dati finti: `supabase/seed.sql`, `fixtures/`
- Utilità: `src/` (festivi italiani, date dei follow-up con slittamento, normalizzazione di dominio e ragione sociale)

## Test

```bash
npm test          # utilità JavaScript
npm run test:sql  # migrazioni + seed + test SQL su un Postgres temporaneo (non tocca Supabase)
```

## Regole da ricordare

- Ogni cliente nasce con `dry_run = true`: nessuna email reale prima dell'ok esplicito.
- Nessun segreto nel repo, nei workflow o nel database.
- Da Apollo si estraggono solo email, mai telefoni.
