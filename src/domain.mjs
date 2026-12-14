// Normalizzazione del dominio: è la chiave di deduplica delle aziende (per cliente).
// Accetta dominio, URL completo o indirizzo email. Restituisce null se non valido.

export function normalizeDomain(input) {
  if (typeof input !== "string") return null;
  let s = input.trim().toLowerCase();
  if (!s) return null;
  if (s.includes("@") && !s.includes("://")) s = s.slice(s.lastIndexOf("@") + 1);
  if (!s.includes("://")) s = `http://${s}`;
  let host;
  try {
    host = new URL(s).hostname; // IDN → punycode, rimuove porta, percorso e query
  } catch {
    return null;
  }
  host = host.replace(/\.+$/, "").replace(/^www\d*\./, "");
  if (!host.includes(".") || /[^a-z0-9.-]/.test(host)) return null;
  if (host.split(".").some((p) => !p || p.startsWith("-") || p.endsWith("-"))) return null;
  return host;
}
