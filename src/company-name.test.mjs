import { test } from "node:test";
import assert from "node:assert/strict";
import { normalizeCompanyName } from "./company-name.mjs";

test("varianti della stessa ragione sociale danno la stessa chiave", () => {
  const k = normalizeCompanyName("Rossi Impianti S.r.l.");
  assert.equal(k, "rossi impianti");
  assert.equal(normalizeCompanyName("ROSSI IMPIANTI SRL"), k);
  assert.equal(normalizeCompanyName("  Rossi   Impianti  s.r.l  "), k);
  assert.equal(normalizeCompanyName("Rossi Impianti"), k);
});

test("accenti, punteggiatura e &", () => {
  assert.equal(normalizeCompanyName("Caffè d'Italia S.p.A."), "caffe d italia");
  assert.equal(normalizeCompanyName("Bianchi & Verdi snc"), "bianchi e verdi");
});

test("forme giuridiche pure o vuote → null", () => {
  assert.equal(normalizeCompanyName("S.r.l."), null);
  assert.equal(normalizeCompanyName(""), null);
  assert.equal(normalizeCompanyName(null), null);
});

test("nomi diversi restano diversi", () => {
  assert.notEqual(normalizeCompanyName("Rossi Impianti"), normalizeCompanyName("Rossi Logistica"));
});
