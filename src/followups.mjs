// Date dei follow-up: +7, +21, +28 giorni dalla prima email.
// Se la data cade di sabato, domenica o festivo nazionale, slitta al primo giorno lavorativo successivo.
// Lo slittamento è calcolato su ogni data indipendentemente: uno slittamento non sposta gli altri follow-up.

import { addDays, isItalianHoliday } from "./holidays.mjs";

export const FOLLOWUP_OFFSETS = [7, 21, 28];

function weekday(isoDate) {
  const [y, m, d] = isoDate.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d)).getUTCDay(); // 0 = domenica, 6 = sabato
}

export function isWorkingDay(isoDate) {
  const w = weekday(isoDate);
  return w !== 0 && w !== 6 && !isItalianHoliday(isoDate);
}

// Primo giorno lavorativo uguale o successivo alla data data.
export function nextWorkingDay(isoDate) {
  let d = isoDate;
  while (!isWorkingDay(d)) d = addDays(d, 1);
  return d;
}

export function followUpDates(firstSendDate, offsets = FOLLOWUP_OFFSETS) {
  return offsets.map((n) => nextWorkingDay(addDays(firstSendDate, n)));
}
