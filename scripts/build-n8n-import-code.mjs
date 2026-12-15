// Genera il codice del nodo "Leggi report" di n8n a partire dai moduli testati in src/.
// Uso: node scripts/build-n8n-import-code.mjs > n8n/import-lead-radar.code.js
import { readFileSync } from "node:fs";
const strip = (f) => readFileSync(new URL(`../src/${f}`, import.meta.url), "utf8")
  .split("\n").filter((l) => !/^import /.test(l)).join("\n").replace(/^export /gm, "");
const body = ["domain.mjs", "company-name.mjs", "import-mapping.mjs"].map(strip).join("\n");
const glue = `
// --- colonne (lettera o numero) -> posizione ---
const colPos = (k) => /^\\d+$/.test(k) ? Number(k) : k.toUpperCase().split("").reduce((a, c) => a * 26 + c.charCodeAt(0) - 64, 0) - 1;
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
`;
process.stdout.write(body + "\n" + glue);
