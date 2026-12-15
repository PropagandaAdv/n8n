import test from "node:test";
import assert from "node:assert/strict";
import { renderReportHtml, formatDateIt, formatPct, formatInt } from "./report-html.mjs";

const kpi0 = { aziende_rilevate: 39, contatti_trovati: 0, email_inviate: 0, contatti_raggiunti: 0, aziende_contattate: 0, risposte: 0, appuntamenti: 0, tasso_risposta: null, tasso_appuntamento: null };

test("formati italiani", () => {
  assert.equal(formatDateIt("2026-12-20"), "20 dicembre 2026");
  assert.equal(formatPct(0.1234), "12,3%");
  assert.equal(formatPct(null), "n.d.");
  assert.equal(formatInt(12345), "12.345");
});
test("report in avvio: nota di avvio, nessun invio, brand", () => {
  const h = renderReportHtml({ clientName: "Propaganda Adv", periodFrom: "2026-11-23", periodTo: "2026-12-20", kpi: kpi0, generatedAt: "2026-12-21", logoUrl: "https://example.test/logo.png" });
  assert.match(h, /fase di avvio/);
  assert.match(h, /#233DFF/);
  assert.match(h, /Poppins/);
  assert.match(h, /23 novembre 2026/);
  assert.match(h, /n\.d\./);
  assert.doesNotMatch(h, /undefined|null/);
});
test("report con invii: niente nota di avvio e testo escapato", () => {
  const h = renderReportHtml({ clientName: "A & <B>", periodFrom: "2026-12-21", periodTo: "2027-01-17", kpi: { ...kpi0, email_inviate: 10, contatti_raggiunti: 8, risposte: 2, tasso_risposta: 0.25 }, generatedAt: "2027-01-18" });
  assert.doesNotMatch(h, /fase di avvio/);
  assert.match(h, /25%/);
  assert.match(h, /A &amp; &lt;B&gt;/);
});
