import { test } from "node:test";
import assert from "node:assert/strict";
import { normalizeDomain } from "./domain.mjs";

test("rimuove protocollo, www, percorso, query e porta", () => {
  assert.equal(normalizeDomain("https://www.Esempio.IT/chi-siamo?x=1#a"), "esempio.it");
  assert.equal(normalizeDomain("http://esempio.it:8080/"), "esempio.it");
  assert.equal(normalizeDomain("WWW.esempio.it"), "esempio.it");
  assert.equal(normalizeDomain("esempio.it."), "esempio.it");
});

test("mantiene i sottodomini diversi da www", () => {
  assert.equal(normalizeDomain("shop.esempio.it"), "shop.esempio.it");
});

test("estrae il dominio da un indirizzo email", () => {
  assert.equal(normalizeDomain("Mario.Rossi@Esempio.it"), "esempio.it");
});

test("domini internazionalizzati in punycode", () => {
  assert.equal(normalizeDomain("https://perché.it"), "xn--perch-fsa.it");
});

test("input non validi → null", () => {
  for (const v of ["", "   ", null, undefined, 42, "senza-punto", "http://", "a b.it", "-x.it"]) {
    assert.equal(normalizeDomain(v), null, String(v));
  }
});

test("due varianti dello stesso sito danno la stessa chiave", () => {
  assert.equal(normalizeDomain("https://www.esempio.it/"), normalizeDomain("ESEMPIO.it"));
});
