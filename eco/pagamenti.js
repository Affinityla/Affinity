// Acquisti con soldi veri (App Store), dicembre 2026.
// Il telefono manda solo l'ID della transazione; il server chiede ad Apple (App Store Server API) i dettagli firmati
// e accredita monete o accesso a Surrexi una sola volta per transazione. Niente si fida di quello che dice il telefono.
// Segreti su Cloudflare: APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, APPLE_IAP_PRIVATE_KEY (file .p8), APPLE_BUNDLE_ID.
// Interruttore: cfg:pagamenti.attivi (admin, con conferma). Finché è spento la rotta risponde 503.
import * as C from "./config.js";
import * as L from "./ledger.js";

const J = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { "content-type": "application/json" } });
const b64u = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64uTesto = (t) => b64u(new TextEncoder().encode(t));
const daB64u = (t) => { const s = t.replace(/-/g, "+").replace(/_/g, "/"); return atob(s + "===".slice((s.length + 3) % 4)); };
const iso = (t) => new Date(t).toISOString();
const APPLE_PRODUZIONE = "https://api.storekit.itunes.apple.com";
const APPLE_SANDBOX = "https://api.storekit-sandbox.itunes.apple.com";
const leggiFirmato = (jws) => {
  const parti = String(jws || "").split(".");
  if (parti.length !== 3) throw Error("Dati Apple non validi.");
  return JSON.parse(daB64u(parti[1]));
};
const chiavePlus = (uid) => "plus:" + uid;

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
  for (const host of [APPLE_PRODUZIONE, APPLE_SANDBOX]) {
    const r = await chiama(host + "/inApps/v1/transactions/" + encodeURIComponent(id), { headers: { authorization: "Bearer " + jwt } });
    if (r.status === 404) continue;
    if (!r.ok) return { errore: "Apple non risponde (" + r.status + "): riprova tra poco.", status: 502 };
    const j = await r.json();
    try { return { info: leggiFirmato(j.signedTransactionInfo), sandbox: host === APPLE_SANDBOX }; } catch (e) { return { errore: "Risposta di Apple non leggibile.", status: 502 }; }
  }
  return { errore: "Acquisto non trovato da Apple.", status: 404 };
}

export async function statoPlus(st, uid, ora) {
  const p = await st.get(chiavePlus(uid));
  if (!p || p.scade <= ora || p.sandbox && !(await st.get("cfg:pagamenti"))?.sandbox) return null;
  return p;
}

// Rinnovi e revoche sono verificati con App Store. Se Apple non risponde,
// resta valida solo la scadenza già verificata. Le chiamate sono distanziate per account.
export async function aggiornaPlus(cx) {
  const { st, uid, ora, env } = cx;
  const k = chiavePlus(uid);
  const p = await st.get(k);
  if (!p || !configurato(env)) return;
  const appenaScaduto = p.scade <= ora && p.controllato < p.scade;
  if (!appenaScaduto && p.controllato + 15 * 60_000 > ora) return;
  if (p.sandbox && !(await st.get("cfg:pagamenti"))?.sandbox) return;
  const prenotato = await st.transaction(async txn => {
    const corrente = await txn.get(k);
    if (!corrente || corrente.originale !== p.originale || corrente.controllato !== p.controllato) return false;
    await txn.put(k, { ...corrente, controllato: ora });
    return true;
  });
  if (!prenotato) return;
  try {
    const host = p.sandbox ? APPLE_SANDBOX : APPLE_PRODUZIONE;
    const r = await (cx.chiamaApple || fetch)(host + "/inApps/v1/subscriptions/" + p.originale, {
      headers: { authorization: "Bearer " + await jwtApple(env, ora) },
    });
    if (!r.ok) return;
    const j = await r.json();
    if (j.bundleId !== env.APPLE_BUNDLE_ID || !Array.isArray(j.data)) return;
    let scade = 0, trovato = false;
    for (const gruppo of j.data) {
      for (const ultima of gruppo.lastTransactions || []) {
        if (String(ultima.originalTransactionId) !== p.originale) continue;
        const t = leggiFirmato(ultima.signedTransactionInfo);
        if (t.bundleId !== env.APPLE_BUNDLE_ID || t.productId !== C.PRODOTTO_PLUS ||
            String(t.originalTransactionId) !== p.originale) continue;
        trovato = true;
        if (t.revocationDate) continue;
        if (ultima.status === 1 && Number.isSafeInteger(t.expiresDate)) {
          scade = Math.max(scade, t.expiresDate);
        }
        if (ultima.status === 4 && ultima.signedRenewalInfo) {
          const rinnovo = leggiFirmato(ultima.signedRenewalInfo);
          if (String(rinnovo.originalTransactionId) === p.originale && Number.isSafeInteger(rinnovo.gracePeriodExpiresDate))
            scade = Math.max(scade, rinnovo.gracePeriodExpiresDate);
        }
      }
    }
    if (!trovato) return;
    await st.transaction(async txn => {
      const corrente = await txn.get(k);
      if (corrente?.originale === p.originale && corrente.controllato === ora && corrente.scade === p.scade) {
        await txn.put(k, { ...corrente, scade });
      }
    });
  } catch {
    // Alla prossima verifica si riprova, senza prolungare il diritto di accesso.
  }
}

