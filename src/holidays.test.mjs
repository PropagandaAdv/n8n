import { test } from "node:test";
import assert from "node:assert/strict";
import { easterSunday, italianHolidays, isItalianHoliday } from "./holidays.mjs";

test("Pasqua 2026–2030", () => {
  assert.equal(easterSunday(2026), "2026-04-05");
  assert.equal(easterSunday(2027), "2027-03-28");
  assert.equal(easterSunday(2028), "2028-04-16");
  assert.equal(easterSunday(2029), "2029-04-01");
  assert.equal(easterSunday(2030), "2030-04-21");
});

test("Lunedì dell'Angelo 2026–2030", () => {
  const expected = { 2026: "2026-04-06", 2027: "2027-03-29", 2028: "2028-04-17", 2029: "2029-04-02", 2030: "2030-04-22" };
  for (const [y, d] of Object.entries(expected)) assert.ok(italianHolidays(Number(y)).includes(d), `${y}: ${d}`);
});

test("12 festivi nazionali per ogni anno 2026–2030, ordinati e senza duplicati", () => {
  for (let y = 2026; y <= 2030; y++) {
    const h = italianHolidays(y);
    assert.equal(h.length, 12);
    assert.equal(new Set(h).size, 12);
    assert.deepEqual(h, [...h].sort());
  }
});

test("festivi fissi e giorni feriali", () => {
  assert.ok(isItalianHoliday("2026-12-25"));
  assert.ok(isItalianHoliday("2027-06-02"));
  assert.ok(!isItalianHoliday("2026-12-24"));
});
