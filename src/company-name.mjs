// Ragione sociale normalizzata: chiave provvisoria di deduplica finché manca il dominio.
// Minuscolo, senza accenti né punteggiatura, senza forma giuridica (srl, spa, snc...), spazi singoli.
// Attenzione: due aziende diverse con lo stesso nome (es. in città diverse) danno la stessa chiave.

const LEGAL_FORMS = new Set([
  "srl", "srls", "spa", "snc", "sas", "sapa", "scarl", "scrl", "scpa", "soc", "coop", "ss", "ditta", "individuale",
]);

export function normalizeCompanyName(input) {
  if (typeof input !== "string") return null;
  const s = input
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "") // accenti
    .replace(/&/g, " e ")
    .replace(/\./g, "") // "s.r.l." → "srl"
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
  const words = s.split(" ").filter((w) => w && !LEGAL_FORMS.has(w));
  const key = words.join(" ").trim();
  return key || null;
}
