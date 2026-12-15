// Genera l'HTML del report di avanzamento (poi convertito in PDF). Testi in italiano.
// Stile: identità Propaganda Adv (blu #233DFF, bianco, font Poppins). Solo tabelle e stili inline,
// perché la conversione in documento Google non supporta layout moderni (flex/grid).

const BRAND = { blu: "#233DFF", testo: "#1F2430", grigio: "#6B7280", chiaro: "#F4F6FC", font: "Poppins, Arial, sans-serif" };

const esc = (s) => String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
const MESI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];

function formatDateIt(iso) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(iso ?? ""));
  if (!m) return String(iso ?? "");
  return `${Number(m[3])} ${MESI[Number(m[2]) - 1]} ${m[1]}`;
}
const formatInt = (n) => (n === null || n === undefined || n === "" ? "n.d." : Number(n).toLocaleString("it-IT"));
const formatPct = (r) => (r === null || r === undefined || r === "" ? "n.d." : (Number(r) * 100).toLocaleString("it-IT", { maximumFractionDigits: 1 }) + "%");

function renderReportHtml({ clientName, periodFrom, periodTo, kpi, generatedAt, logoUrl, dryRun = false }) {
  const k = kpi || {};
  const avvio = Number(k.email_inviate || 0) === 0;
  const card = (label, value) => `<td style="width:25%;padding:14px 10px;background:${BRAND.chiaro};border:3px solid #FFFFFF;text-align:center;">
<p style="margin:0;font-size:26pt;font-weight:bold;color:${BRAND.blu};">${esc(value)}</p>
<p style="margin:4px 0 0 0;font-size:9pt;color:${BRAND.grigio};">${esc(label)}</p></td>`;
  const riga = (label, value, nota) => `<tr><td style="padding:8px 10px;border-bottom:1px solid #E5E7EB;color:${BRAND.testo};">${esc(label)}</td>
<td style="padding:8px 10px;border-bottom:1px solid #E5E7EB;text-align:right;font-weight:bold;color:${BRAND.blu};">${esc(value)}</td>
<td style="padding:8px 10px;border-bottom:1px solid #E5E7EB;color:${BRAND.grigio};font-size:9pt;">${esc(nota)}</td></tr>`;

  const logoInner = logoUrl ? `<img src="${esc(logoUrl)}" alt="Propaganda Adv" width="260" />` : `<p style="margin:0;font-size:18pt;font-weight:bold;color:${BRAND.blu};">Propaganda Adv</p>`;
  // il logo ufficiale ha fondo azzurrino (#F4F6FC): lo incornicio nello stesso colore per una resa pulita
  const logo = `<table style="width:100%;border-collapse:collapse;"><tr><td style="background:${BRAND.chiaro};padding:6px 10px;">${logoInner}</td></tr></table>`;
  const nota = avvio
    ? `In questo periodo il servizio è in fase di avvio: sono state rilevate le aziende che hanno visitato il sito, ma non è ancora partita nessuna comunicazione. Gli indicatori su contatti, invii, risposte e appuntamenti compariranno a partire dal prossimo report.`
    : `I valori si riferiscono esclusivamente al periodo indicato. I tassi sono calcolati sui contatti e sulle aziende effettivamente raggiunti.`;

  return `<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><title>Report ${esc(clientName)}</title></head>
<body style="font-family:${BRAND.font};color:${BRAND.testo};font-size:10.5pt;">
${logo}
<p style="margin:18px 0 0 0;font-size:9pt;letter-spacing:2px;color:${BRAND.grigio};">REPORT DI AVANZAMENTO${dryRun ? " · PROVA" : ""}</p>
<h1 style="margin:2px 0 4px 0;font-size:24pt;color:${BRAND.blu};">${esc(clientName)}</h1>
<p style="margin:0 0 18px 0;font-size:11pt;color:${BRAND.testo};">Periodo: dal <b>${esc(formatDateIt(periodFrom))}</b> al <b>${esc(formatDateIt(periodTo))}</b></p>
<table style="width:100%;border-collapse:collapse;"><tr>
${card("Aziende rilevate", formatInt(k.aziende_rilevate))}
${card("Contatti trovati", formatInt(k.contatti_trovati))}
${card("Email inviate", formatInt(k.email_inviate))}
${card("Appuntamenti", formatInt(k.appuntamenti))}
</tr></table>
<h2 style="margin:22px 0 6px 0;font-size:14pt;color:${BRAND.blu};">Dettaglio del periodo</h2>
<table style="width:100%;border-collapse:collapse;">
${riga("Aziende rilevate", formatInt(k.aziende_rilevate), "Aziende che hanno visitato il sito nel periodo")}
${riga("Contatti trovati", formatInt(k.contatti_trovati), "Persone con email individuate per i ruoli richiesti")}
${riga("Email inviate", formatInt(k.email_inviate), "Primi messaggi e solleciti")}
${riga("Contatti raggiunti", formatInt(k.contatti_raggiunti), "Persone che hanno ricevuto almeno una email")}
${riga("Aziende contattate", formatInt(k.aziende_contattate), "Aziende con almeno un contatto raggiunto")}
${riga("Risposte", formatInt(k.risposte), "Contatti che hanno risposto")}
${riga("Tasso di risposta", formatPct(k.tasso_risposta), "Risposte / contatti raggiunti")}
${riga("Appuntamenti", formatInt(k.appuntamenti), "Prenotati tramite Calendly")}
${riga("Tasso di appuntamento", formatPct(k.tasso_appuntamento), "Appuntamenti / aziende contattate")}
</table>
<p style="margin:16px 0 0 0;padding:10px 12px;background:${BRAND.chiaro};border-left:4px solid ${BRAND.blu};font-size:9.5pt;color:${BRAND.testo};">${esc(nota)}</p>
<p style="margin:26px 0 0 0;font-size:8.5pt;color:${BRAND.grigio};">Report generato il ${esc(formatDateIt(generatedAt))} · Propaganda Adv · Via Matteotti 102/E, Reggiolo (RE) · P.IVA 02901570354</p>
</body></html>`;
}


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
