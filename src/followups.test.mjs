import { test } from "node:test";
import assert from "node:assert/strict";
import { followUpDates, isWorkingDay, nextWorkingDay } from "./followups.mjs";

test("giorni lavorativi", () => {
  assert.ok(isWorkingDay("2026-12-14")); // lunedì
  assert.ok(!isWorkingDay("2026-12-19")); // sabato
  assert.ok(!isWorkingDay("2026-12-20")); // domenica
  assert.ok(!isWorkingDay("2026-12-25")); // Natale (venerdì)
  assert.ok(!isWorkingDay("2027-03-29")); // Lunedì dell'Angelo
});

test("nextWorkingDay non sposta un giorno già lavorativo", () => {
  assert.equal(nextWorkingDay("2026-12-15"), "2026-12-15");
});

test("nessuno slittamento quando tutte le date sono lavorative", () => {
  assert.deepEqual(followUpDates("2026-12-14"), ["2026-12-21", "2027-01-04", "2027-01-11"]);
});

test("Natale, Santo Stefano e weekend: +21 slitta a lunedì 28 dicembre, +28 (Capodanno) a lunedì 4 gennaio", () => {
  assert.deepEqual(followUpDates("2026-12-04"), ["2026-12-11", "2026-12-28", "2027-01-04"]);
});

test("Lunedì dell'Angelo 2027 slitta a martedì", () => {
  assert.deepEqual(followUpDates("2027-03-08"), ["2027-03-15", "2027-03-30", "2027-04-05"]);
});

test("festivo infrasettimanale: Immacolata 2026 (martedì) slitta a mercoledì", () => {
  assert.equal(followUpDates("2026-12-01")[0], "2026-12-09");
});

test("sabato slitta a lunedì", () => {
  assert.equal(followUpDates("2026-12-12")[0], "2026-12-21");
});

test("lo slittamento di un follow-up non sposta gli altri", () => {
  const [a, b, c] = followUpDates("2026-12-04");
  assert.equal(a, "2026-12-11");
  assert.equal(b, "2026-12-28");
  assert.equal(c, "2027-01-04");
});
