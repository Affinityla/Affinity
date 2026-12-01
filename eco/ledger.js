// Registro movimenti (ledger) e saldo del server. Il server è l'unica fonte autorevole di monete, XP e rating classificata.
// Ogni funzione "Txn" lavora dentro una transazione dello storage: saldo, registro e chiave di idempotenza
// cambiano insieme o non cambiano affatto.
import { RATING_INIZIALE, RATING_MIN, RATING_MAX, MONETE_MAX } from "./config.js";

const pad = (n) => String(n).padStart(12, "0");
const intero = (v) => { const n = Math.floor(+v); return Number.isFinite(n) ? n : 0; };

// Cosa varrebbe il saldo migrato: legge soltanto, non scrive nulla. Il salvataggio del giocatore non si tocca mai.
export async function anteprimaMigrazione(rd, uid) {
  const d = await rd.get("d:" + uid), n = d && d.dati && d.dati.nativa;
  const duello = await rd.get("de:" + uid);
  const monete = Math.max(0, Math.min(MONETE_MAX, intero(n && n.monete)));
  const xp = Math.max(0, intero(n && n.punti));
  // il rating dei duelli esiste solo se l'ha scritto il server (de:<id>): origine verificabile. L'elo locale dell'app (abilità
  // stimata dalle partite in solitaria) NON diventa rating classificata.
  const verificabile = typeof duello === "number" && Number.isFinite(duello);
  const rating = verificabile ? Math.max(RATING_MIN, Math.min(RATING_MAX, Math.round(duello))) : RATING_INIZIALE;
  return { monete, xp, rating, ratingVerificato: verificabile, haSalvataggio: !!n };
}

export async function leggi(rd, uid) { return (await rd.get("eco:" + uid)) || null; }

// Crea il saldo del server la prima volta (una sola volta per giocatore, chiave unica mig:<id>).
export async function assicuraTxn(txn, uid, ora) {
  const esiste = await txn.get("eco:" + uid);
  if (esiste) return esiste;
  const a = await anteprimaMigrazione(txn, uid);
  const eco = { v: 1, monete: a.monete, xp: a.xp, rating: a.rating, duelliClass: 0, seq: 0, creato: new Date(ora).toISOString(),
    migrazione: { quando: new Date(ora).toISOString(), moneteDa: a.monete, puntiDa: a.xp, ratingDa: a.ratingVerificato ? "duelli-server" : "iniziale", ratingVerificato: a.ratingVerificato } };
  eco.seq = 1;
  await txn.put("mv:" + uid + ":" + pad(1), { n: 1, t: eco.creato, tipo: "migrazione", chiave: "mig:" + uid, monete: a.monete, xp: a.xp, rating: a.rating, saldoDopo: a.monete, xpDopo: a.xp, nota: "migrazione dai dati esistenti: il salvataggio originale resta intatto" });
  await txn.put("lk:mig:" + uid, 1);
  await txn.put("eco:" + uid, eco);
  return eco;
}

// Un movimento. mov = {chiave, tipo, monete?, xp?, ratingA?, nota?, rif?}
//  - chiave: ID stabile e unico per quella operazione (es. «acq:<utente>:<pacchetto>»). Ripetere la stessa chiave NON ripete l'effetto.
//  - monete: positivo = accredito, negativo = addebito (rifiutato se supera il saldo)
//  - xp: sempre >= 0 (la progressione non scende)
//  - ratingA: nuovo rating (impostato dal server dopo un duello classificato)
export async function muoviTxn(txn, uid, mov, ora) {
  const chiave = String(mov.chiave || "");
  if (!chiave) throw new Error("chiave mancante");
  const gia = await txn.get("lk:" + chiave);
  if (gia) return { ok: true, duplicato: true, voce: await txn.get("mv:" + uid + ":" + pad(gia)), eco: await txn.get("eco:" + uid) };
  const eco = await assicuraTxn(txn, uid, ora);
  const monete = intero(mov.monete), xp = Math.max(0, intero(mov.xp));
  if (eco.monete + monete < 0) return { ok: false, errore: "Monete insufficienti.", codice: "saldo", saldo: eco.monete, serve: -monete };
  const nuovo = { ...eco, monete: Math.min(MONETE_MAX, eco.monete + monete), xp: eco.xp + xp };
  if (mov.ratingA != null) { nuovo.rating = Math.max(RATING_MIN, Math.min(RATING_MAX, Math.round(+mov.ratingA))); nuovo.duelliClass = (eco.duelliClass || 0) + 1; }
  nuovo.seq = eco.seq + 1;
  const voce = { n: nuovo.seq, t: new Date(ora).toISOString(), tipo: String(mov.tipo || "altro"), chiave, monete, xp, saldoDopo: nuovo.monete, xpDopo: nuovo.xp,
    ...(mov.ratingA != null ? { rating: nuovo.rating } : {}), ...(mov.rif ? { rif: String(mov.rif).slice(0, 80) } : {}), ...(mov.nota ? { nota: String(mov.nota).slice(0, 200) } : {}) };
  await txn.put("mv:" + uid + ":" + pad(nuovo.seq), voce);
  await txn.put("lk:" + chiave, nuovo.seq);
  await txn.put("eco:" + uid, nuovo);
  return { ok: true, duplicato: false, voce, eco: nuovo };
}

export async function muovi(st, uid, mov, ora) {
  return st.transaction(async (txn) => muoviTxn(txn, uid, mov, ora));
}

export async function cronologia(rd, uid, limite = 50) {
  const m = await rd.list({ prefix: "mv:" + uid + ":", reverse: true, limit: Math.max(1, Math.min(200, limite)) });
  return [...m.values()];
}

// Vista per il client: solo numeri, nessun dato interno.
export function vista(eco) {
  if (!eco) return null;
  return { monete: eco.monete, xp: eco.xp, rating: eco.rating, duelliClassificati: eco.duelliClass || 0, versione: eco.v };
}
