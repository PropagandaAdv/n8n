// Normalizzazione del dominio: è la chiave di deduplica delle aziende (per cliente).
// Accetta dominio, URL completo o indirizzo email. Restituisce null se non valido.

function normalizeDomain(input) {
  if (typeof input !== "string") return null;
  let s = input.trim().toLowerCase();
  if (!s) return null;
  if (s.includes("@") && !s.includes("://")) s = s.slice(s.lastIndexOf("@") + 1);
  if (!s.includes("://")) s = `http://${s}`;
  let host;
  try {
    host = new URL(s).hostname; // IDN → punycode, rimuove porta, percorso e query
  } catch {
    return null;
  }
  host = host.replace(/\.+$/, "").replace(/^www\d*\./, "");
  if (!host.includes(".") || /[^a-z0-9.-]/.test(host)) return null;
  if (host.split(".").some((p) => !p || p.startsWith("-") || p.endsWith("-"))) return null;
  return host;
}

// Ragione sociale normalizzata: chiave provvisoria di deduplica finché manca il dominio.
// Minuscolo, senza accenti né punteggiatura, senza forma giuridica (srl, spa, snc...), spazi singoli.
// Attenzione: due aziende diverse con lo stesso nome (es. in città diverse) danno la stessa chiave.

const LEGAL_FORMS = new Set([
  "srl", "srls", "spa", "snc", "sas", "sapa", "scarl", "scrl", "scpa", "soc", "coop", "ss", "ditta", "individuale",
]);

function normalizeCompanyName(input) {
  if (typeof input !== "string") return null;
  const s = input
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "") // accenti
    .replace(/&/g, " e ")
    .replace(/\./g, "") // "s.r.l." → "srl"
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
  const words = s.split(" ").filter((w) => w && !LEGAL_FORMS.has(w));
  const key = words.join(" ").trim();
  return key || null;
}

// Legge il report Lead Radar ("Report Engage B2B", export Excel) già convertito in righe (array di array).
// Il report ha alcune righe di metadati, poi l'intestazione che inizia con "#", poi una riga per azienda.
// NON restituisce telefoni, PEC, email e social: sono esclusi per decisione di progetto.


const clean = (v) => (v === null || v === undefined ? "" : String(v).replace(/\s+/g, " ").trim());

function normalizeVat(v) {
  const s = clean(v).toUpperCase().replace(/[\s.\-]/g, "");
  const digits = s.startsWith("IT") ? s.slice(2) : s;
  return /^[0-9]{11}$/.test(digits) ? digits : null;
}

function toInt(v) {
  const s = clean(v).replace(/\./g, "").replace(",", ".");
  if (s === "" || Number.isNaN(Number(s))) return null;
  return Math.round(Number(s));
}

function parseMeta(rows) {
  const meta = { account: null, exportedAt: null, reportName: null, periodFrom: null, periodTo: null };
  for (const r of rows) {
    const k = clean(r[0]).toLowerCase();
    const v = clean(r[1]);
    if (k === "nome account:") meta.account = v || null;
    else if (k === "data esportazione:") meta.exportedAt = v || null;
    else if (k === "nome report:") meta.reportName = v || null;
    else if (k === "periodo:") {
      const m = v.match(/(\d{4}-\d{2}-\d{2})\D+(\d{4}-\d{2}-\d{2})/);
      if (m) [, meta.periodFrom, meta.periodTo] = m;
    }
  }
  return meta;
}

function parseReport(rows) {
  const headerIdx = rows.findIndex((r) => clean(r[0]) === "#");
  if (headerIdx < 0) throw new Error('Intestazione non trovata: nessuna riga con "#" nella prima colonna');
  const meta = parseMeta(rows.slice(0, headerIdx));
  const head = rows[headerIdx].map((c) => clean(c).toLowerCase());
  const col = (name) => head.indexOf(name.toLowerCase());
  const need = ["nome della societa", "numero di visite", "pagine viste"];
  const missing = need.filter((n) => col(n) < 0);
  if (missing.length) throw new Error(`Colonne mancanti: ${missing.join(", ")}`);
  const get = (r, name) => { const i = col(name); return i < 0 ? "" : clean(r[i]); };

  const companies = [];
  const skipped = [];
  for (const r of rows.slice(headerIdx + 1)) {
    if (!r || !r.some((c) => clean(c) !== "")) continue;
    const name = get(r, "nome della societa");
    if (!name) { skipped.push({ riga: clean(r[0]), motivo: "nome mancante" }); continue; }
    const vat = normalizeVat(get(r, "partita iva"));
    const domain = normalizeDomain(get(r, "sito web"));
    const nameKey = normalizeCompanyName(name);
    companies.push({
      name_raw: name,
      name_key: nameKey,
      vat_number: vat,
      domain,
      visits: toInt(get(r, "numero di visite")),
      pages_viewed: toInt(get(r, "pagine viste")),
      avg_session_seconds: toInt(get(r, "tempo medio di sessione(s)")),
      profile: Object.fromEntries(Object.entries({
        stato: get(r, "stato"),
        regione: get(r, "regione"),
        citta: get(r, "citta"),
        provincia: get(r, "provincia"),
        cap: get(r, "cap"),
        indirizzo: get(r, "indirizzo"),
        ateco_codice: get(r, "indice merceologco"),
        ateco_descrizione: get(r, "categoria merceologica"),
        dipendenti: toInt(get(r, "dipendenti")),
        fatturato_eur: toInt(get(r, "fatturato")),
        rischio: get(r, "rischio"),
      }).filter(([, v]) => v !== "" && v !== null)),
    });
  }
  return { meta, companies, skipped };
}


// --- colonne (lettera o numero) -> posizione ---
const colPos = (k) => /^\d+$/.test(k) ? Number(k) : k.toUpperCase().split("").reduce((a, c) => a * 26 + c.charCodeAt(0) - 64, 0) - 1;
const rows = $input.all().map((it) => {
  if (Array.isArray(it.json.row)) return it.json.row; // formato "row" di Estrai da file
  const arr = [];
  for (const k of Object.keys(it.json)) arr[colPos(k)] = it.json[k];
  return Array.from(arr, (v) => (v === undefined ? null : v));
});
const parsed = parseReport(rows);
const ctx = $('Ciclo file').first().json;
if (!parsed.meta.periodFrom || !parsed.meta.periodTo) throw new Error('Periodo non trovato nel file ' + ctx.fileName);
return [{ json: {
  client_id: ctx.clientId, file_id: ctx.fileId, file_name: ctx.fileName, processed_folder_id: ctx.processedFolderId,
  p_client_id: ctx.clientId, p_account: parsed.meta.account || ctx.account,
  p_period_from: parsed.meta.periodFrom, p_period_to: parsed.meta.periodTo,
  p_companies: parsed.companies, p_apply: ctx.apply === true,
  righe: parsed.companies.length, saltate: parsed.skipped.length
} }];
