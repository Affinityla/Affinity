// Acquisti con soldi veri (App Store), dicembre 2026.
// Il telefono manda solo l'ID della transazione; il server chiede ad Apple (App Store Server API) i dettagli firmati
// e accredita monete o accesso ad Aethra una sola volta per transazione. Niente si fida di quello che dice il telefono.
// Segreti su Cloudflare: APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, APPLE_IAP_PRIVATE_KEY (file .p8), APPLE_BUNDLE_ID.
// Interruttore: cfg:pagamenti.attivi (admin, con conferma). Finché è spento la rotta risponde 503.
import * as C from "./config.js";
import * as L from "./ledger.js";

const J = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { "content-type": "application/json" } });
const b64u = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64uTesto = (t) => b64u(new TextEncoder().encode(t));
const daB64u = (t) => { const s = t.replace(/-/g, "+").replace(/_/g, "/"); return atob(s + "===".slice((s.length + 3) % 4)); };
const iso = (t) => new Date(t).toISOString();

export function configurato(env) {
  return !!(env && env.APPLE_IAP_KEY_ID && env.APPLE_IAP_ISSUER_ID && env.APPLE_IAP_PRIVATE_KEY && env.APPLE_BUNDLE_ID);
}
export async function attivi(st) { return !!((await st.get("cfg:pagamenti")) || {}).attivi; }

// JWT per l'App Store Server API (ES256 con la chiave .p8)
async function jwtApple(env, ora) {
  const pem = String(env.APPLE_IAP_PRIVATE_KEY).replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const chiave = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const testa = b64uTesto(JSON.stringify({ alg: "ES256", kid: env.APPLE_IAP_KEY_ID, typ: "JWT" }));
  const sec = Math.floor(ora / 1000);
  const corpo = b64uTesto(JSON.stringify({ iss: env.APPLE_IAP_ISSUER_ID, iat: sec, exp: sec + 1200, aud: "appstoreconnect-v1", bid: env.APPLE_BUNDLE_ID }));
  const firma = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, chiave, new TextEncoder().encode(testa + "." + corpo));
  return testa + "." + corpo + "." + b64u(firma);
}
// Chiede ad Apple la transazione (prima in produzione, poi nella sandbox delle prove)
async function transazioneApple(env, id, ora, chiama) {
  const jwt = await jwtApple(env, ora);
  for (const host of ["https://api.storekit.itunes.apple.com", "https://api.storekit-sandbox.itunes.apple.com"]) {
    const r = await chiama(host + "/inApps/v1/transactions/" + encodeURIComponent(id), { headers: { authorization: "Bearer " + jwt } });
    if (r.status === 404) continue;
    if (!r.ok) return { errore: "Apple non risponde (" + r.status + "): riprova tra poco.", status: 502 };
    const j = await r.json();
    const parti = String(j.signedTransactionInfo || "").split(".");
    if (parti.length !== 3) return { errore: "Risposta di Apple non valida.", status: 502 };
    try { return { info: JSON.parse(daB64u(parti[1])), sandbox: host.includes("sandbox") }; } catch (e) { return { errore: "Risposta di Apple non leggibile.", status: 502 }; }
  }
  return { errore: "Acquisto non trovato da Apple.", status: 404 };
}

