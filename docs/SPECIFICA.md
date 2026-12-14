# Report Propaganda Adv — Specifica (BOZZA v1)

Flusso: Lead Radar → Apollo → Gmail → Calendly → report ogni 28 giorni.

Stato: **bozza da approvare**. Ricostruita dalle risposte di Giovanni; la specifica originale non è disponibile.
Legenda: **[DECISO]** deciso dall'utente · **[PROPOSTA]** proposta di Claude, da confermare · **[APERTO]** serve una risposta.
Etichette tecniche: **[VERIFICATO]** / **[DA VERIFICARE]** su documentazione ufficiale. Al momento tutto ciò che riguarda API esterne è **[DA VERIFICARE]**.

## 1. Obiettivo
Sistema n8n multi-cliente per Propaganda Adv. Parte dalle aziende che hanno visitato il sito di un cliente (Lead Radar), trova i contatti su Apollo, scrive email personalizzate da Gmail, gestisce i follow-up, porta all'appuntamento (Calendly) e invia un report mensile in PDF.

## 2. Flusso
1. **Lead Radar** (fonte): elenco aziende che hanno visitato il sito del cliente. **[DECISO]**
2. **Apollo**: match azienda per ragione sociale + sito web, ricerca dei soli contatti con i ruoli richiesti dal cliente. Si estraggono **solo email, mai telefoni**. Costo: 1 credito per email **[DA VERIFICARE]**. **[DECISO]**
3. **Drive**: ogni mese, per ogni cliente, una cartella e un foglio con i contatti estratti. **[DECISO]**
4. **Generazione messaggio**: personalizzata sul sito del prospect e istruita da tone of voice, comunicazioni passate e materiali del cliente (§6). **[DECISO]**
5. **Gmail**: prima email e follow-up, dall'account `giovannib@propagandaadv.agency`. Ogni email contiene l'**opt-out**. **[DECISO]**
6. **Calendly**: prenotazione appuntamento, punto finale del flusso. **[DECISO]**
7. **Report ogni 28 giorni**: email con PDF allegato. L'admin può sempre scaricarlo (PDF su Drive + rigenerabile su richiesta), per presentarlo al cliente. Grafica coerente con l'identità di Propaganda Adv. **[DECISO]**

## 3. Regole non negoziabili
- Ogni cliente nasce con `dry_run = true`. Nessuna email reale prima dell'"ok" esplicito al punto di stop (§9). **[DECISO]**
- Nessun segreto nel repo, nei JSON dei workflow o nel DB. Le chiavi stanno nelle credenziali n8n o nelle variabili d'ambiente. **[DECISO]**
- Testi per prospect, report e README in italiano. **[DECISO]**
- Il connettore Gmail personale dell'utente non si usa per i prospect. **[DECISO]**

## 4. Regole di business
| Regola | Valore |
|---|---|
| Chiave di deduplica azienda | dominio del sito (minuscolo, senza `www.`, senza percorso), unico per cliente **[PROPOSTA]**, dipende dal punto 4 del §10 |
| Ricontatto | mai prima di 90 giorni dall'ultimo contatto e mai se ha risposto o fissato un appuntamento; il messaggio deve essere **diverso** dal precedente **[DECISO]** |
| Follow-up | +7, +21, +28 giorni dalla prima email **[DECISO]** (base di calcolo: prima email **[PROPOSTA]**) |
| Slittamento | se la data cade di sabato, domenica o festivo nazionale, passa al primo giorno lavorativo successivo **[DECISO]** |
| Festivi | solo nazionali **[DECISO]** (implementato in `src/holidays.mjs`) |
| Stop sequenza | risposta, rimbalzo, disiscrizione o appuntamento fissato **[PROPOSTA]** |
| Tetto invii giornaliero | per cliente, modificabile cliente per cliente; default 30/giorno, solo in orario lavorativo **[DECISO]** (valore default **[PROPOSTA]**) |
| Tetto crediti Apollo | per cliente e per settimana, modificabile; opzionalmente espresso in euro tramite costo per credito configurabile **[DECISO]** |
| Opt-out | obbligatorio in ogni email; via libera del consulente GDPR ottenuto **[DECISO]**. Meccanismo: link a webhook n8n con token firmato + riconoscimento di una risposta "STOP"; testo esatto della frase **[APERTO]** |
| Contatti Apollo | solo email, mai telefoni; solo ruoli indicati dal cliente (`clients.target_roles`) **[DECISO]** |

