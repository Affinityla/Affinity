import { percorsi } from "../eco/percorsi.js";
// Ambiente di prova: storage in memoria con transazioni (una alla volta, scritture applicate solo alla fine, annullate se c'è un errore)
import worker, { Raccolta, Utenti } from "../eco/worker_avventure.js";

function ordina(a) { return a.sort((x, y) => (x[0] < y[0] ? -1 : x[0] > y[0] ? 1 : 0)); }
export function storage() {
  const mem = new Map(); let coda = Promise.resolve(); let allarme = null;
  const clona = (v) => (v === undefined ? undefined : structuredClone(v));
  const lista = (src, { prefix = "", start, limit, reverse } = {}) => {
    let a = ordina([...src].filter(([k]) => k.startsWith(prefix) && (!start || k >= start)));
    if (reverse) a.reverse();
    if (limit) a = a.slice(0, limit);
    return new Map(a.map(([k, v]) => [k, clona(v)]));
  };
  const st = {
    mem,
    get: async (k) => clona(mem.get(k)),
    put: async (k, v) => { mem.set(k, clona(v)); },
    delete: async (k) => mem.delete(k),
    list: async (o) => lista(mem, o),
    getAlarm: async () => allarme, setAlarm: async (t) => { allarme = t; }, deleteAlarm: async () => { allarme = null; },
    transaction(fn) {
      const giro = coda.then(async () => {
        const buf = new Map(), via = new Set();
        const vista = () => { const m = new Map(mem); for (const k of via) m.delete(k); for (const [k, v] of buf) m.set(k, v); return m; };
        const txn = {
          get: async (k) => (via.has(k) ? undefined : buf.has(k) ? clona(buf.get(k)) : clona(mem.get(k))),
          put: async (k, v) => { via.delete(k); buf.set(k, clona(v)); },
          delete: async (k) => { buf.delete(k); via.add(k); },
          list: async (o) => lista(vista(), o),
        };
        const r = await fn(txn); // se lancia un errore niente viene scritto
        for (const k of via) mem.delete(k);
        for (const [k, v] of buf) mem.set(k, v);
        return r;
      });
      coda = giro.catch(() => {});
      return giro;
    },
  };
  return st;
}

export function crea(extra = {}) {
  const env = { AFFINITY_TOKEN: "segreto-di-prova", ECO_TEST: "1", ...extra };
  const R = new Raccolta({ storage: storage() }, env), U = new Utenti({ storage: storage() }, env);
  const orologio = { ora: Date.parse("2026-12-05T10:00:00Z") };
  U.adesso = () => orologio.ora;
  env.RACCOLTA = { idFromName: () => 1, get: () => ({ fetch: (r) => R.fetch(r) }) };
  env.UTENTI = { idFromName: () => 1, get: () => ({ fetch: (r) => U.fetch(r) }) };
  env.ARCHIVIO = env.RACCOLTA;
  env.ASSETS = { fetch: async () => new Response("{}") };
  const chiama = async (percorso, { token, corpo, metodo, intestazioni = {} } = {}) => {
    const h = { ...intestazioni }; if (token) h.authorization = "Bearer " + token;
    const r = await worker.fetch(new Request("https://affinity.test" + percorso, { method: metodo || (corpo !== undefined ? "POST" : "GET"), headers: h, body: corpo !== undefined ? JSON.stringify(corpo) : undefined }), env, { waitUntil() {} });
    let j = null; try { j = await r.json(); } catch (e) {}
    return { status: r.status, j };
  };
  let n = 0;
  async function giocatore(nick, { admin = false, monete = 0, punti = 0, duello = null, esperto = true } = {}) {
    const r = await chiama("/api/acc/registra", { corpo: { email: nick + "@prova.it", password: "password-lunga", nick, nome: nick } });
    if (r.status !== 200) throw new Error("registrazione " + JSON.stringify(r.j));
    const id = r.j.profilo.id;
    const st = U.ctx.storage;
    if (esperto) await st.put("percorso:" + id, {solo: percorsi.solo, vittorie: 10});
    if (admin) { const u = await st.get("u:" + id); u.admin = true; await st.put("u:" + id, u); }
    await st.put("d:" + id, { quando: new Date().toISOString(), dati: { nativa: { monete, punti, aggiornato: ++n } } });
    if (duello != null) await st.put("de:" + id, duello);
    return { nick, id, token: r.j.token };
  }
  async function riservaTornei(quanti, da = 500) {
    const ids = await enigmi(quanti, { da, stato: "ok" });
    for (const id of ids) await R.ctx.storage.put("ris:" + id, { dest: "tornei" });
    return ids;
  }
  async function enigmi(quanti, { da = 1, stato = "ok" } = {}) {
    const st = R.ctx.storage; let n0 = (await st.get("qN")) || 0;
    const ids = [];
    for (let i = 0; i < quanti; i++) {
      const n = ++n0, parola = "parola" + String.fromCharCode(97 + ((da + i) % 26)) + (da + i);
      await st.put("q:" + String(n).padStart(9, "0"), { id: "aehtra-" + n, parola: parola.replace(/\d/g, (d) => "abcdefghij"[d]), indizi: ["uno", "due", "tre", "quattro", "cinque"], difficolta: "normal", stato, creato: new Date(Date.UTC(2026, 10, 1, 0, i)).toISOString(), categoria: i % 2 ? "Natura" : "Geografia" });
      ids.push("aehtra-" + n);
    }
    await st.put("qN", n0);
    return ids;
  }
  return { env, R, U, orologio, chiama, giocatore, enigmi, riservaTornei };
}
