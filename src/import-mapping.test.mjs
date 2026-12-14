import { test } from "node:test";
import assert from "node:assert/strict";
import { parseReport, normalizeVat } from "./import-mapping.mjs";

// Struttura identica al report reale, con dati inventati.
const HEAD = ["#", "Nome della societa", "Numero di Visite", "Pagine viste", "Tempo medio di sessione(s)", "Stato", "Regione", "Citta", "Partita IVA", "Indice merceologco", "Categoria merceologica", "Telefono", "Pec", "Email", "Sito web", "Dipendenti", "Fatturato", "Rischio", "Facebook"];
const rows = [
  ["Nome account:", "SS-00000000-test"],
  ["Data esportazione:", "14/12/2026 18:12:19"],
  ["Nome report:", "Lista aziende b2b"],
  [],
  ["Periodo:", "dal 2026-11-14 al 2026-12-14"],
  [],
  HEAD,
  [1, "Esempio Impianti S.r.l.", 1, 3, 16, "IT", "Emilia Romagna", "Faenza", "It00855260394\t", " 26.51.29", "Fabbricazione di strumenti", "+39 0546 000000", "pec@cert.esempio.example", "info@esempio.example", "http://www.esempio.example", 53, 19735750, "1: Rischio Basso", "https://facebook.example/x"],
  [2, "Solo Nome SPA", 2, 5, 40, "IT", null, "Roma", null, null, null, null, null, null, null, null, null, null, null],
  [],
  [3, "", 1, 1, 1],
];

test("metadati: account, data, periodo", () => {
  const { meta } = parseReport(rows);
  assert.equal(meta.account, "SS-00000000-test");
  assert.equal(meta.periodFrom, "2026-11-14");
  assert.equal(meta.periodTo, "2026-12-14");
  assert.equal(meta.reportName, "Lista aziende b2b");
});

test("azienda completa: chiavi normalizzate e profilo", () => {
  const { companies } = parseReport(rows);
  const c = companies[0];
  assert.equal(c.name_raw, "Esempio Impianti S.r.l.");
  assert.equal(c.name_key, "esempio impianti");
  assert.equal(c.vat_number, "00855260394");
  assert.equal(c.domain, "esempio.example");
  assert.equal(c.visits, 1);
  assert.equal(c.pages_viewed, 3);
  assert.equal(c.avg_session_seconds, 16);
  assert.equal(c.profile.regione, "Emilia Romagna");
  assert.equal(c.profile.dipendenti, 53);
  assert.equal(c.profile.fatturato_eur, 19735750);
  assert.equal(c.profile.ateco_codice, "26.51.29");
});

test("telefoni, PEC, email e social non compaiono nel risultato", () => {
  const json = JSON.stringify(parseReport(rows).companies[0]);
  for (const s of ["0546", "pec@", "info@", "facebook"]) assert.ok(!json.includes(s), s);
});

test("azienda con solo il nome: P.IVA e dominio nulli", () => {
  const c = parseReport(rows).companies[1];
  assert.equal(c.vat_number, null);
  assert.equal(c.domain, null);
  assert.equal(c.name_key, "solo nome");
});

test("righe senza nome saltate e segnalate", () => {
  const { companies, skipped } = parseReport(rows);
  assert.equal(companies.length, 2);
  assert.equal(skipped.length, 1);
});

test("file senza intestazione o con colonne mancanti: errore chiaro", () => {
  assert.throws(() => parseReport([["a", "b"]]), /Intestazione non trovata/);
  assert.throws(() => parseReport([["#", "Nome della societa"]]), /Colonne mancanti/);
});

test("partita IVA: prefisso IT, spazi e formati errati", () => {
  assert.equal(normalizeVat("It00855260394\t"), "00855260394");
  assert.equal(normalizeVat("00855260394"), "00855260394");
  assert.equal(normalizeVat("DE123456789"), null);
  assert.equal(normalizeVat("123"), null);
  assert.equal(normalizeVat(null), null);
});