// POST /api/acc/acquisto-verifica {transazione}
export async function verifica(cx, b) {
  const { st, uid, ora, env } = cx;
  if (!configurato(env) || !(await attivi(st))) return J({ errore: "I pagamenti non sono ancora attivi.", attivo: false }, 503);
  const id = String(b.transazione || "").replace(/\D/g, "").slice(0, 30);
  if (id.length < 5) return J({ errore: "Transazione mancante." }, 400);
  const gia = await st.get("iap:" + id);
  if (gia) return gia.uid === uid ? J({ ok: true, duplicato: true, ...gia.esito, saldo: L.vista(await L.leggi(st, uid)) }) : J({ errore: "Questo acquisto appartiene a un altro account." }, 409);
  const t = await transazioneApple(env, id, ora, cx.chiamaApple || fetch);
  if (t.errore) return J({ errore: t.errore }, t.status);
  const info = t.info, prodotto = C.PRODOTTI_APPSTORE[info.productId];
  if (info.bundleId !== env.APPLE_BUNDLE_ID) return J({ errore: "Acquisto di un'altra app." }, 400);
  if (String(info.transactionId) !== id) return J({ errore: "Transazione non corrispondente." }, 400);
  if (!prodotto) return J({ errore: "Prodotto sconosciuto." }, 400);
  if (info.revocationDate) return J({ errore: "Acquisto rimborsato o annullato." }, 409);
  if (t.sandbox && !((await st.get("cfg:pagamenti")) || {}).sandbox) return J({ errore: "Acquisto di prova (sandbox) non accettato." }, 409);
  const quantita = Math.max(1, Math.min(10, Math.floor(+info.quantity || 1)));
  return st.transaction(async (txn) => {
    const ancora = await txn.get("iap:" + id);
    if (ancora) return ancora.uid === uid ? J({ ok: true, duplicato: true, ...ancora.esito }) : J({ errore: "Questo acquisto appartiene a un altro account." }, 409);
    let esito, eco = await L.assicuraTxn(txn, uid, ora);
    if (prodotto.monete) {
      const m = await L.muoviTxn(txn, uid, { chiave: "iap:" + id, tipo: "acquisto", monete: prodotto.monete * quantita, rif: info.productId, nota: prodotto.euro + (t.sandbox ? " (prova)" : "") }, ora);
      eco = m.eco; esito = { prodotto: info.productId, monete: prodotto.monete * quantita };
    } else {
      const o = C.AETHRA_OFFERTE[prodotto.aethra], s = C.stagioneDi(ora);
      const a = (await txn.get("ae:" + uid)) || { pass: 0, crediti: 0, finoA: 0 };
      for (let i = 0; i < quantita; i++) {
        if (o.tipo === "pass") { a.pass = s.n; a.crediti += o.crediti || 0; }
        if (o.tipo === "crediti") a.crediti += o.crediti;
        if (o.tipo === "tempo") a.finoA = Math.max(a.finoA || 0, ora) + o.giorni * 86400000;
      }
      await txn.put("ae:" + uid, a);
      await L.muoviTxn(txn, uid, { chiave: "iap:" + id, tipo: "acquisto-aethra", monete: 0, rif: info.productId, nota: prodotto.euro + (t.sandbox ? " (prova)" : "") }, ora);
      esito = { prodotto: info.productId, aethra: prodotto.aethra };
    }
    await txn.put("iap:" + id, { uid, t: iso(ora), prodotto: info.productId, sandbox: t.sandbox, esito });
    return J({ ok: true, duplicato: false, ...esito, saldo: L.vista(eco) });
  });
}
// GET /api/acc/prodotti: cosa si può comprare e a quanto (l'app mostra comunque il prezzo che le dà l'App Store)
export async function prodotti(cx) {
  return J({ attivi: configurato(cx.env) && (await attivi(cx.st)), prodotti: C.PRODOTTI_APPSTORE });
}
// Admin: accendere o spegnere i pagamenti (e se accettare gli acquisti di prova della sandbox)
export async function admin(cx, b) {
  const { st, ora } = cx;
  const c = (await st.get("cfg:pagamenti")) || { attivi: false, sandbox: false, audit: [] };
  if (b.attivi != null) {
    if (b.attivi && b.conferma !== "ATTIVA PAGAMENTI") return J({ errore: "Per attivare scrivi conferma: «ATTIVA PAGAMENTI»." }, 400);
    c.attivi = !!b.attivi;
  }
  if (b.sandbox != null) c.sandbox = !!b.sandbox;
  if (b.attivi != null || b.sandbox != null) {
    c.audit = [...(c.audit || []), { t: iso(ora), chi: cx.nick, attivi: c.attivi, sandbox: c.sandbox }].slice(-50);
    await st.put("cfg:pagamenti", c);
  }
  return J({ ...c, configurato: configurato(cx.env) });
}