// StoreKit associa questo identificativo al profilo che avvia l’acquisto.
// Apple lo restituisce nella transazione verificata.
async function contoApple(uid) {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode("affinity-plus:" + uid)));
  digest[6] = (digest[6] & 15) | 64;
  digest[8] = (digest[8] & 63) | 128;
  const h = Array.from(digest.subarray(0, 16), b => b.toString(16).padStart(2, "0")).join("");
  return [h.slice(0, 8), h.slice(8, 12), h.slice(12, 16), h.slice(16, 20), h.slice(20)].join("-");
}

async function attivaPlus(txn, uid, info, sandbox, ora) {
  const originale = String(info.originalTransactionId || "");
  if (!/^\d{5,30}$/.test(originale) || !Number.isSafeInteger(info.expiresDate) || info.expiresDate <= ora)
    return { errore: "L’abbonamento non è attivo.", status: 409 };
  const linea = "plus-titolare:" + (sandbox ? "test:" : "") + originale;
  const titolare = await txn.get(linea);
  if (titolare ? titolare !== uid : String(info.appAccountToken || "").toLowerCase() !== await contoApple(uid))
    return { errore: "Questo abbonamento appartiene a un altro account.", status: 409 };
  const prima = await txn.get(chiavePlus(uid));
  await txn.put(linea, uid);
  if (!prima || (!sandbox && prima.sandbox) || (prima.sandbox === sandbox && info.expiresDate >= prima.scade)) {
    await txn.put(chiavePlus(uid), { originale, sandbox, scade: info.expiresDate, controllato: ora });
  }
  return { prodotto: C.PRODOTTO_PLUS, plus: true };
}

// POST /api/acc/acquisto-verifica {transazione}
export async function verifica(cx, b) {
  const { st, uid, ora, env } = cx;
  if (!configurato(env) || !(await attivi(st))) return J({ errore: "I pagamenti non sono ancora attivi.", attivo: false }, 503);
  const id = String(b.transazione || "").replace(/\D/g, "").slice(0, 30);
  if (id.length < 5) return J({ errore: "Transazione mancante." }, 400);
  const gia = await st.get("iap:" + id);
  if (gia) {
    if (gia.uid !== uid) return J({ errore: "Questo acquisto appartiene a un altro account." }, 409);
    if (gia.esito.plus) await aggiornaPlus(cx);
    return J({ ok: true, duplicato: true, ...gia.esito, saldo: L.vista(await L.leggi(st, uid)) });
  }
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
    } else if (prodotto.plus) {
      esito = await attivaPlus(txn, uid, info, t.sandbox, ora);
      if (esito.errore) return J({ errore: esito.errore }, esito.status);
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
  const abilitati = configurato(cx.env) && await attivi(cx.st);
  return J({
    attivi: abilitati,
    prodotti: C.PRODOTTI_APPSTORE,
    ...(abilitati ? { contoApple: await contoApple(cx.uid) } : {}),
  });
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