## 5. Modello dati (tutto **[PROPOSTA]**)
- `clients`: nome, dominio, mittente, `dry_run` (default true), `daily_send_limit`, `apollo_weekly_credit_cap`, `apollo_credit_cost_eur`, `calendly_url`, `drive_folder_id`, destinatari report, attivo.
- `brand_profiles`: per cliente, tone of voice, proposta di valore, cosa dire e non dire, lingua, versione.
- `brand_materials`: per cliente, tipo (email passata, brochure, sito, altro), titolo, testo, riferimento Drive.
- `companies`: cliente, dominio (unico per cliente), ragione sociale, stato, primo/ultimo avvistamento, ultimo contatto.
- `radar_visits`: cliente, azienda, data visita, pagine viste, payload grezzo, id esterno (per evitare doppioni).
- `contacts`: cliente, azienda, id persona Apollo, nome, ruolo, email, stato email, crediti usati.
- `sequences`: cliente, azienda, contatto, numero ciclo (1 = primo contatto, 2+ = ricontatto), inizio.
- `messages`: sequenza, passo (0 = prima email, 1 = +7, 2 = +21, 3 = +28), data pianificata, data invio, stato (pianificata, dry_run, inviata, annullata, errore), oggetto, corpo, id Gmail, versione del prompt.
- `events`: messaggio, tipo (risposta, rimbalzo, disiscrizione, appuntamento), data, dettaglio.
- `appointments`: cliente, azienda, contatto, id evento Calendly, data, stato.
- `optouts`: cliente, email o dominio, data.
- `apollo_credit_log`: cliente, data, azione, crediti.
- `reports`: cliente, periodo, file Drive del PDF, data invio, stato.
- `run_logs`: workflow, cliente, inizio, esito, dettaglio.

## 6. Comunicazione personalizzata
- Il messaggio nasce da: contenuto del sito del prospect + `brand_profiles` + `brand_materials` del cliente.
- Il cliente può caricare comunicazioni passate, materiali e tone of voice; il sistema li usa come istruzioni. **[DECISO]**
- Ogni messaggio registra la versione del profilo usata, per poter ricostruire cosa è stato inviato e perché. **[PROPOSTA]**
- Richiede una credenziale per il modello linguistico dentro n8n. **[APERTO]**
- Il comportamento di simpl.sucks è citato come riferimento di stile: non ne conosco le funzioni, quindi non le assumo. **[DA VERIFICARE]**

## 7. KPI e report mensile
Contenuto: aziende rilevate, contatti trovati, email inviate, risposte, appuntamenti. **[DECISO]**
Cadenza: una email ogni **28 giorni**, di lunedì mattina, con PDF allegato. Il primo lunedì di invio è `clients.report_anchor_date`; il report n copre i 28 giorni precedenti l'invio. **[DECISO]**
Download: il PDF resta sempre disponibile all'admin (Drive + tabella `reports`) e si può rigenerare per un periodo a scelta. **[DECISO]**
Grafica: logo, colori e font di Propaganda Adv **[APERTO: servono gli asset]**.
Definizioni **[PROPOSTA]**:
- aziende rilevate = aziende distinte con almeno una visita nel periodo;
- contatti trovati = contatti salvati nel periodo;
- email inviate = messaggi con stato `inviata` (esclusi `dry_run`);
- risposte = eventi di tipo risposta;
- appuntamenti = appuntamenti creati nel periodo;
- tasso di risposta = contatti che hanno risposto / contatti raggiunti; tasso di appuntamento = appuntamenti / aziende contattate.
I fogli Drive restano mensili (un foglio e una cartella per cliente al mese); il report usa invece finestre di 28 giorni calcolate dal database. **[DECISO]**

## 8. Fasi e criteri di accettazione (tutto **[PROPOSTA]**)
| Fase | Contenuto | Accettata quando |
|---|---|---|
| 0 | Accessi e verifica documentazione | Supabase, n8n, Apollo, Gmail, Calendly, Drive raggiungibili; endpoint etichettati |
| 1 | Repo, migrazioni, viste KPI, seed, test | Migrazioni applicabili da zero, viste corrette sui dati finti, test verdi |
| 2 | Import da Lead Radar e deduplica | Stessa visita importata due volte non crea doppioni; regola 90 giorni rispettata |
| 3 | Apollo + Drive | Match corretto su dati finti e su un caso reale; tetto crediti rispettato; foglio mensile creato |
| 4 | Generazione e invio in `dry_run` | Anteprima email coerente con tone of voice; nessuna email reale partita |
| 5 | Follow-up, risposte, Calendly | Date +7/+21/+28 con slittamento corrette; sequenza si ferma su risposta/appuntamento |
| 6 | Report ogni 28 giorni (PDF con grafica Propaganda Adv, scaricabile) | PDF e email corretti sul cliente pilota |
| 7 | Pilota e go-live | Punto di stop (§9) superato con "ok" esplicito |

## 9. Punto di stop prima del primo invio reale
Prima di togliere `dry_run` mostro: anteprima di almeno 10 email, numero dei destinatari, controllo che non ci siano duplicati, presenza dell'opt-out, esito dell'invio alla casella di test. Senza il tuo "ok" `dry_run` resta attivo. **[DECISO]**

## 10. Punti aperti
1. Lead Radar: nome del prodotto o link alla documentazione API e un payload di esempio anonimizzato (il sito web dell'azienda c'è?).
2. Asset grafici di Propaganda Adv per il PDF: logo, colori, font.
3. Ruoli target del cliente pilota (Propaganda Adv).
4. Prezzo per credito Apollo e tetti iniziali (crediti a settimana, email al giorno).
5. Primo lunedì di invio del report (`report_anchor_date`).
6. Testo esatto dell'opt-out.

Decisioni già prese: cliente pilota Propaganda Adv (`propagandaadv.com`), mittente `giovannib@propagandaadv.agency` (domini diversi voluti), casella di test `bertoni@propagandaadv.agency`, generazione testi con Claude (chiave Anthropic come credenziale n8n).
