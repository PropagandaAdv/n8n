// Genera il codice del nodo "Prepara HTML" del workflow dei report a partire da src/report-html.mjs.
// Uso: node scripts/build-n8n-report-code.mjs > n8n/report-html.code.js
import { readFileSync } from "node:fs";
const body = readFileSync(new URL("../src/report-html.mjs", import.meta.url), "utf8").replace(/^export /gm, "");
const glue = `
const p = $('Calcola periodo').item.json;
const kpi = $json[0] || $json;
const html = renderReportHtml({
  clientName: p.client_name, periodFrom: p.period_from, periodTo: p.period_to, kpi,
  generatedAt: DateTime.now().setZone('Europe/Rome').toISODate(),
  logoUrl: 'https://www-static.propagandaadv.com/wp-content/uploads/2023/06/Logo-1920-x-600-px-1-1024x320.png',
  dryRun: p.dry_run === true
});
const baseName = 'Report ' + p.client_name + ' ' + p.period_from + ' ' + p.period_to;
const bin = await this.helpers.prepareBinaryData(Buffer.from(html, 'utf8'), 'tmp ' + baseName + '.html', 'text/html');
return [{ json: { ...p, kpi, report_name: baseName }, binary: { data: bin } }];
`;
process.stdout.write(body + "\n" + glue);
