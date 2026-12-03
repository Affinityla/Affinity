// Parole sconosciute (idea refusi 5, dicembre 2026): i telefoni segnalano le parole che il gioco non conosce;
// quando tanti giocatori diversi scrivono la stessa, arriva all'admin, che la fa valere come una parola che il gioco conosce già
// (una forma, un sinonimo, un nome regionale) oppure la ignora. Niente di questo va negli eventi di addestramento di Surrexi.
const pulisci = (t) => String(t == null ? "" : t).toLowerCase().normalize("NFC").trim().replace(/\s+/g, " ");
const valida = (p) => /^[a-zàèéìíòóùú' ]{2,30}$/.test(p) && !/^[' ]|[' ]$/.test(p);
export const SOGLIA_GIOCATORI = 3; // da quanti giocatori diversi una parola arriva all'admin
const MAX_PER_INVIO = 10, MAX_GIORNO = 60, MAX_DISPOSITIVI = 40;

async function impronta(dispositivo) {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("ps:" + String(dispositivo).slice(0, 80)));
  return [...new Uint8Array(h)].slice(0, 8).map((x) => x.toString(16).padStart(2, "0")).join("");
}
export async function segnala(st, b, ora) {
  const disp = String(b.dispositivo || b.utente || "").slice(0, 80);
  if (disp.length < 6) return { errore: "dispositivo", status: 400 };
  const parole = [...new Set((Array.isArray(b.parole) ? b.parole : []).map(pulisci).filter(valida))].slice(0, MAX_PER_INVIO);
  if (!parole.length) return { ok: true, salvate: 0 };
  const chi = await impronta(disp), giorno = new Date(ora).toISOString().slice(0, 10);
  return st.transaction(async (txn) => {
    const gk = "psg:" + giorno + ":" + chi, fatte = (await txn.get(gk)) || 0;
    if (fatte >= MAX_GIORNO) return { ok: true, salvate: 0, limite: true };
    const ammesse = parole.slice(0, MAX_GIORNO - fatte);
    for (const p of ammesse) {
      const k = "ps:" + p, v = (await txn.get(k)) || { parola: p, n: 0, giocatori: [], primo: new Date(ora).toISOString(), stato: "nuova" };
      v.n++; v.ultimo = new Date(ora).toISOString();
      if (!v.giocatori.includes(chi)) v.giocatori = [...v.giocatori, chi].slice(-MAX_DISPOSITIVI);
      await txn.put(k, v);
    }
    await txn.put(gk, fatte + ammesse.length);
    return { ok: true, salvate: ammesse.length };
  });
}
export async function elenco(st, min = SOGLIA_GIOCATORI, stato = "nuova") {
  const out = [];
  for (const [, v] of await st.list({ prefix: "ps:" })) {
    if (stato !== "tutte" && v.stato !== stato) continue;
    if (v.giocatori.length < min) continue;
    out.push({ parola: v.parola, giocatori: v.giocatori.length, volte: v.n, primo: v.primo, ultimo: v.ultimo, stato: v.stato, ...(v.equivale ? { equivale: v.equivale } : {}) });
  }
  out.sort((a, b) => b.giocatori - a.giocatori || b.volte - a.volte);
  let inAttesa = 0;
  for (const [, v] of await st.list({ prefix: "ps:" })) if (v.stato === "nuova" && v.giocatori.length < min) inAttesa++;
  return { parole: out.slice(0, 300), sotto: inAttesa, soglia: min };
}
// azione: "equivale" (serve «a», una parola che il gioco conosce) | "ignora" | "riapri"
export async function decidi(st, b, chi, ora) {
  const p = pulisci(b.parola);
  const a = pulisci(b.a);
  const azione = String(b.azione || "");
  if (!["equivale", "ignora", "riapri"].includes(azione)) return { errore: "Azione non valida.", status: 400 };
  if (azione === "equivale" && (!valida(a) || a === p)) return { errore: "Scrivi la parola che il gioco conosce già e a cui deve valere uguale.", status: 400 };
  return st.transaction(async (txn) => {
    const v = await txn.get("ps:" + p);
    if (!v) return { errore: "Parola non trovata.", status: 404 };
    const ex = (await txn.get("psx")) || { versione: 0, equivalenze: {} };
    if (azione === "equivale") { v.stato = "approvata"; v.equivale = a; ex.equivalenze[p] = a; }
    else { if (azione === "ignora") v.stato = "ignorata"; else v.stato = "nuova"; delete v.equivale; delete ex.equivalenze[p]; }
    v.decisione = { t: new Date(ora).toISOString(), chi: String(chi || "admin").slice(0, 30), azione };
    ex.versione++;
    await txn.put("ps:" + p, v); await txn.put("psx", ex);
    return { ok: true, parola: p, stato: v.stato, versione: ex.versione };
  });
}
export async function extra(st) { return (await st.get("psx")) || { versione: 0, equivalenze: {} }; }
