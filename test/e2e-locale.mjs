// Uso: npx wrangler dev --local --port 8799 --var AFFINITY_TOKEN:tok-e2e-locale --persist-to /tmp/e2e-stato   poi   node test/e2e-locale.mjs
// NON puntarlo al server vero: accende le scritture (solo nel Worker locale) e le rispegne alla fine.
// Flusso end-to-end sul Worker vero (workerd locale, Durable Object con SQLite): account giocatore e admin
const B = "http://localhost:8799", K = "tok-e2e-locale";
const ok = (c, m) => { if (!c) { console.log("FALLITO:", m); process.exitCode = 1; } else console.log("ok  ", m); };
async function api(p, { t, corpo, h = {}, metodo } = {}) {
  const r = await fetch(B + p, { method: metodo || (corpo ? "POST" : "GET"), headers: { "content-type": "application/json", ...(t ? { authorization: "Bearer " + t } : {}), ...h }, body: corpo ? JSON.stringify(corpo) : undefined });
  let j = null; try { j = await r.json(); } catch (e) {}
  return { s: r.status, j };
}
const suf = Date.now().toString(36).slice(-5);
async function reg(nick) { const r = await api("/api/acc/registra", { corpo: { email: nick + suf + "@e2e.it", password: "password-e2e", nick: nick + suf, nome: nick } }); return { nick: nick + suf, t: r.j.token, id: r.j.profilo.id }; }
const ad = await reg("adm"), a = await reg("pla"), b = await reg("plb");
// admin con la pagina /api/admin (come nella realtà)
const fd = new URLSearchParams({ azione: "ruolo", nick: ad.nick, admin: "1" });
await fetch(B + "/api/admin?k=" + K, { method: "POST", body: fd });
ok((await api("/api/gestione/economia", { t: ad.t })).s === 200, "admin riconosciuto");
ok((await api("/api/gestione/economia", { t: a.t })).s === 403, "giocatore non è admin");
// progressi esistenti dei giocatori (salvataggio dell'app 1.16.0)
for (const g of [a, b]) await api("/api/acc/salva", { t: g.t, corpo: { dati: { nativa: { monete: 600, punti: 2400, aggiornato: 1 } } } });
let e = (await api("/api/acc/economia", { t: a.t })).j;
ok(e.modalita === "lettura" && e.anteprima.monete === 600 && e.saldo === null, "lettura e confronto prima dell'accensione");
// enigmi: 30 approvati gratis per i tornei + 5 nuovi da riservare
const lotto = []; for (let i = 0; i < 35; i++) lotto.push({ parola: "eedue" + suf + "x" + String.fromCharCode(97 + (i % 26)) + String.fromCharCode(97 + Math.floor(i / 26)), indizi: ["uno", "due", "tre", "quattro", "cinque"], difficolta: "normal" });
await api("/api/enigmi?k=" + K, { corpo: lotto });
const tutti = (await api("/api/enigmi?da=0&tutti=1&k=" + K)).j.enigmi.filter((x) => x.parola.startsWith("eedue" + suf));
for (const x of tutti.slice(0, 20)) await api("/api/gestione/enigma", { t: ad.t, corpo: { id: x.id, stato: "ok" } });
for (const x of tutti.slice(20, 30)) await api("/api/gestione/enigma", { t: ad.t, corpo: { id: x.id, stato: "ok", destinazione: "tornei" } });
for (const x of tutti.slice(30)) await api("/api/gestione/enigma", { t: ad.t, corpo: { id: x.id, stato: "ok", destinazione: "espansioni" } });
// espansione
let g = await api("/api/gestione/espansioni-genera", { t: ad.t, corpo: { taglia: "piccolo" } });
ok(g.s === 200, "bozza piccolo generata");
await api("/api/gestione/espansione-modifica", { t: ad.t, corpo: { id: g.j.id, titolo: "Prova E2E", prezzoMonete: 150 } });
ok((await api("/api/gestione/espansione-pubblica", { t: ad.t, corpo: { id: g.j.id } })).s === 200, "pubblicata");
const shop = (await api("/api/acc/espansioni", { t: a.t })).j;
ok(shop.pacchetti.some((p) => p.id === g.j.id && p.enigmi.length === 0 && p.numeroEnigmi === 5), "Shop senza contenuti prima dell'acquisto");
ok((await api("/api/acc/espansione-acquista", { t: a.t, corpo: { id: g.j.id } })).s === 503, "acquisto bloccato a scritture spente");
ok((await api("/api/gestione/economia", { t: ad.t, corpo: { scritture: true, conferma: "ATTIVA", nota: "e2e locale" } })).j.scritture === true, "scritture accese (solo in locale)");
const acq = await Promise.all([1, 2, 3, 4].map(() => api("/api/acc/espansione-acquista", { t: a.t, corpo: { id: g.j.id } })));
ok(acq.every((x) => x.s === 200) && acq.filter((x) => !x.j.gia).length === 1 && acq[0].j.enigmi.length === 5, "4 acquisti insieme: uno solo addebitato, contenuto consegnato");
e = (await api("/api/acc/economia", { t: a.t })).j;
ok(e.saldo.monete === 450 && e.saldo.xp === 2400, "saldo 600 − 150, XP migrata");
// proposta
const pr = await api("/api/enigma-proponi", { t: b.t, corpo: { parola: "farfalla" + suf.replace(/\d/g, ""), indizi: ["ali", "colori", "bruco", "volo", "fiori"] } });
ok(pr.s === 200 && pr.j.id.startsWith("prop-"), "proposta in coda admin");
ok(!(await api("/api/enigmi?da=0&tutti=1&k=" + K)).j.enigmi.some((x) => x.parola.startsWith("farfalla")), "Surrexi non la vede");
ok((await api("/api/gestione/proposta-decidi", { t: ad.t, corpo: { id: pr.j.id, azione: "rifiuta" } })).s === 400, "rifiuto senza motivo respinto");
ok((await api("/api/gestione/proposta-decidi", { t: ad.t, corpo: { id: pr.j.id, azione: "rifiuta", motivoCodice: "fatti", motivo: "il bruco non è un indizio corretto" } })).s === 200, "rifiutata con motivo");
ok((await api("/api/acc/proposte", { t: b.t })).j.proposte[0].stato === "rifiutata", "l'autore vede lo stato");
// torneo pubblico a punteggio con 4 giocatori, partenza alla scadenza simulata no: capienza 8, iscritti 8 non disponibili -> annullo admin e rimborso
const pv = (await api("/api/acc/torneo-preventivo", { t: a.t, corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 8 } })).j;
const cr = await Promise.all([1, 2].map(() => api("/api/acc/torneo-crea", { t: a.t, corpo: { preventivo: pv.nonce } })));
ok(cr.every((x) => x.s === 200) && cr[0].j.torneo.id === cr[1].j.torneo.id, "creazione doppia: un torneo");
const pi = (await api("/api/acc/torneo-preventivo-iscrizione", { t: b.t, corpo: { id: cr[0].j.torneo.id } })).j;
ok((await api("/api/acc/torneo-unisciti", { t: b.t, corpo: { id: cr[0].j.torneo.id, preventivo: pi.nonce } })).s === 200, "iscrizione con quota");
ok((await api("/api/acc/torneo-annulla", { t: a.t, corpo: { id: cr[0].j.torneo.id } })).s === 409, "il creatore non annulla con iscritti");
ok((await api("/api/gestione/torneo-annulla", { t: ad.t, corpo: { id: cr[0].j.torneo.id, motivo: "prova e2e" } })).s === 200, "annullato dall'admin");
const sa = (await api("/api/acc/economia", { t: a.t })).j.saldo.monete, sb = (await api("/api/acc/economia", { t: b.t })).j.saldo.monete;
ok(sa === 450 && sb === 600, "rimborsi completi: creatore " + sa + ", iscritto " + sb);
// salvataggio 1.16.0 intatto
const io = (await api("/api/acc/io", { t: b.t })).j;
ok(io.salvataggio.dati.nativa.monete === 600 && io.economia.monete === 600, "salvataggio originale intatto, economia nel campo nuovo");
await api("/api/gestione/economia", { t: ad.t, corpo: { scritture: false, nota: "fine e2e" } });
