// Festivi nazionali italiani. Pasqua: algoritmo di Meeus/Jones/Butcher (calendario gregoriano).
// Le date sono stringhe ISO "YYYY-MM-DD" per evitare problemi di fuso orario.

const pad = (n) => String(n).padStart(2, "0");
const iso = (y, m, d) => `${y}-${pad(m)}-${pad(d)}`;

export function easterSunday(year) {
  const a = year % 19;
  const b = Math.floor(year / 100);
  const c = year % 100;
  const d = Math.floor(b / 4);
  const e = b % 4;
  const f = Math.floor((b + 8) / 25);
  const g = Math.floor((b - f + 1) / 3);
  const h = (19 * a + b - d - g + 15) % 30;
  const i = Math.floor(c / 4);
  const k = c % 4;
  const l = (32 + 2 * e + 2 * i - h - k) % 7;
  const m = Math.floor((a + 11 * h + 22 * l) / 451);
  const month = Math.floor((h + l - 7 * m + 114) / 31);
  const day = ((h + l - 7 * m + 114) % 31) + 1;
  return iso(year, month, day);
}

export function addDays(isoDate, n) {
  const [y, m, d] = isoDate.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + n));
  return iso(dt.getUTCFullYear(), dt.getUTCMonth() + 1, dt.getUTCDate());
}

export function italianHolidays(year) {
  const easter = easterSunday(year);
  return [
    iso(year, 1, 1), // Capodanno
    iso(year, 1, 6), // Epifania
    easter, // Pasqua
    addDays(easter, 1), // Lunedì dell'Angelo
    iso(year, 4, 25), // Liberazione
    iso(year, 5, 1), // Festa del lavoro
    iso(year, 6, 2), // Festa della Repubblica
    iso(year, 8, 15), // Ferragosto
    iso(year, 11, 1), // Ognissanti
    iso(year, 12, 8), // Immacolata
    iso(year, 12, 25), // Natale
    iso(year, 12, 26), // Santo Stefano
  ].sort();
}

export function isItalianHoliday(isoDate) {
  return italianHolidays(Number(isoDate.slice(0, 4))).includes(isoDate);
}
