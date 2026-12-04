import { percorsi, enigmi as catalogoPercorsi, applicaRevisione } from "../eco/percorsi.js";
// Prove automatiche di economia, espansioni, proposte e tornei.  Avvio:  node --import ./test/registra.mjs --test test/
import { test } from "node:test";
import assert from "node:assert/strict";
import { crea } from "./ambiente.mjs";
import * as C from "../eco/config.js";

const attiva = async (a, admin) => {
  const r = await a.chiama("/api/gestione/economia", { token: admin.token, corpo: { scritture: true, conferma: "ATTIVA", nota: "prova" } });
  assert.equal(r.status, 200, JSON.stringify(r.j)); assert.equal(r.j.scritture, true);
};
const saldo = async (a, g) => (await a.chiama("/api/acc/economia", { token: g.token })).j;
const eventiAddestramento = async (a) => [...a.R.ctx.storage.mem.keys()].filter((k) => /^(e:|l:)/.test(k) || k === "qErrori" || k === "qEliminati").length;

// ---------------- MIGRAZIONE ----------------
test("migrazione: sola lettura finché le scritture sono spente, poi una sola volta e senza toccare il salvataggio", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("anna", { monete: 340, punti: 5200, duello: 1137 });
  const h = await a.giocatore("bruno", { monete: 12, punti: 90 });
  const prima = structuredClone(await a.U.ctx.storage.get("d:" + g.id));
  let e = await saldo(a, g);
  assert.equal(e.modalita, "lettura"); assert.equal(e.saldo, null);
  assert.deepEqual(e.anteprima, { monete: 340, xp: 5200, rating: 1137, ratingVerificato: true });
  assert.equal(await a.U.ctx.storage.get("eco:" + g.id), undefined, "in lettura non si crea niente");
  assert.equal((await saldo(a, h)).anteprima.rating, 1000, "senza duelli del server: rating neutro");
  assert.equal((await saldo(a, h)).anteprima.ratingVerificato, false);
  await attiva(a, admin);
  // prima scrittura (una partita) => migrazione + partita
  const p = await a.chiama("/api/acc/partita-esito", { token: g.token, corpo: { partita: "p-000001", enigma: "aehtra-1", tentativi: 1, indizi: 1, secondi: 30, risolta: true } });
  assert.equal(p.status, 200, JSON.stringify(p.j));
  e = await saldo(a, g);
  assert.equal(e.saldo.monete, 340 + 32); assert.equal(e.saldo.xp, 5200 + 100); assert.equal(e.saldo.rating, 1137);
  const voci = e.cronologia.map((x) => x.tipo);
  assert.deepEqual(voci.sort(), ["migrazione", "partita"]);
  // la migrazione non si ripete
  await a.chiama("/api/acc/partita-esito", { token: g.token, corpo: { partita: "p-000002", enigma: "aehtra-2", tentativi: 3, indizi: 2, secondi: 30, risolta: true } });
  e = await saldo(a, g);
  assert.equal(e.cronologia.filter((x) => x.tipo === "migrazione").length, 1);
  assert.deepEqual(await a.U.ctx.storage.get("d:" + g.id), prima, "il salvataggio originale non cambia");
});

test("salvataggio dell'app 1.16.0 invariato; l'app nuova riceve monete del server", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("carla", { monete: 100, punti: 400 });
  await attiva(a, admin);
  await a.chiama("/api/acc/partita-esito", { token: g.token, corpo: { partita: "p-carla1", enigma: "aehtra-9", tentativi: 1, indizi: 1, secondi: 20, risolta: true } });
  // 1.16.0: nessuna intestazione => il dato del telefono resta com'è
  await a.chiama("/api/acc/salva", { token: g.token, corpo: { dati: { nativa: { monete: 99999, punti: 400 } } } });
  assert.equal((await a.U.ctx.storage.get("d:" + g.id)).dati.nativa.monete, 99999);
  // app nuova: vale il server
  await a.chiama("/api/acc/salva", { token: g.token, intestazioni: { "x-economia": "2" }, corpo: { dati: { nativa: { monete: 99999, punti: 400 } } } });
  assert.equal((await a.U.ctx.storage.get("d:" + g.id)).dati.nativa.monete, 132);
  const io = await a.chiama("/api/acc/io", { token: g.token });
  assert.equal(io.j.economia.monete, 132);
});

// ---------------- PARTITE ----------------
test("partite: importi calcolati dal server, idempotenti, XP una volta per enigma, tetto giornaliero", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("dario", { monete: 0 });
  await attiva(a, admin);
  const gioca = (pid, enigma, extra = {}) => a.chiama("/api/acc/partita-esito", { token: g.token, corpo: { partita: pid, enigma, tentativi: 1, indizi: 1, secondi: 20, risolta: true, monete: 999999, ...extra } });
  const [r1, r2] = await Promise.all([gioca("p-dup-1", "aehtra-1"), gioca("p-dup-1", "aehtra-1")]);
  assert.equal([r1.j.duplicato, r2.j.duplicato].filter(Boolean).length, 1, "stessa partita due volte insieme: un solo accredito");
  assert.equal((await saldo(a, g)).saldo.monete, 32, "il client non sceglie l'importo");
  assert.equal((await gioca("p-formato", "aehtra-2", { risolta: "true" })).status, 400);
  assert.equal((await gioca("p-formato", "aehtra-2", { extraSvelati: -1 })).status, 400);
  const riv = await gioca("p-dup-2", "aehtra-1");
  assert.equal(riv.j.xp, 0, "la rivincita non riaccredita XP"); assert.equal(riv.j.monete, 0, "né monete");
  assert.equal((await gioca("p-bad", "aehtra-2", { indizi: 9 })).status, 400);
  for (let i = 0; i < 25; i++) await gioca("p-cap-" + i, "aehtra-c" + i);
  assert.equal((await saldo(a, g)).saldo.monete, C.TETTO_MONETE_PARTITE_GIORNO, "tetto giornaliero delle monete dalle partite");
});

// ---------------- ESPANSIONI ----------------
test("espansioni: pool, bozza, revisione, pubblicazione, acquisto sicuro", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("elena", { monete: 1000 });
  const povero = await a.giocatore("franco", { monete: 20 });
  const gratis = await a.enigmi(3, { da: 1 });            // già approvati e gratuiti
  const nuovi = await a.enigmi(7, { da: 50, stato: "nuovo" });
  // un enigma già gratuito non può diventare di un'espansione
  let r = await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: gratis[0], stato: "ok", destinazione: "espansioni" } });
  assert.equal(r.status, 409);
  const eventiPrima = await eventiAddestramento(a);
  for (const id of nuovi) assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id, stato: "ok", destinazione: "espansioni" } })).status, 200);
  // riservati: mai nella lista gratuita (né nuova né vecchia)
  const lista = (await a.chiama("/api/enigmi?approvati=1")).j.enigmi.map((x) => x.id);
  for (const id of nuovi) assert.ok(!lista.includes(id));
  const vecchia = (await a.chiama("/api/enigmi?da=0")).j;
  for (const id of nuovi) { assert.ok(!vecchia.enigmi.some((x) => x.id === id)); assert.ok(vecchia.scartati.includes(id)); }
  // non autorizzati
  assert.equal((await a.chiama("/api/gestione/espansioni", { token: g.token })).status, 403);
  assert.equal((await a.chiama("/api/gestione/espansioni")).status, 403);
  r = await a.chiama("/api/gestione/espansioni", { token: admin.token });
  assert.deepEqual(r.j.disponibili, { piccolo: 1, medio: 0, grande: 0 });
  // medio: non bastano => niente bozza, niente enigmi bloccati
  r = await a.chiama("/api/gestione/espansioni-genera", { token: admin.token, corpo: { taglia: "medio" } });
  assert.equal(r.status, 409);
  assert.equal((await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.pacchetti.length, 0);
  r = await a.chiama("/api/gestione/espansioni-genera", { token: admin.token, corpo: { taglia: "piccolo" } });
  assert.equal(r.status, 200); const id = r.j.id;
  // gli stessi enigmi non entrano in un secondo pacchetto
  assert.equal((await a.chiama("/api/gestione/espansioni-genera", { token: admin.token, corpo: { taglia: "piccolo" } })).status, 409);
  // la bozza non si vede nello Shop
  assert.equal((await a.chiama("/api/acc/espansioni", { token: g.token })).j.pacchetti.length, 0);
  r = await a.chiama("/api/gestione/espansione-modifica", { token: admin.token, corpo: { id, titolo: "Le terre lontane", prezzoMonete: 120, descrizione: "Cinque enigmi" } });
  assert.equal(r.status, 200);
  r = await a.chiama("/api/gestione/espansione-pubblica", { token: admin.token, corpo: { id } });
  assert.equal(r.status, 200); assert.equal(r.j.pacchetto.stato, "pronto");
  assert.ok(r.j.pacchetto.audit.some((x) => x.chi === "admin1" && x.azione === "pubblicato"), "audit con il nome dell'admin");
  // prima dell'acquisto: nessuna parola né indizio
  const shop = await a.chiama("/api/acc/espansioni", { token: g.token });
  const testo = JSON.stringify(shop.j);
  assert.equal(shop.j.pacchetti[0].numeroEnigmi, 5); assert.equal(shop.j.pacchetti[0].possiede, false);
  assert.ok(!/paroli|uno|quattro|cinque"/.test(testo.replace(/"descrizione":"[^"]*"/, "")), "niente parole o indizi prima dell'acquisto");
  // scritture spente: niente acquisti
  assert.equal((await a.chiama("/api/acc/espansione-acquista", { token: g.token, corpo: { id } })).status, 503);
  await attiva(a, admin);
  // saldo insufficiente
  r = await a.chiama("/api/acc/espansione-acquista", { token: povero.token, corpo: { id } });
  assert.equal(r.status, 402); assert.equal((await saldo(a, povero)).saldo.monete, 20);
  // richieste concorrenti e duplicate: un solo addebito
  const tante = await Promise.all(Array.from({ length: 6 }, () => a.chiama("/api/acc/espansione-acquista", { token: g.token, corpo: { id, prezzoMonete: 1 } })));
  assert.ok(tante.every((x) => x.status === 200));
  assert.equal(tante.filter((x) => !x.j.gia).length, 1);
  const e = await saldo(a, g);
  assert.equal(e.saldo.monete, 1000 - 120, "prezzo deciso dal server, addebitato una volta");
  assert.equal(e.cronologia.filter((x) => x.tipo === "espansione").length, 1);
  const mio = (await a.chiama("/api/acc/espansioni", { token: g.token })).j.pacchetti[0];
  assert.equal(mio.possiede, true); assert.equal(mio.enigmi.length, 5); assert.equal(mio.enigmi[0].indizi.length, 5);
  // ritirato dallo Shop: chi l'ha comprato lo tiene
  await a.chiama("/api/gestione/espansione-ritira", { token: admin.token, corpo: { id, motivo: "prova" } });
  assert.equal((await a.chiama("/api/acc/espansioni", { token: g.token })).j.pacchetti[0].possiede, true);
  assert.equal((await a.chiama("/api/acc/espansioni", { token: povero.token })).j.pacchetti.length, 0);
  assert.equal(await eventiAddestramento(a), eventiPrima, "nessun dato di addestramento toccato");
});

test("espansioni: la generazione automatica parte solo con abbastanza enigmi", async () => {
  const { autoGenera } = await import("../eco/raccolta.js");
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  await a.chiama("/api/gestione/espansioni-auto", { token: admin.token, corpo: { auto: true } });
  const nuovi = await a.enigmi(4, { da: 10, stato: "nuovo" });
  for (const id of nuovi) await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id, stato: "ok", destinazione: "espansioni" } });
  assert.deepEqual(await autoGenera(a.R.ctx.storage, Date.now()), [], "4 enigmi: niente bozza");
  const altri = await a.enigmi(1, { da: 30, stato: "nuovo" });
  await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: altri[0], stato: "ok", destinazione: "espansioni" } });
  const fatti = await autoGenera(a.R.ctx.storage, Date.now());
  assert.equal(fatti.length, 1);
  const p = (await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.pacchetti[0];
  assert.equal(p.stato, "bozza", "mai pubblicata da sola"); assert.equal(p.taglia, "piccolo");
  assert.deepEqual(await autoGenera(a.R.ctx.storage, Date.now()), []);
});

// ---------------- PROPOSTE ----------------
test("proposte: coda admin prima di Surrexi, motivazione, cronologia, stato per l'autore", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("gaia");
  const altro = await a.giocatore("ivo");
  const eventiPrima = await eventiAddestramento(a);
  const proponi = (parola) => a.chiama("/api/enigma-proponi", { token: g.token, corpo: { parola, indizi: ["animale", "domestico", "miagola", "baffi", "fusa"] } });
  let r = await proponi("gatto"); assert.equal(r.status, 200); const p1 = r.j.id;
  assert.ok(p1.startsWith("prop-"));
  assert.equal((await proponi("gatto")).status, 409, "doppione in attesa");
  // Surrexi (il pod) non la vede
  const pod = (await a.chiama("/api/enigmi?da=0&tutti=1&k=segreto-di-prova")).j;
  assert.ok(!pod.enigmi.some((x) => x.parola === "gatto"));
  assert.equal((await a.chiama("/api/enigmi-da-rivedere?k=segreto-di-prova")).j.enigmi.length, 0);
  // l'admin la vede nella schermata di sempre
  const rev = (await a.chiama("/api/gestione/enigmi?filtro=nuovi", { token: admin.token })).j;
  assert.ok(rev.enigmi.some((x) => x.id === p1 && x.autore === "gaia"));
  // autorizzazioni
  assert.equal((await a.chiama("/api/gestione/proposta-decidi", { token: g.token, corpo: { id: p1, azione: "approva" } })).status, 403);
  // rifiuto senza motivo: no
  assert.equal((await a.chiama("/api/gestione/elimina", { token: admin.token, corpo: { id: p1, motivo: "" } })).status, 400);
  r = await a.chiama("/api/gestione/elimina", { token: admin.token, corpo: { id: p1, motivo: "indizi troppo facili", motivoCodice: "progressione" } });
  assert.equal(r.status, 200);
  let mie = (await a.chiama("/api/acc/proposte", { token: g.token })).j.proposte;
  assert.equal(mie[0].stato, "rifiutata"); assert.match(mie[0].motivo, /indizi troppo facili/);
  assert.ok(!JSON.stringify(mie).includes("admin1"), "l'autore non vede dati dell'admin");
  const reg = await a.R.ctx.storage.get("pr:000000001");
  assert.equal(reg.storia.at(-1).chi, "admin1"); assert.deepEqual(reg.originale.parola, "gatto");
  // decisione ripetuta: già decisa
  assert.equal((await a.chiama("/api/gestione/proposta-decidi", { token: admin.token, corpo: { id: p1, azione: "approva" } })).status, 409);
  assert.equal(await eventiAddestramento(a), eventiPrima, "rifiuto: niente arriva a Surrexi");
  // seconda proposta: inviata a Surrexi (stesso percorso di «Rifai»)
  const p2 = (await proponi("cane")).j.id;
  r = await a.chiama("/api/gestione/rifai", { token: admin.token, corpo: { id: p2, motivo: "migliora il terzo indizio" } });
  assert.equal(r.status, 200);
  const daRivedere = (await a.chiama("/api/enigmi-da-rivedere?k=segreto-di-prova")).j.enigmi;
  assert.equal(daRivedere.length, 1); assert.equal(daRivedere[0].parola, "cane");
  mie = (await a.chiama("/api/acc/proposte", { token: g.token })).j.proposte;
  assert.equal(mie.find((x) => x.id === p2).stato, "in_revisione_aethra");
  // terza: approvata direttamente, premio una sola volta
  const p3 = (await proponi("topo")).j.id;
  r = await a.chiama("/api/gestione/proposta-decidi", { token: admin.token, corpo: { id: p3, azione: "approva" } });
  assert.equal(r.status, 200);
  await a.chiama("/api/gestione/proposta-decidi", { token: admin.token, corpo: { id: p3, azione: "approva" } });
  const regali = (await a.U.ctx.storage.get("r:" + g.id)) || [];
  assert.equal(regali.filter((x) => x.monete === 50).length, 1);
  assert.ok((await a.chiama("/api/enigmi?approvati=1")).j.enigmi.some((x) => x.parola === "topo"));
  // quarta: cancellata dall'admin; quinta: ritirata dall'autore
  const p4 = (await proponi("lupo")).j.id;
  assert.equal((await a.chiama("/api/gestione/proposta-decidi", { token: admin.token, corpo: { id: p4, azione: "cancella", motivo: "spam" } })).status, 200);
  const p5 = (await proponi("orso")).j.id;
  assert.equal((await a.chiama("/api/acc/proposta-ritira", { token: altro.token, corpo: { id: p5 } })).status, 404, "solo l'autore ritira");
  assert.equal((await a.chiama("/api/acc/proposta-ritira", { token: g.token, corpo: { id: p5 } })).status, 200);
  mie = (await a.chiama("/api/acc/proposte", { token: g.token })).j.proposte;
  assert.equal(mie.find((x) => x.id === p4).stato, "cancellata"); assert.equal(mie.find((x) => x.id === p5).stato, "cancellata");
});

// ---------------- TORNEI ----------------
async function preparaTorneo(a, { formato = "punteggio", visibilita = "pubblico", capienza = 8, giocatori = 8, monete = 500 } = {}) {
  const admin = await a.giocatore("admin1", { admin: true });
  await a.enigmi(10, { da: 100 });
  await a.riservaTornei(60, 200);
  await attiva(a, admin);
  const creatore = await a.giocatore("crea", { monete: 1000 });
  const g = [];
  for (let i = 0; i < giocatori; i++) g.push(await a.giocatore("gioc" + i, { monete }));
  const pr = await a.chiama("/api/acc/torneo-preventivo", { token: creatore.token, corpo: { formato, visibilita, capienza } });
  assert.equal(pr.status, 200, JSON.stringify(pr.j));
  const c = await a.chiama("/api/acc/torneo-crea", { token: creatore.token, corpo: { preventivo: pr.j.nonce } });
  assert.equal(c.status, 200, JSON.stringify(c.j));
  return { admin, creatore, g, pr: pr.j, t: c.j.torneo };
}
const iscrivi = async (a, g, t) => {
  const p = await a.chiama("/api/acc/torneo-preventivo-iscrizione", { token: g.token, corpo: { id: t.id, codice: t.codice } });
  if (p.status !== 200) return p;
  return a.chiama("/api/acc/torneo-unisciti", { token: g.token, corpo: { id: t.id, preventivo: p.j.nonce } });
};
const somma = (a, b) => a + b;

test("tornei: preventivo e nonce (convalida, manomissione, altro utente, scadenza, doppio invio)", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  await a.enigmi(20, { da: 1 });
  await a.riservaTornei(20, 300);
  const g = await a.giocatore("luca", { monete: 500 }), h = await a.giocatore("mara", { monete: 500 });
  assert.equal((await a.chiama("/api/acc/torneo-preventivo", { token: g.token, corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 10 } })).status, 400);
  assert.equal((await a.chiama("/api/acc/torneo-preventivo", { corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 8 } })).status, 401);
  const pr = (await a.chiama("/api/acc/torneo-preventivo", { token: g.token, corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 8 } })).j;
  assert.equal(pr.costo, 200); assert.equal(pr.quota, 20); assert.equal(pr.montepremi, 144); assert.deepEqual(pr.premi, [72, 43, 28].map((x, i) => i === 0 ? 144 - 43 - 28 : x));
  assert.equal(pr.premi.reduce(somma), pr.montepremi);
  assert.equal((await a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: pr.nonce } })).status, 503, "scritture spente");
  await attiva(a, admin);
  const falso = pr.nonce.replace(/^(.)/, (c) => (c === "A" ? "B" : "A"));
  assert.equal((await a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: falso } })).status, 400);
  assert.equal((await a.chiama("/api/acc/torneo-crea", { token: h.token, corpo: { preventivo: pr.nonce } })).status, 400, "nonce di un altro");
  const due = await Promise.all([1, 2, 3].map(() => a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: pr.nonce } })));
  assert.ok(due.every((x) => x.status === 200));
  assert.equal(new Set(due.map((x) => x.j.torneo.id)).size, 1);
  assert.equal((await saldo(a, g)).saldo.monete, 300, "costo di creazione addebitato una volta");
  const pr2 = (await a.chiama("/api/acc/torneo-preventivo", { token: g.token, corpo: { formato: "eliminazione", visibilita: "pubblico", capienza: 8 } })).j;
  a.orologio.ora += C.NONCE_SCADENZA_MS + 1000;
  assert.equal((await a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: pr2.nonce } })).status, 409, "preventivo scaduto");
  assert.equal((await saldo(a, g)).saldo.monete, 300);
});

test("tornei: iscrizioni concorrenti sull'ultimo posto, saldo insufficiente, uscita prima dell'inizio", async () => {
  const a = crea();
  const { g, t, creatore } = await preparaTorneo(a, { capienza: 8, giocatori: 10 });
  const povero = await a.giocatore("povero", { monete: 5 });
  assert.equal((await iscrivi(a, povero, t)).status, 402);
  for (let i = 0; i < 6; i++) assert.equal((await iscrivi(a, g[i], t)).status, 200);
  // esce e rientra: un solo rimborso, un solo addebito netto
  await a.chiama("/api/acc/torneo-esci", { token: g[0].token, corpo: { id: t.id } });
  await a.chiama("/api/acc/torneo-esci", { token: g[0].token, corpo: { id: t.id } });
  assert.equal((await saldo(a, g[0])).saldo.monete, 500);
  // 3 posti, 4 richieste insieme
  const prev = await Promise.all([g[0], g[6], g[7], g[8]].map((x) => a.chiama("/api/acc/torneo-preventivo-iscrizione", { token: x.token, corpo: { id: t.id } })));
  const ris = await Promise.all([g[0], g[6], g[7], g[8]].map((x, i) => a.chiama("/api/acc/torneo-unisciti", { token: x.token, corpo: { id: t.id, preventivo: prev[i].j.nonce } })));
  assert.equal(ris.filter((x) => x.status === 200).length, 3);
  assert.equal(ris.filter((x) => x.status === 409).length, 1);
  const stato = (await a.chiama("/api/acc/torneo-stato?id=" + t.id, { token: creatore.token })).j.torneo;
  assert.equal(stato.posti, 8); assert.equal(stato.stato, "in_corso");
  const pagato = (await Promise.all([g[0], g[6], g[7], g[8]].map((x) => saldo(a, x)))).map((x) => (x.saldo || x.anteprima).monete);
  assert.equal(pagato.filter((m) => m === 480).length, 3); assert.equal(pagato.filter((m) => m === 500).length, 1, "chi non è entrato non paga");
  assert.equal((await a.U.ctx.storage.get("tr:" + t.id)).iscritti.length, 8, "mai oltre la capienza");
});

async function giocaPunteggio(a, g, t, i, { risolvi = true, indizi = 1, attesa = 10 } = {}) {
  const parola = (await a.U.ctx.storage.get("tr:" + t.id)).enigmi[i].parola;
  await a.chiama("/api/acc/torneo-mossa", { token: g.token, corpo: { id: t.id, indice: i, azione: "apri" } });
  for (let k = 1; k < indizi; k++) await a.chiama("/api/acc/torneo-mossa", { token: g.token, corpo: { id: t.id, indice: i, azione: "indizio" } });
  a.orologio.ora += attesa * 1000;
  return a.chiama("/api/acc/torneo-mossa", { token: g.token, corpo: { id: t.id, indice: i, azione: risolvi ? "prova" : "arrenditi", parola: risolvi ? parola.toUpperCase() : "" } });
}

test("tornei a punteggio: soluzione nascosta, timeout, abbandono, pari merito, premi esatti e idempotenti", async () => {
  const a = crea();
  const { g, t, creatore, admin } = await preparaTorneo(a, { capienza: 8, giocatori: 8 });
  for (const x of g) assert.equal((await iscrivi(a, x, t)).status, 200);
  // prima di aprire l'enigma nessuna soluzione e nessun indizio
  let st = (await a.chiama("/api/acc/torneo-stato?id=" + t.id, { token: g[0].token })).j.torneo;
  assert.equal(st.stato, "in_corso"); assert.equal(st.mio.enigmi[0].stato, "da_aprire");
  const segreto = (await a.U.ctx.storage.get("tr:" + t.id)).enigmi.map((e) => e.parola);
  assert.ok(segreto.every((p) => !JSON.stringify(st).includes(p)));
  // non si salta avanti
  assert.equal((await a.chiama("/api/acc/torneo-mossa", { token: g[0].token, corpo: { id: t.id, indice: 2, azione: "apri" } })).status, 409);
  // g0 e g1 identici => pari merito; g2 un indizio in più; g3 lento; g4 abbandona; g5 riconnessione oltre il tempo; altri non giocano
  for (let i = 0; i < 5; i++) {
    for (const x of [g[0], g[1]]) { const r = await giocaPunteggio(a, x, t, i, { attesa: 10 }); assert.equal(r.j.giusta, true); a.orologio.ora -= 10000; }
    a.orologio.ora += 10000;
  }
  st = (await a.chiama("/api/acc/torneo-stato?id=" + t.id, { token: g[0].token })).j.torneo;
  assert.equal(st.mio.enigmi[0].soluzione, segreto[0], "la soluzione si vede solo dopo aver finito");
  for (let i = 0; i < 5; i++) await giocaPunteggio(a, g[2], t, i, { indizi: 2 });
  for (let i = 0; i < 5; i++) await giocaPunteggio(a, g[3], t, i, { indizi: 2, attesa: 70 });
  await giocaPunteggio(a, g[4], t, 0);
  await a.chiama("/api/acc/torneo-esci", { token: g[4].token, corpo: { id: t.id } });
  await a.chiama("/api/acc/torneo-mossa", { token: g[5].token, corpo: { id: t.id, indice: 0, azione: "apri" } });
  a.orologio.ora += (C.SECONDI_ENIGMA + 5) * 1000; // «si disconnette» oltre il tempo dell'enigma
  st = (await a.chiama("/api/acc/torneo-stato?id=" + t.id, { token: g[5].token })).j.torneo;
  assert.equal(st.mio.enigmi[0].stato, "finito", "al rientro l'enigma è scaduto");
  // fine del torneo per tempo
  a.orologio.ora = Date.parse(st.fine) + 1000;
  const fine = (await a.chiama("/api/acc/torneo-risultato", { token: g[0].token, corpo: { id: t.id } })).j;
  assert.equal(fine.concluso, true);
  const cl = fine.risultato.classifica;
  assert.equal(cl[0].posizione, 1); assert.equal(cl[1].posizione, 1, "pari merito");
  const mp = fine.risultato.montepremi;
  assert.equal(mp, C.montepremiDa(8 * 20));
  assert.equal(cl.map((x) => x.premio).reduce(somma), mp, "i premi sommano esattamente il montepremi");
  assert.equal(cl[0].premio + cl[1].premio, C.premiEffettivi("punteggio", 8, 8, mp).slice(0, 2).reduce(somma));
  assert.ok(Math.abs(cl[0].premio - cl[1].premio) <= 1);
  assert.equal(cl[2].nick, "gioc2");
  // ripetere avanzamento/risultato non paga due volte
  const s0 = (await saldo(a, g[0])).saldo.monete;
  await a.chiama("/api/acc/torneo-risultato", { token: g[0].token, corpo: { id: t.id } });
  await a.chiama("/api/acc/tornei", { token: g[0].token });
  assert.equal((await saldo(a, g[0])).saldo.monete, s0);
  assert.equal((await saldo(a, g[0])).cronologia.filter((x) => x.tipo === "torneo-premio").length, 1);
  // dopo la fine nessuno annulla
  assert.equal((await a.chiama("/api/gestione/torneo-annulla", { token: admin.token, corpo: { id: t.id, motivo: "tardi" } })).status, 409);
  // monete totali conservate: quote entrate = premi + trattenuta
  assert.equal(8 * 20, mp + fine.risultato.trattenuta);
  void creatore;
});

test("tornei: annullamento dell'admin e alla scadenza rimborsano tutto, una volta sola", async () => {
  const a = crea();
  const { g, t, creatore, admin } = await preparaTorneo(a, { capienza: 16, giocatori: 5 });
  for (const x of g.slice(0, 5)) await iscrivi(a, x, t);
  // il creatore non può annullare con iscritti
  assert.equal((await a.chiama("/api/acc/torneo-annulla", { token: creatore.token, corpo: { id: t.id } })).status, 409);
  assert.equal((await a.chiama("/api/acc/torneo-annulla", { token: g[0].token, corpo: { id: t.id } })).status, 403);
  assert.equal((await a.chiama("/api/gestione/torneo-annulla", { token: g[0].token, corpo: { id: t.id } })).status, 403);
  const r = await Promise.all([1, 2].map(() => a.chiama("/api/gestione/torneo-annulla", { token: admin.token, corpo: { id: t.id, motivo: "prova" } })));
  assert.ok(r.every((x) => x.status === 200));
  for (const x of g.slice(0, 5)) assert.equal((await saldo(a, x)).saldo.monete, 500);
  assert.equal((await saldo(a, creatore)).saldo.monete, 1000);
  // Un torneo preesistente mantiene le condizioni già accettate dagli iscritti.
  const pr = (await a.chiama("/api/acc/torneo-preventivo", { token: creatore.token, corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 8 } })).j;
  const t2 = (await a.chiama("/api/acc/torneo-crea", { token: creatore.token, corpo: { preventivo: pr.nonce } })).j.torneo;
  const storico = await a.U.ctx.storage.get('tr:'+t2.id);
  delete storico.rivaliAmmessi;
  await a.U.ctx.storage.put('tr:'+t2.id,storico);
  for (const x of g.slice(0, 3)) await iscrivi(a, x, t2);
  a.orologio.ora += (C.ISCRIZIONI_ORE * 3600 + 10) * 1000;
  await a.U.alarm();
  const fine = (await a.chiama("/api/acc/torneo-risultato", { token: g[0].token, corpo: { id: t2.id } })).j;
  assert.equal(fine.stato, "annullato");
  for (const x of g.slice(0, 3)) assert.equal((await saldo(a, x)).saldo.monete, 500);
  assert.equal((await saldo(a, creatore)).saldo.monete, 1000);
  await a.U.alarm();
  assert.equal((await saldo(a, creatore)).cronologia.filter((x) => x.tipo === "torneo-rimborso-creazione").length, 2, "uno per torneo");
});

test("tornei a eliminazione: tabellone con bye, abbandono, spareggio e premi", async () => {
  const a = crea();
  const { g, t } = await preparaTorneo(a, { formato: "eliminazione", capienza: 8, giocatori: 6 });
  for (const x of g.slice(0, 6)) await iscrivi(a, x, t);
  a.orologio.ora += (C.ISCRIZIONI_ORE * 3600 + 10) * 1000; // parte con 6 su 8: due bye
  let tr = null;
  await a.chiama("/api/acc/tornei", { token: g[0].token });
  tr = await a.U.ctx.storage.get("tr:" + t.id);
  assert.equal(tr.stato, "in_corso");
  assert.equal(tr.tabellone.sfide[0].filter((s) => s.bye).length, 2);
  // gioca i turni: in ogni sfida "a" risolve con 1 indizio, "b" con 3; nella prima sfida vera "b" abbandona; in un'altra pareggio pieno
  let giro = 0;
  while (tr.stato === "in_corso" && giro++ < 10) {
    const turno = tr.tabellone.sfide.at(-1);
    let pari = giro === 1;
    for (const s of turno) {
      if (s.vincitore || s.bye) continue;
      const ga = g.find((x) => x.id === s.a), gb = g.find((x) => x.id === s.b);
      const parola = tr.enigmi[s.enigma].parola;
      await a.chiama("/api/acc/torneo-mossa", { token: ga.token, corpo: { id: t.id, azione: "apri" } });
      await a.chiama("/api/acc/torneo-mossa", { token: gb.token, corpo: { id: t.id, azione: "apri" } });
      if (pari) { // stessi indizi, tentativi e tempo
        await a.chiama("/api/acc/torneo-mossa", { token: ga.token, corpo: { id: t.id, parola } });
        await a.chiama("/api/acc/torneo-mossa", { token: gb.token, corpo: { id: t.id, parola } });
        pari = false; continue;
      }
      await a.chiama("/api/acc/torneo-mossa", { token: gb.token, corpo: { id: t.id, azione: "indizio" } });
      a.orologio.ora += 5000;
      await a.chiama("/api/acc/torneo-mossa", { token: ga.token, corpo: { id: t.id, parola } });
      await a.chiama("/api/acc/torneo-esci", { token: gb.token, corpo: { id: t.id } });
    }
    a.orologio.ora += (C.SECONDI_ENIGMA + C.SECONDI_RICONNESSIONE + 1) * 1000;
    await a.U.alarm();
    tr = await a.U.ctx.storage.get("tr:" + t.id);
    // risolve gli spareggi aperti (il primo arrivato vince)
    for (const s of tr.tabellone.sfide.at(-1)) if (s.spareggio && !s.vincitore) {
      const ga = g.find((x) => x.id === s.a);
      await a.chiama("/api/acc/torneo-mossa", { token: ga.token, corpo: { id: t.id, parola: tr.enigmi[s.enigma].parola } });
    }
    a.orologio.ora += (C.SECONDI_ENIGMA + C.SECONDI_RICONNESSIONE + 1) * 1000;
    await a.U.alarm();
    tr = await a.U.ctx.storage.get("tr:" + t.id);
  }
  assert.equal(tr.stato, "concluso");
  assert.ok(tr.tabellone.sfide.flat().some(s => s.serie?.storia.some(m => !m.vincitore)), "La manche pari viene registrata");
  const cl = tr.risultato.classifica;
  assert.equal(cl.filter((x) => x.posizione === 1).length, 1);
  assert.equal(cl.filter((x) => x.posizione === 3).length, 2, "semifinalisti a pari merito");
  const mp = C.montepremiDa(6 * 25);
  assert.equal(cl.map((x) => x.premio).reduce(somma), mp);
  // nessuna moneta creata o persa: quote = premi + trattenuta
  assert.equal(6 * 25, mp + tr.risultato.trattenuta);
});

test("Party con amici: niente quota, niente montepremi, rating invariato, solo con il codice", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  await a.enigmi(20, { da: 1 });
  const g = await a.giocatore("nora", { monete: 100, duello: 1200 }), h = await a.giocatore("otto", { monete: 100 }), x = await a.giocatore("pia", { monete: 100 });
  const pr = (await a.chiama("/api/acc/torneo-preventivo", { token: g.token, corpo: { formato: "punteggio", visibilita: "party", capienza: 4 } })).j;
  assert.equal(pr.costo, 0); assert.equal(pr.quota, 0); assert.equal(pr.montepremi, 0);
  const t = (await a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: pr.nonce } })).j.torneo; // funziona anche a scritture spente
  assert.ok(t.codice);
  assert.ok(!(await a.chiama("/api/acc/tornei", { token: x.token })).j.tornei.some((y) => y.id === t.id), "il Party non è pubblico");
  assert.equal((await a.chiama("/api/acc/torneo-preventivo-iscrizione", { token: h.token, corpo: { id: t.id } })).status, 403);
  assert.equal((await iscrivi(a, h, t)).status, 200);
  assert.equal((await a.chiama("/api/acc/torneo-stato?id=" + t.id, { token: x.token })).status, 403);
  await attiva(a, admin);
  assert.equal((await saldo(a, h)).anteprima.monete, 100);
  void x;
});

test("regole pure: Elo K 32/20, ripartizioni, pari merito, tabellone", () => {
  const r1 = C.nuovoRating(1000, 1000, 0, 0); assert.equal(r1.deltaVincitore, 16);
  const r2 = C.nuovoRating(1000, 1000, 25, 25); assert.equal(r2.deltaVincitore, 10);
  for (const [f, caps] of Object.entries(C.CAPIENZE.pubblico)) for (const c of caps) {
    const p = C.preventivoTorneo("pubblico", f, c);
    assert.equal(p.premi.reduce(somma), p.montepremi); assert.equal(p.montepremi + p.commissione, p.quota * c);
  }
  const cl = C.classificaPunteggio([{ id: "a", punti: 10, risolti: 1, tempo: 5, ordine: 2 }, { id: "b", punti: 10, risolti: 1, tempo: 5, ordine: 1 }, { id: "c", punti: 5, risolti: 1, tempo: 5, ordine: 3 }]);
  const q = C.distribuisciPremi(cl, [50, 31, 19]);
  assert.equal(q.a + q.b + q.c, 100); assert.equal(q.b, 41); assert.equal(q.a, 40);
  const tb = C.generaTabellone(["1", "2", "3", "4", "5", "6"]);
  assert.equal(tb.dimensione, 8); assert.ok(tb.turno1.every((s) => s.a || s.b)); assert.ok(!tb.turno1.some((s) => !s.a && !s.b));
});

test("rating classificata: dal registro, K 32 poi 20, una volta per duello; amichevoli e bot non contano", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const v = await a.giocatore("vale", { duello: 1100 }), p = await a.giocatore("pino");
  await attiva(a, admin);
  const d = { codice: "1234", t: 1, a: { id: v.id }, b: { id: p.id } };
  await a.U.eloDuello(d, v.id);
  await a.U.eloDuello({ codice: "1234", t: 1, a: { id: v.id }, b: { id: p.id } }, v.id); // stesso duello registrato di nuovo: nessun effetto
  const ev = (await saldo(a, v)).saldo, ep = (await saldo(a, p)).saldo;
  const atteso = C.nuovoRating(1100, 1000, 0, 0);
  assert.equal(ev.rating, atteso.vincitore); assert.equal(ep.rating, atteso.perdente);
  assert.equal(ev.duelliClassificati, 1);
  assert.equal(await a.U.ctx.storage.get("de:" + v.id), atteso.vincitore, "classifica duelli allineata");
  await a.U.eloDuello({ ...d, codice: "9999", amichevole: true }, v.id);
  await a.U.eloDuello({ codice: "8888", t: 2, a: { id: v.id }, b: { id: "bot:1", bot: true } }, v.id);
  assert.equal((await saldo(a, v)).saldo.rating, atteso.vincitore);
  assert.equal((await saldo(a, v)).saldo.monete, 0, "il rating non tocca le monete");
});

test("regali: accreditati sul server una volta sola (chiave stabile), XP e monete separati", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("rita", { monete: 10 });
  await attiva(a, admin);
  await a.chiama("/api/acc/partita-esito", { token: g.token, corpo: { partita: "p-rita-1", enigma: "aehtra-1", tentativi: 2, indizi: 1, secondi: 10, risolta: true } });
  const corpo = { nick: "rita", monete: 50, chiave: "premio-proposta:aehtra-7", messaggio: "premio" };
  const ut = a.env.UTENTI.get();
  for (let i = 0; i < 2; i++) await ut.fetch(new Request("https://x/api/acc/admin-regalo", { method: "POST", headers: { "x-admin": "segreto-di-prova" }, body: JSON.stringify(corpo) }));
  const e = await saldo(a, g);
  assert.equal(e.saldo.monete, 10 + 30 + 50);
  assert.equal(e.cronologia.filter((x) => x.tipo === "regalo").length, 1);
  const r = await ut.fetch(new Request("https://x/api/acc/admin-regalo", { method: "POST", headers: { "x-admin": "sbagliato" }, body: JSON.stringify(corpo) }));
  assert.equal(r.status, 403);
});

test("tornei: chi esce prima dell'inizio e rientra paga di nuovo; eliminare l'account cancella saldo e movimenti", async () => {
  const a = crea();
  const { g, t } = await preparaTorneo(a, { capienza: 8, giocatori: 2 });
  await iscrivi(a, g[0], t);
  await a.chiama("/api/acc/torneo-esci", { token: g[0].token, corpo: { id: t.id } });
  await iscrivi(a, g[0], t);
  assert.equal((await saldo(a, g[0])).saldo.monete, 480);
  assert.equal((await a.U.ctx.storage.get("tr:" + t.id)).escrow, 20);
  await a.chiama("/api/acc/torneo-esci", { token: g[1].token, corpo: { id: t.id } }); // non iscritto: niente rimborso
  assert.equal((await saldo(a, g[1])).saldo, null);
  const r = await a.chiama("/api/acc/elimina-account", { token: g[0].token, corpo: { conferma: "ELIMINA" } });
  assert.equal(r.status, 200);
  assert.ok(![...a.U.ctx.storage.mem.keys()].some((k) => k === "eco:" + g[0].id || k.startsWith("mv:" + g[0].id)));
});

test("regalo ad un amico: con l'economia attiva esce dal saldo di chi regala", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("sara", { monete: 30 }), h = await a.giocatore("tino", { monete: 0 });
  const ut = a.U.ctx.storage;
  await ut.put("am:" + g.id, [h.id]); await ut.put("am:" + h.id, [g.id]);
  await attiva(a, admin);
  await a.chiama("/api/acc/partita-esito", { token: h.token, corpo: { partita: "p-tino-1", enigma: "aehtra-1", tentativi: 30, indizi: 5, secondi: 30, risolta: true } });
  assert.equal((await a.chiama("/api/acc/regala-monete", { token: g.token, corpo: { nick: "tino", monete: 50 } })).status, 402);
  assert.equal((await a.chiama("/api/acc/regala-monete", { token: g.token, corpo: { nick: "tino", monete: 20 } })).status, 200);
  assert.equal((await saldo(a, g)).saldo.monete, 10);
  assert.equal((await saldo(a, h)).saldo.monete, 20 + 20);
  assert.equal((await a.chiama("/api/gestione/espansioni-genera", { token: admin.token, metodo: "POST", intestazioni: { "content-type": "application/json" } })).status, 400);
});

test("parole sconosciute: contate per giocatori diversi, all'admin dalla soglia, equivalenze pubbliche", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("ugo");
  const manda = (disp, parole) => a.chiama("/api/parole-sconosciute", { corpo: { dispositivo: disp, parole } });
  assert.equal((await manda("x", ["anguria"])).status, 400, "serve il dispositivo");
  await manda("telefono-1", ["anguria", "anguria", "<script>", "ok"]);
  await manda("telefono-1", ["anguria"]); // stesso giocatore: non conta due volte
  await manda("telefono-2", ["anguria", "cocomerino"]);
  let l = (await a.chiama("/api/gestione/parole-sconosciute", { token: admin.token })).j;
  assert.equal(l.parole.length, 0, "sotto la soglia di 3 giocatori");
  await manda("telefono-3", ["Anguria"]);
  l = (await a.chiama("/api/gestione/parole-sconosciute", { token: admin.token })).j;
  assert.equal(l.parole.length, 1); assert.equal(l.parole[0].parola, "anguria"); assert.equal(l.parole[0].giocatori, 3);
  assert.equal((await a.chiama("/api/gestione/parole-sconosciute", { token: g.token })).status, 403);
  assert.equal((await a.chiama("/api/gestione/parola-esito", { token: admin.token, corpo: { parola: "anguria", azione: "equivale" } })).status, 400);
  assert.equal((await a.chiama("/api/gestione/parola-esito", { token: admin.token, corpo: { parola: "anguria", azione: "equivale", a: "cocomero" } })).status, 200);
  const ex = (await a.chiama("/api/parole-extra")).j;
  assert.equal(ex.equivalenze.anguria, "cocomero"); assert.ok(ex.versione >= 1);
  assert.equal((await a.chiama("/api/gestione/parole-sconosciute", { token: admin.token })).j.parole.length, 0, "decisa: esce dalla coda");
  await a.chiama("/api/gestione/parola-esito", { token: admin.token, corpo: { parola: "anguria", azione: "ignora" } });
  assert.equal((await a.chiama("/api/parole-extra")).j.equivalenze.anguria, undefined);
  assert.ok(![...a.R.ctx.storage.mem.keys()].some((k) => k.startsWith("e:")), "niente negli eventi di addestramento");
});

test("movimenti dell'app: fissi decisi dal server, tetti, una volta, spese, ruota e forziere estratti dal server", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("vera", { monete: 100 });
  const mv = (voce, extra = {}) => a.chiama("/api/acc/movimento", { token: g.token, corpo: { voce, chiave: "k-" + Math.random().toString(36).slice(2), ...extra } });
  assert.equal((await mv("tutorial")).status, 503, "spento finché non si attiva");
  await attiva(a, admin);
  assert.equal((await a.chiama("/api/acc/economia-avvia", { token: g.token })).j.saldo.monete, 100);
  assert.equal((await mv("tutorial", { monete: 9999 })).j.monete, 20, "importo fisso deciso dal server");
  assert.equal((await mv("tutorial")).j.monete, 0, "una volta sola");
  assert.equal((await mv("minigioco", { monete: 9999 })).j.monete, 60, "tetto per movimento");
  for (let i = 0; i < 6; i++) await mv("minigioco", { monete: 60 });
  assert.equal((await saldo(a, g)).cronologia.filter((x) => x.tipo === "minigioco").reduce((s, x) => s + x.monete, 0), 300, "tetto al giorno");
  assert.equal((await mv("missione", { monete: 50 })).status, 400, "serve il riferimento");
  assert.equal((await mv("missione", { monete: 50, rif: "m1" })).j.monete, 20);
  assert.equal((await mv("missione", { monete: 50, rif: "m1" })).j.monete, 0, "stessa missione: niente");
  const stessa = { voce: "video", chiave: "k-video-1" };
  await a.chiama("/api/acc/movimento", { token: g.token, corpo: stessa });
  assert.equal((await a.chiama("/api/acc/movimento", { token: g.token, corpo: stessa })).j.duplicato, true);
  assert.equal((await mv("accesso")).j.monete, 10); assert.equal((await mv("accesso")).j.monete, 0);
  a.orologio.ora += 86400000; assert.equal((await mv("accesso")).j.monete, 15, "secondo giorno di fila");
  assert.equal((await mv("inventata")).status, 400);
  let s = (await saldo(a, g)).saldo.monete;
  assert.equal((await mv("spesa:cornice", { monete: s + 1 })).status, 402, "spesa oltre il saldo");
  assert.equal((await mv("spesa:cornice", { monete: 150 })).j.saldo.monete, s - 150);
  s -= 150;
  const r1 = await a.chiama("/api/acc/ruota-gira", { token: g.token, corpo: { gratis: true, chiave: "giro-0001" } });
  assert.equal(r1.status, 200); assert.ok(r1.j.indice >= 0 && r1.j.indice < 8);
  assert.equal((await a.chiama("/api/acc/ruota-gira", { token: g.token, corpo: { gratis: true, chiave: "giro-0002" } })).status, 409, "un giro gratis al giorno");
  const r2 = await a.chiama("/api/acc/ruota-gira", { token: g.token, corpo: { gratis: false, chiave: "giro-0003" } });
  const r2b = await a.chiama("/api/acc/ruota-gira", { token: g.token, corpo: { gratis: false, chiave: "giro-0003" } });
  assert.equal(r2b.j.indice, r2.j.indice, "stesso giro: stesso premio, un solo addebito");
  assert.equal((await saldo(a, g)).saldo.monete, s + r1.j.monete + r2.j.monete - 50);
  const f1 = (await a.chiama("/api/acc/forziere-apri", { token: g.token })).j, f2 = (await a.chiama("/api/acc/forziere-apri", { token: g.token })).j;
  assert.equal(f2.duplicato, true); assert.equal(f2.indice, f1.indice);
});

test("tornei pubblici: solo enigmi riservati ai tornei, mai distribuiti, usati una volta", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  await a.enigmi(30, { da: 1 });
  await attiva(a, admin);
  const g = await a.giocatore("zeno", { monete: 1000 });
  const prova = async () => {
    const pr = (await a.chiama("/api/acc/torneo-preventivo", { token: g.token, corpo: { formato: "punteggio", visibilita: "pubblico", capienza: 8 } })).j;
    return a.chiama("/api/acc/torneo-crea", { token: g.token, corpo: { preventivo: pr.nonce } });
  };
  assert.equal((await prova()).status, 503, "senza enigmi riservati ai tornei non si crea");
  assert.equal((await saldo(a, g)).saldo, null, "e non si paga niente");
  const nuovi = await a.enigmi(7, { da: 70, stato: "nuovo" });
  for (const id of nuovi) assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id, stato: "ok", destinazione: "tornei" } })).status, 200);
  const lista = (await a.chiama("/api/enigmi?approvati=1")).j.enigmi.map((x) => x.id);
  assert.ok(nuovi.every((id) => !lista.includes(id)), "mai sui telefoni");
  assert.equal((await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.enigmiLiberi, 0, "non vanno nelle espansioni");
  const r = await prova(); assert.equal(r.status, 200);
  const usati = (await a.U.ctx.storage.get("tr:" + r.j.torneo.id)).enigmiRiserva.map((x) => x.id);
  assert.ok(usati.every((id) => nuovi.includes(id)));
  assert.equal((await a.chiama("/api/gestione/tornei-pool", { token: admin.token })).j.liberi, 2);
  assert.equal((await prova()).status, 503, "gli stessi enigmi non servono un secondo torneo");
});

test("duelli e lega: vittoria solo con la risposta giusta, la stessa parola non conta due volte", async () => {
  const a = crea();
  const g = await a.giocatore("aldo"), h = await a.giocatore("bea");
  const RISP = (await import("../eco/risposte.js")).default;
  const id = percorsi.classificata[0], giusta = RISP[id][0];
  const c = (await a.chiama("/api/acc/duello-crea", { token: g.token, corpo: { enigma: id } })).j;
  const codice = c.codice || (c.duello && c.duello.codice);
  assert.equal((await a.chiama("/api/acc/duello-mossa", { token: g.token, corpo: { codice } })).status, 409);
  await a.chiama("/api/acc/duello-entra", { token: h.token, corpo: { codice } });
  const incompleta = await a.chiama("/api/acc/duello-mossa", { token: h.token, corpo: { codice, risolta: true } });
  assert.ok(!incompleta.j.duello.vincitore);
  let r = await a.chiama("/api/acc/duello-mossa", { token: h.token, corpo: { codice, risolta: true, parola: "sbagliata", tentativi: 1 } });
  assert.ok(!r.j.duello.vincitore, "risposta sbagliata: nessuna vittoria");
  r = await a.chiama("/api/acc/duello-mossa", { token: h.token, corpo: { codice, risolta: true, parola: giusta.toUpperCase(), tentativi: 2 } });
  assert.ok(r.j.duello.vincitore, "risposta giusta: vittoria");
  const lp = (corpo) => a.chiama("/api/acc/lega-partita", { token: g.token, corpo: { risolta: true, indizi: 1, secondi: 30, elo: 1000, ...corpo } });
  assert.equal((await lp({ parola: giusta, enigma: id })).j.contata, true);
  assert.equal((await lp({ parola: giusta, enigma: id })).j.contata, false, "rigiocare non dà punti");
  assert.equal((await lp({ parola: "altra", enigma: id })).j.contata, false, "risposta non dell'enigma");
});

async function usoAethraInterno(a, token, azione, chiave) {
  const r = await a.U.fetch(new Request("https://interno/api/acc/aethra-" + azione, {
    method: "POST", headers: { authorization: "Bearer " + token }, body: JSON.stringify({ chiave }),
  }));
  return { status: r.status, j: await r.json() };
}

test("Surrexi dal gioco: pass di stagione, messaggi, tempo, regali admin, messaggio restituito se non risponde", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("ines", { monete: 9000 });
  const stato = async () => (await a.chiama("/api/acc/aethra-stato", { token: g.token })).j;
  const compra = (offerta, chiave) => a.chiama("/api/acc/aethra-acquista", { token: g.token, corpo: { offerta, chiave: chiave || "acq-" + Math.random().toString(36).slice(2) } });
  const usa = (chiave) => usoAethraInterno(a, g.token, "consuma", chiave);
  assert.equal((await stato()).puoParlare, false);
  assert.equal((await usa("msg-00001")).status, 402, "senza pass non si parla");
  assert.equal((await compra("pass")).status, 503, "con le monete spente non si compra");
  await attiva(a, admin);
  assert.equal((await compra("crediti-60")).status, 409, "prima il pass");
  const p1 = await compra("pass", "acq-pass-1"); assert.equal(p1.status, 200);
  await compra("pass", "acq-pass-1");
  assert.equal((await saldo(a, g)).saldo.monete, 6000, "pass pagato una volta");
  assert.equal((await compra("pass")).status, 409, "un pass per stagione");
  let s = await stato(); assert.equal(s.passAttivo, true); assert.equal(s.crediti, 30);
  await usa("msg-00002"); await usa("msg-00002");
  assert.equal((await stato()).crediti, 29, "stesso messaggio: un credito");
  await usoAethraInterno(a, g.token, "rimborsa", "msg-00002");
  await usoAethraInterno(a, g.token, "rimborsa", "msg-00002");
  assert.equal((await stato()).crediti, 30, "restituito una volta");
  await compra("tempo-7");
  await usa("msg-00003");
  assert.equal((await stato()).crediti, 30, "con il tempo senza limiti i messaggi non scendono");
  // la chat vera: il pod è spento → il messaggio torna indietro
  const prima = (await stato()).crediti;
  const r = await a.chiama("/api/aethra-gioco/parla", { token: g.token, corpo: { chiave: "msg-00004", messaggi: [{ role: "user", content: "ciao, come si gioca?" }] } });
  assert.equal(r.status, 200); assert.equal(r.j.pronta, true); assert.equal(r.j.restituito, true);
  assert.equal(r.j.argomento, "regole"); assert.ok(r.j.risposta.length > 20);
  const r2 = await a.chiama("/api/aethra-gioco/parla", { token: g.token, corpo: { chiave: "msg-00005", messaggi: [{ role: "user", content: "dimmi la soluzione" }] } });
  assert.equal(r2.j.argomento, "aiuto"); assert.ok(!/la parola è/i.test(r2.j.risposta));
  assert.equal((await stato()).crediti, prima, "le risposte pronte non consumano messaggi");
  // nuova stagione: serve un pass nuovo; i messaggi restano
  a.orologio.ora += 29 * 86400000;
  s = await stato(); assert.equal(s.passAttivo, false); assert.equal(s.crediti, 30);
  // regalo dell'admin (anche senza monete)
  const h = await a.giocatore("olga");
  assert.equal((await a.chiama("/api/gestione/aethra-regala", { token: g.token, corpo: { nick: "olga", crediti: 10 } })).status, 403);
  const rg = await a.chiama("/api/gestione/aethra-regala", { token: admin.token, corpo: { nick: "olga", pass: true, crediti: 10, giorni: 3 } });
  assert.equal(rg.status, 200);
  const sh = (await a.chiama("/api/acc/aethra-stato", { token: h.token })).j;
  assert.equal(sh.puoParlare, true); assert.equal(sh.crediti, 10); assert.ok(sh.senzaLimitiFino);
});

test("acquisti App Store: verificati con Apple, una volta per transazione, mai per un altro account, spenti finché l'admin non li accende", async () => {
  const { generateKeyPairSync } = await import("node:crypto");
  const { privateKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
  const pem = privateKey.export({ type: "pkcs8", format: "pem" }).toString();
  const transazioni = {
    "1000000001": { productId: "monete_3300", bundleId: "com.affinityla.affinity", transactionId: "1000000001", quantity: 1 },
    "1000000002": { productId: "aethra_pass", bundleId: "com.affinityla.affinity", transactionId: "1000000002", quantity: 1 },
    "1000000003": { productId: "monete_1000", bundleId: "altra.app", transactionId: "1000000003" },
    "1000000004": { productId: "monete_1000", bundleId: "com.affinityla.affinity", transactionId: "1000000004", revocationDate: 1 },
  };
  let chiamate = 0, jwtVisto = "";
  const APPLE_FETCH = async (url, opz) => {
    chiamate++; jwtVisto = opz.headers.authorization;
    if (url.includes("sandbox")) return new Response("{}", { status: 404 });
    const id = url.split("/").pop(), t = transazioni[id];
    if (!t) return new Response("{}", { status: 404 });
    const b = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
    return new Response(JSON.stringify({ signedTransactionInfo: b({ alg: "ES256" }) + "." + b(t) + ".firma" }), { status: 200 });
  };
  const a = crea({ APPLE_IAP_KEY_ID: "KEY123", APPLE_IAP_ISSUER_ID: "iss", APPLE_IAP_PRIVATE_KEY: pem, APPLE_BUNDLE_ID: "com.affinityla.affinity", APPLE_FETCH });
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("pino", { monete: 100 }), h = await a.giocatore("rosa");
  const compra = (chi, id) => a.chiama("/api/acc/acquisto-verifica", { token: chi.token, corpo: { transazione: id } });
  assert.equal((await compra(g, "1000000001")).status, 503, "spenti di default");
  await attiva(a, admin);
  assert.equal((await a.chiama("/api/gestione/pagamenti", { token: admin.token, corpo: { attivi: true } })).status, 400, "serve la conferma");
  assert.equal((await a.chiama("/api/gestione/pagamenti", { token: g.token, corpo: { attivi: true, conferma: "ATTIVA PAGAMENTI" } })).status, 403);
  assert.equal((await a.chiama("/api/gestione/pagamenti", { token: admin.token, corpo: { attivi: true, conferma: "ATTIVA PAGAMENTI" } })).j.attivi, true);
  const [r1, r2] = await Promise.all([compra(g, "1000000001"), compra(g, "1000000001")]);
  assert.ok(r1.status === 200 && r2.status === 200);
  assert.equal((await saldo(a, g)).saldo.monete, 100 + 3300, "accreditato una volta");
  assert.ok(jwtVisto.startsWith("Bearer ey") && jwtVisto.split(".").length === 3, "JWT firmato per Apple");
  assert.equal((await compra(h, "1000000001")).status, 409, "la stessa transazione non vale per un altro account");
  assert.equal((await compra(g, "1000000002")).status, 200);
  assert.equal((await a.chiama("/api/acc/aethra-stato", { token: g.token })).j.passAttivo, true, "pass Surrexi comprato in euro");
  assert.equal((await compra(g, "1000000003")).status, 400, "altra app");
  assert.equal((await compra(g, "1000000004")).status, 409, "rimborsato");
  assert.equal((await compra(g, "9999999999")).status, 404, "inesistente");
  assert.ok(chiamate > 0);
});

test("AFFINITY Plus comprende Surrexi finché Apple conferma l’abbonamento", async () => {
  const { generateKeyPairSync } = await import("node:crypto");
  const { PRODOTTO_PLUS, AETHRA_PLUS_TETTO_GIORNO } = await import("../eco/config.js");
  const { privateKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
  const pem = privateKey.export({ type: "pkcs8", format: "pem" }).toString();
  const app = "com.affinityla.affinity";
  const originale = "1000000011";
  const rinnovo = "1000000012";
  const firmato = (p) => "eyJ9." + Buffer.from(JSON.stringify(p)).toString("base64url") + ".firma";
  const transazioni = new Map();
  let appleStato = 1, appleCorrente;
  const APPLE_FETCH = async (url) => {
    const id = url.split("/").pop();
    if (url.includes("/subscriptions/")) {
      assert.equal(id, originale);
      return Response.json({ bundleId: app, data: [{ lastTransactions: [{
        originalTransactionId: originale,
        status: appleStato,
        signedTransactionInfo: firmato(appleCorrente),
      }] }] });
    }
    const transazione = transazioni.get(id);
    return transazione
      ? Response.json({ signedTransactionInfo: firmato(transazione) })
      : Response.json({}, { status: 404 });
  };
  const a = crea({ APPLE_IAP_KEY_ID: "KEY123", APPLE_IAP_ISSUER_ID: "iss", APPLE_IAP_PRIVATE_KEY: pem, APPLE_BUNDLE_ID: app, APPLE_FETCH });
  const admin = await a.giocatore("plusadmin", { admin: true });
  const g = await a.giocatore("plusutente", { monete: 300 }), altro = await a.giocatore("plusaltro");
  const st = a.U.ctx.storage, ora = a.orologio.ora;
  const giorno = 86400000;
  for (const [id, durata] of [[originale, 1], [rinnovo, 2]]) {
    transazioni.set(id, { transactionId: id, originalTransactionId: originale,
      productId: PRODOTTO_PLUS, bundleId: app, expiresDate: ora + durata * giorno });
  }
  appleCorrente = transazioni.get(originale);
  await attiva(a, admin);
  await a.chiama("/api/gestione/pagamenti", { token: admin.token, corpo: { attivi: true, conferma: "ATTIVA PAGAMENTI" } });
  const acc = (p, corpo, token = g.token) => a.chiama("/api/acc/" + p, { token, corpo });
  const compra = (id, token) => acc("acquisto-verifica", { transazione: id }, token);
  const { contoApple } = (await acc("prodotti")).j;
  for (const t of transazioni.values()) t.appAccountToken = contoApple;
  assert.equal((await compra(originale, altro.token)).status, 409);
  assert.equal((await acc("aethra-stato")).j.puoParlare, false);
  assert.equal((await compra(originale)).j.plus, true);
  assert.equal((await compra(rinnovo, altro.token)).status, 409);
  const stato = (await acc("aethra-stato")).j;
  assert.equal(stato.inclusoInPlus, true);
  assert.equal(stato.passAttivo, false);
  assert.equal(stato.puoParlare, true);
  assert.equal(stato.tettoGiorno, 50);
  assert.equal(stato.rimastiOggi, 50);
  assert.equal((await acc("aethra-acquista", { offerta: "pass", chiave: "non-serve-piu" })).status, 409);

  const giornoRoma = new Date(ora).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  await st.put("ae:" + g.id, { crediti: 7, pass: 0, finoA: 0 });
  await st.put("aeg:" + giornoRoma + ":" + g.id, AETHRA_PLUS_TETTO_GIORNO - 1);
  const chiave = "messaggio-plus-1";
  const prenota = chiave => usoAethraInterno(a, g.token, "consuma", chiave);
  const parla = chiave => a.chiama("/api/aethra-gioco/parla", {
    token: g.token, corpo: { chiave, messaggi: [{ role: "user", content: "Come si gioca?" }] },
  });
  const messaggio = await prenota(chiave);
  assert.equal(messaggio.j.usato, "plus");
  assert.equal(messaggio.j.crediti, 7);
  assert.equal(messaggio.j.rimastiOggi, 0);
  assert.equal((await parla(chiave)).status, 409);
  assert.equal((await parla("oltre-il-tetto")).status, 429);
  const commento = await a.chiama("/api/aehtra/chat", {
    token: g.token, corpo: { gioco: true, messages: [{ role: "user", content: "Commento breve di partita." }] },
  });
  assert.equal(commento.status, 503, "pod spento nell'ambiente di prova, indipendentemente dalla quota Plus");
  assert.equal((await acc("aethra-stato")).j.rimastiOggi, 0);
  assert.equal((await acc("aethra-rimborsa", { chiave })).status, 403);
  const rimborso = await usoAethraInterno(a, g.token, "rimborsa", chiave);
  assert.equal(rimborso.j.accesso.rimastiOggi, 1);
  const pronta = await parla("risposta-pronta");
  assert.equal(pronta.j.restituito, true);
  assert.equal(pronta.j.accesso.rimastiOggi, 1);

  appleCorrente = transazioni.get(rinnovo);
  a.orologio.ora = ora + giorno + 1;
  const rinnovato = (await acc("aethra-stato")).j;
  assert.equal(rinnovato.plusFino, new Date(ora + 2 * giorno).toISOString());
  assert.equal(rinnovato.rimastiOggi, AETHRA_PLUS_TETTO_GIORNO);
  appleStato = 2;
  a.orologio.ora = ora + 2 * giorno + 1;
  assert.equal((await acc("aethra-stato")).j.inclusoInPlus, false);
  assert.equal((await parla("plus-scaduto")).status, 402);
  assert.equal((await compra(originale)).j.duplicato, true);
  assert.equal((await acc("aethra-stato")).j.crediti, 7);
  assert.equal((await acc("aethra-stato")).j.inclusoInPlus, false);
});

test("espansioni create dall'admin: enigmi assegnati all'approvazione, richieste a Surrexi, taglia e pubblicazione", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("dora");
  const crea_ = (corpo) => a.chiama("/api/gestione/espansione-crea", { token: admin.token, corpo });
  assert.equal((await crea_({ titolo: "Miti", taglia: "piccolo" }, g)).status, 200);
  assert.equal((await a.chiama("/api/gestione/espansione-crea", { token: g.token, corpo: { titolo: "x" } })).status, 403);
  const r = await crea_({ titolo: "Dei moderni e dei antichi", descrizione: "Divinità di ogni tempo", tema: "dei e divinità di religioni antiche e moderne", taglia: "piccolo" });
  const id = r.j.id;
  // richiesta a Surrexi: il pod la vede, e gli enigmi che manda la fanno scendere
  await a.chiama("/api/gestione/espansione-chiedi-aethra", { token: admin.token, corpo: { id, quanti: 2 } });
  let rq = (await a.chiama("/api/espansioni-richieste?k=segreto-di-prova")).j.richieste;
  assert.equal(rq.length, 1); assert.equal(rq[0].quanti, 2); assert.match(rq[0].tema, /divinità/);
  assert.equal((await a.chiama("/api/espansioni-richieste")).status, 403);
  await a.chiama("/api/enigmi?k=segreto-di-prova", { corpo: [
    { parola: "zeus", indizi: ["a", "b", "c", "d", "e"], perEspansione: id },
    { parola: "odino", indizi: ["a", "b", "c", "d", "e"], perEspansione: id },
  ] });
  rq = (await a.chiama("/api/espansioni-richieste?k=segreto-di-prova")).j.richieste;
  assert.equal(rq.length, 0, "richiesta soddisfatta");
  const tutti = (await a.chiama("/api/enigmi?da=0&tutti=1&k=segreto-di-prova")).j.enigmi;
  const zeus = tutti.find((x) => x.parola === "zeus"), odino = tutti.find((x) => x.parola === "odino");
  assert.equal(zeus.perEspansione, id);
  // approvazione: va nell'espansione indicata da Surrexi, o in quella scelta dall'admin
  assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: zeus.id, stato: "ok", destinazione: "espansioni" } })).status, 200);
  const altri = await a.enigmi(5, { da: 40, stato: "nuovo" });
  assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: altri[0], stato: "ok", destinazione: "espansioni", espansione: id } })).status, 200);
  assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: altri[1], stato: "ok", destinazione: "espansioni", espansione: "esp-999" } })).status, 404, "espansione inesistente");
  assert.notEqual((await a.R.ctx.storage.get("q:" + altri[1].slice(7).padStart(9, "0"))).stato, "ok", "se l'espansione non va, l'enigma non viene approvato");
  for (const x of [odino.id, altri[1], altri[2]]) assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: x, stato: "ok", destinazione: "espansioni", espansione: id } })).status, 200);
  assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: altri[3], stato: "ok", destinazione: "espansioni", espansione: id } })).status, 409, "piena e già pubblicata");
  let p = (await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.pacchetti.find((x) => x.id === id);
  assert.equal(p.enigmi.length, 5);
  assert.equal(p.stato, "pronto", "completa: pubblicata da sola");
  const shop = (await a.chiama("/api/acc/espansioni", { token: g.token })).j.pacchetti;
  assert.equal(shop[0].titolo, "Dei moderni e dei antichi"); assert.equal(shop[0].numeroEnigmi, 5);
  assert.ok(!(await a.chiama("/api/enigmi?approvati=1")).j.enigmi.some((x) => x.parola === "zeus"), "mai gratis");
});

test("Surrexi sceglie da sola l'espansione (o ne crea una), l'admin approva o rende gratis; piena → seguito", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const lotto = (parole, espansione) => parole.map((parola) => ({ parola, indizi: ["a", "b", "c", "d", "e"], espansione }));
  await a.chiama("/api/enigmi?k=segreto-di-prova", { corpo: [
    ...lotto(["zeus", "era", "ade", "atena", "apollo", "ares"], { titolo: "Dei dell'Olimpo", tema: "divinità greche", taglia: "piccola" }),
    ...lotto(["thor"], "Dei dell'olimpo"), // stesso titolo scritto diverso: stessa espansione
  ] });
  let l = (await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.pacchetti;
  assert.equal(l.length, 1); assert.equal(l[0].daAethra, true); assert.equal(l[0].taglia, "piccolo");
  const tutti = (await a.chiama("/api/enigmi?da=0&tutti=1&k=segreto-di-prova")).j.enigmi;
  const id = (p) => tutti.find((x) => x.parola === p).id;
  assert.ok(tutti.every((x) => x.perEspansione === l[0].id));
  // «Rendi gratis»: va nel gioco normale
  assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: id("thor"), stato: "ok", gratis: true } })).status, 200);
  assert.ok((await a.chiama("/api/enigmi?approvati=1")).j.enigmi.some((x) => x.parola === "thor"));
  // «Approva»: va nell'espansione scelta da Surrexi; alla quinta si pubblica, la sesta va nel seguito
  for (const p of ["zeus", "era", "ade", "atena", "apollo", "ares"]) assert.equal((await a.chiama("/api/gestione/enigma", { token: admin.token, corpo: { id: id(p), stato: "ok" } })).status, 200);
  l = (await a.chiama("/api/gestione/espansioni", { token: admin.token })).j.pacchetti;
  const primo = l.find((x) => x.titolo === "Dei dell'Olimpo"), secondo = l.find((x) => x.titolo === "Dei dell'Olimpo II");
  assert.equal(primo.stato, "pronto"); assert.equal(primo.enigmi.length, 5);
  assert.ok(secondo && secondo.enigmi.length === 1 && secondo.stato === "bozza");
  assert.ok(!(await a.chiama("/api/enigmi?approvati=1")).j.enigmi.some((x) => x.parola === "zeus"), "mai gratis");
  const g = await a.giocatore("ugo");
  assert.equal((await a.chiama("/api/acc/espansioni", { token: g.token })).j.pacchetti[0].titolo, "Dei dell'Olimpo");
});

test("RunPod: se la REST v2 risponde 404 si accende e si spegne con la GraphQL", async () => {
  const { runpodFetch } = await import("../eco/runpod.js");
  const chiamate = [];
  const finto = async (url, opz) => {
    chiamate.push([url.split("?")[0], opz && opz.body]);
    if (url.startsWith("https://api.runpod.io/v2/")) return new Response('{"title":"Not Found"}', { status: 404 });
    const q = JSON.parse(opz.body).query;
    if (q.includes("myself")) return Response.json({ data: { myself: { pods: [{ id: "abc123", name: "aethra", desiredStatus: "EXITED", machine: { gpuDisplayName: "RTX 4090" } }] } } });
    if (q.includes("podResume")) return Response.json({ data: { podResume: { id: "abc123", desiredStatus: "RUNNING" } } });
    if (q.includes("podStop")) return Response.json({ data: { podStop: { id: "abc123", desiredStatus: "EXITED" } } });
    return Response.json({ errors: [{ message: "?" }] });
  };
  const h = { authorization: "Bearer chiave-prova" };
  const l = await (await runpodFetch("https://api.runpod.io/v2/pods", { headers: h }, finto)).json();
  assert.equal(l.pods[0].id, "abc123"); assert.equal(l.pods[0].status, "EXITED"); assert.equal(l.pods[0].gpu.displayName, "RTX 4090");
  const a = await runpodFetch("https://api.runpod.io/v2/pods/abc123/action", { method: "POST", headers: h, body: '{"action":"start"}' }, finto);
  assert.equal(a.status, 200);
  assert.ok(chiamate.some(([u, b]) => u.endsWith("/graphql") && b.includes("podResume")));
  assert.equal((await runpodFetch("https://api.runpod.io/v2/pods/abc123", { method: "PATCH", headers: h, body: "{}" }, finto)).status, 501);
  // con la v2 che funziona, la GraphQL non si tocca
  const buono = async () => Response.json({ pods: [] });
  assert.deepEqual(await (await runpodFetch("https://api.runpod.io/v2/pods", { headers: h }, buono)).json(), { pods: [] });
});

test("Classica online (rating invariato) e diretta dei tornei senza parole né indizi", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const x = await a.giocatore("xena", { duello: 1200 }), y = await a.giocatore("yuri", { duello: 1000 });
  await attiva(a, admin);
  const RISP = (await import("../eco/risposte.js")).default;
  const id0 = percorsi.classica[0];
  const c1 = (await a.chiama("/api/acc/duello-classica-cerca", { token: x.token, corpo: { enigma: id0, elo: 1200 } })).j.duello;
  assert.equal((await a.chiama("/api/acc/duello-cerca", { token: y.token, corpo: { enigma: id0, elo: 1000 } })).j.duello.codice !== c1.codice, true, "code separate");
  await a.chiama("/api/acc/duello-annulla", { token: y.token, corpo: {} });
  const c2 = (await a.chiama("/api/acc/duello-classica-cerca", { token: y.token, corpo: { enigma: id0, elo: 1000 } })).j.duello;
  assert.equal(c2.codice, c1.codice, "abbinati nella coda Classica");
  await a.chiama("/api/acc/duello-mossa", { token: y.token, corpo: { codice: c2.codice, risolta: true, parola: RISP[id0][0], tentativi: 1 } });
  assert.equal(await a.U.ctx.storage.get("de:" + y.id), 1000, "la Classica non cambia il rating");
  await a.chiama("/api/acc/duello-stato?codice=" + c2.codice, { token: y.token });
  assert.equal((await saldo(a, y)).cronologia.find(v => v.tipo === "classica").monete, 35);
  assert.equal((await saldo(a, x)).cronologia.find(v => v.tipo === "classica").monete, 20);
  // diretta (in un ambiente nuovo)
  const b2 = crea();
  const { g, t } = await preparaTorneo(b2, { capienza: 8, giocatori: 8 });
  const xx = await b2.giocatore("spettatore");
  for (const p of g) await iscrivi(b2, p, t);
  const tr = await b2.U.ctx.storage.get("tr:" + t.id);
  await b2.chiama("/api/acc/torneo-mossa", { token: g[0].token, corpo: { id: t.id, indice: 0, azione: "apri" } });
  b2.orologio.ora += 10000;
  await b2.chiama("/api/acc/torneo-mossa", { token: g[0].token, corpo: { id: t.id, indice: 0, parola: tr.enigmi[0].parola } });
  const lista = (await b2.chiama("/api/acc/tornei", { token: xx.token })).j.partite_live;
  assert.ok(lista.some((m) => m.id === t.id));
  assert.equal((await b2.chiama("/api/acc/torneo-spettatore", { token: g[1].token, corpo: { partita: t.id } })).status, 409, "chi gioca guarda solo dopo aver finito");
  const d = (await b2.chiama("/api/acc/torneo-spettatore", { token: xx.token, corpo: { partita: t.id } })).j;
  assert.ok(d.eventi.some((e) => /ha risolto l'enigma 1/.test(e.tentativo)));
  const testo = JSON.stringify(d);
  assert.ok(tr.enigmi.every((e) => !testo.includes(e.parola) && e.indizi.every((i) => !testo.includes(i) || i.length < 6)), "niente parole né indizi");
});

test("accensione una tantum: le scritture si accendono una volta, e se l'admin le spegne restano spente", async () => {
  const a = crea({ ECO_TEST: "" });
  const admin = await a.giocatore("admin1", { admin: true });
  let e = (await a.chiama("/api/gestione/economia", { token: admin.token })).j;
  assert.equal(e.scritture, true); assert.ok(e.audit.some((x) => /una tantum/.test(x.nota)));
  await a.chiama("/api/gestione/economia", { token: admin.token, corpo: { scritture: false, nota: "prova" } });
  a.U.ecoAttivazioneFatta = false; // come un riavvio del server
  e = (await a.chiama("/api/gestione/economia", { token: admin.token })).j;
  assert.equal(e.scritture, false);
});

test("«Crea enigmi ora»: l'admin chiede, il pod la prende una volta sola e la chiude", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("ugo");
  const chiedi = (corpo, t = admin) => a.chiama("/api/gestione/crea-ora-chiedi", { token: t.token, corpo });
  assert.equal((await chiedi({ quanti: 5 }, g)).status, 403);
  assert.equal((await chiedi({ quanti: 0 })).status, 400);
  assert.equal((await chiedi({ quanti: 4, destinazione: "espansione", espansione: "inesistente" })).status, 400);
  const r = await chiedi({ quanti: 200, categoria: "Storia", sottocategoria: "Antico Egitto", destinazione: "gratis" });
  assert.equal(r.status, 200); assert.equal(r.j.richiesta.quanti, 60);
  assert.equal((await chiedi({ quanti: 3 })).status, 409, "una alla volta");
  assert.equal((await a.chiama("/api/enigmi-crea-ora")).status, 403);
  const p1 = (await a.chiama("/api/enigmi-crea-ora?k=segreto-di-prova")).j.richiesta;
  assert.equal(p1.categoria, "Storia"); assert.equal(p1.destinazione, "gratis");
  assert.equal((await a.chiama("/api/enigmi-crea-ora?k=segreto-di-prova")).j.richiesta, null, "consegnata una volta sola");
  await a.chiama("/api/enigmi-crea-ora?k=segreto-di-prova", { corpo: { fatto: p1.id, creati: 7 } });
  const s = (await a.chiama("/api/gestione/crea-ora-stato", { token: admin.token })).j.richiesta;
  assert.equal(s.stato, "fatta"); assert.equal(s.creati, 7);
  assert.equal((await chiedi({ quanti: 3 })).status, 200, "dopo la fine se ne può chiedere un'altra");
});

test("Surrexi fuori servizio: l'admin la spegne con un tasto, nessun messaggio consumato, e la riaccende", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("lia");
  const sv = (corpo, t = admin) => a.chiama("/api/gestione/aethra-servizio", { token: t.token, corpo });
  assert.equal((await sv({ fuori: true }, g)).status, 403);
  assert.equal((await sv({ fuori: true, messaggio: "Torniamo alle 22" })).status, 200);
  assert.equal((await a.chiama("/api/gestione/aethra-servizio-stato", { token: admin.token })).j.servizio.fuori, true);
  const r = await a.chiama("/api/aethra-gioco/parla", { token: g.token, corpo: { chiave: "msg-12345678", messaggi: [{ role: "user", content: "ciao" }] } });
  assert.equal(r.status, 503); assert.equal(r.j.fuoriServizio, true); assert.match(r.j.errore, /22/);
  await sv({ fuori: false });
  assert.equal((await a.chiama("/api/gestione/aethra-servizio-stato", { token: admin.token })).j.servizio.fuori, false);
});

test("Pausa/ripresa della produzione di enigmi: tasto nel pannello, letto anche dal pod", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("mara");
  const pausa = (corpo, t = admin) => a.chiama("/api/gestione/pausa-enigmi", { token: t.token, corpo });
  const stato = (t = admin) => a.chiama("/api/gestione/pausa-enigmi-stato", { token: t.token });
  assert.equal((await stato()).j.pausa, false, "all'inizio produce normalmente");
  assert.equal((await pausa({ pausa: true }, g)).status, 403, "solo l'admin");
  assert.equal((await pausa({ pausa: true })).status, 200);
  assert.equal((await stato()).j.pausa, true);
  assert.equal((await stato(g)).status, 403, "stato riservato all'admin");
  // lo stesso interruttore è quello che legge il pod con /api/aehtra/pausa-enigmi (niente k richiesto in lettura)
  assert.equal((await a.chiama("/api/aehtra/pausa-enigmi")).j.pausa, true);
  assert.equal((await pausa({ pausa: false })).status, 200);
  assert.equal((await stato()).j.pausa, false);
  assert.equal((await a.chiama("/api/aehtra/pausa-enigmi")).j.pausa, false);
});

test("Rendi/togli admin a un giocatore, dalla scheda Giocatori del pannello nell'app", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("mara");
  const ruolo = (corpo, t = admin) => a.chiama("/api/gestione/ruolo", { token: t.token, corpo });
  assert.equal((await ruolo({ nick: "mara", admin: true }, g)).status, 403, "solo l'admin");
  assert.equal((await ruolo({ nick: "mara", admin: true })).status, 200);
  assert.equal((await a.chiama("/api/gestione/utenti", { token: admin.token })).j.utenti.find(x => x.nick === "mara").admin, true);
  assert.equal((await ruolo({ nick: "mara", admin: false })).status, 200);
  assert.equal((await a.chiama("/api/gestione/utenti", { token: admin.token })).j.utenti.find(x => x.nick === "mara").admin, false);
});

test("Surrexi come servizio: il gioco chiama solo la sua API con la chiave, senza conoscere il pod", async () => {
  const a = crea({ AETHRA_API_URL: "https://aethra.prova", AETHRA_API_KEY: "chiave-servizio" });
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("nina");
  await a.chiama("/api/gestione/aethra-regala", { token: admin.token, corpo: { nick: "nina", pass: true, crediti: 5 } });
  const stato = async () => (await a.chiama("/api/acc/aethra-stato", { token: g.token })).j;
  const parla = (n) => a.chiama("/api/aethra-gioco/parla", { token: g.token, corpo: { chiave: "msg-api-" + n + "000", messaggi: [{ role: "user", content: "ciao" }] } });
  const reale = globalThis.fetch; let chiamate = [];
  try {
    let risposta = { ok: true, status: 200, json: async () => ({ risposta: "Ciao dal servizio" }) };
    globalThis.fetch = async (url, o) => { chiamate.push({ url: String(url), auth: o.headers.authorization }); if (risposta instanceof Error) throw risposta; return risposta; };
    const prima = (await stato()).crediti;
    let r = await parla(1);
    assert.equal(r.j.risposta, "Ciao dal servizio");
    assert.equal(chiamate[0].url, "https://aethra.prova/api/aethra/parla"); assert.equal(chiamate[0].auth, "Bearer chiave-servizio");
    assert.equal((await stato()).crediti, prima - 1, "messaggio consumato");
    risposta = { ok: true, status: 200, json: async () => ({ pronta: true, risposta: "Pod spento, ecco un aiuto", argomento: "aiuto" }) };
    r = await parla(2); assert.equal(r.j.pronta, true); assert.equal((await stato()).crediti, prima - 1, "pronta: restituito");
    risposta = { ok: false, status: 503, json: async () => ({ fuoriServizio: true, errore: "Torno presto" }) };
    r = await parla(3); assert.equal(r.status, 503); assert.equal(r.j.fuoriServizio, true); assert.equal((await stato()).crediti, prima - 1);
    risposta = new Error("rete");
    r = await parla(4); assert.equal(r.status, 200); assert.equal(r.j.pronta, true, "servizio muto: risposta pronta del gioco"); assert.equal((await stato()).crediti, prima - 1);
  } finally { globalThis.fetch = reale; }
});

test("Casi del Detective: il pod li prepara, l'admin li approva o li rimanda, i giocatori vedono solo gli approvati", async () => {
  const a = crea();
  const admin = await a.giocatore("admin1", { admin: true });
  const g = await a.giocatore("mara");
  const K = "segreto-di-prova";
  const caso = (titolo) => ({
    titolo, intro: "Di notte sparisce la spada del re.", tema: "Un museo di notte",
    sospettati: [{ nome: "Bruno", ruolo: "custode" }, { nome: "Elena", ruolo: "restauratrice" }, { nome: "Marco", ruolo: "visitatore" }],
    colpevole: "Bruno", movente: "Debiti.", moventiFalsi: ["Vendetta.", "Gelosia."], finale: "Chi aveva le chiavi ha usato la candela.",
    capitoli: [1, 2, 3].map((n) => ({ testo: `Capitolo ${n}: una ___ sul tavolo.`, parola: "candela", aiuto: "Fa luce",
      indizi: [{ testo: `Indizio vero ${n}`, vero: true }, { testo: `Pista falsa ${n}`, vero: false }] })),
    verifica: { risposta: "Bruno", giusta: true },
  });
  // il pod senza token non carica niente
  assert.equal((await a.chiama("/api/casi", { corpo: [caso("Il furto")] })).status, 403);
  const su = await a.chiama("/api/casi?k=" + K, { corpo: [caso("Il furto"), caso("Il furto"), { titolo: "rotto" }] });
  assert.equal(su.status, 200); assert.equal(su.j.salvati, 1, "doppioni e casi incompleti scartati");
  assert.equal((await a.chiama("/api/casi")).j.casi.length, 0, "non approvato: i giocatori non lo vedono");
  const lista = await a.chiama("/api/gestione/casi", { token: admin.token });
  assert.equal(lista.j.casi.length, 1); assert.equal(lista.j.conta.nuovo, 1);
  assert.equal(lista.j.produzione.pausa, false, "produzione attiva di partenza");
  assert.equal((await a.chiama("/api/gestione/casi-produzione", { token: g.token, corpo: { pausa: true } })).status, 403, "fermarla è solo dell'admin");
  assert.equal((await a.chiama("/api/gestione/casi-produzione", { token: admin.token, corpo: { pausa: true } })).j.pausa, true);
  assert.equal((await a.chiama("/api/casi-da-rivedere?k=" + K)).j.pausa, true, "il pod vede lo stop");
  assert.equal((await a.chiama("/api/gestione/casi", { token: admin.token })).j.produzione.pausa, true);
  await a.chiama("/api/gestione/casi-produzione", { token: admin.token, corpo: { pausa: false } });
  assert.equal((await a.chiama("/api/casi-da-rivedere?k=" + K)).j.pausa, false, "ripartita");
  const id = lista.j.casi[0].id;
  assert.equal((await a.chiama("/api/gestione/casi", { token: g.token })).status, 403, "solo l'admin");
  // segnalazione → revisione → il pod lo riscrive → torna da approvare
  assert.equal((await a.chiama("/api/gestione/caso-segnala", { token: admin.token, corpo: { id, dove: "capitolo 2", motivo: "la pista falsa è troppo ovvia" } })).status, 200);
  const dr = await a.chiama("/api/casi-da-rivedere?k=" + K);
  assert.equal(dr.j.casi.length, 1); assert.equal(dr.j.casi[0].segnalati[0].dove, "capitolo 2"); assert.equal(dr.j.errori.length, 1);
  assert.equal((await a.chiama("/api/casi-rivisto?k=" + K, { corpo: { id, caso: { ...caso("Il furto"), intro: "Riscritto." } } })).status, 200);
  const dopo = (await a.chiama("/api/gestione/casi", { token: admin.token })).j.casi[0];
  assert.equal(dopo.stato, "nuovo"); assert.equal(dopo.tornato, true); assert.equal(dopo.intro, "Riscritto."); assert.equal(dopo.storia.length, 1);
  // approvato: arriva ai giocatori, senza note interne
  assert.equal((await a.chiama("/api/gestione/caso", { token: admin.token, corpo: { id, stato: "ok" } })).status, 200);
  const pub = (await a.chiama("/api/casi")).j.casi;
  assert.equal(pub.length, 1); assert.equal(pub[0].colpevole, "Bruno"); assert.equal(pub[0].storia, undefined); assert.equal(pub[0].verifica, undefined);
});

test("Rivincita consensuale tra due avversari e richieste contemporanee", async () => {
  const a=crea(), x=await a.giocatore("orione"), y=await a.giocatore("perseo"), z=await a.giocatore("andromeda");
  const risposte=(await import("../eco/risposte.js")).default;
  const [primo,secondo]=percorsi.classica;
  const api=(utente,azione,corpo)=>a.chiama("/api/acc/"+azione,{token:utente.token,corpo});
  const codice=(await api(x,"duello-classica-cerca",{enigma:primo})).j.duello.codice;
  await api(y,"duello-classica-cerca",{enigma:primo});
  const richiesta={codice,enigma:secondo};
  assert.equal((await api(x,"duello-rivincita",richiesta)).status,409);
  await api(x,"duello-mossa",{codice,risolta:true,parola:risposte[primo][0],tentativi:1});
  assert.equal((await api(z,"duello-rivincita",richiesta)).status,403);
  const esiti=await Promise.all([api(x,"duello-rivincita",richiesta),api(y,"duello-rivincita",richiesta)]);
  assert.ok(esiti.every(r=>r.status===200),JSON.stringify(esiti));
  const nuovo=esiti[0].j.duello.codice;
  assert.equal(nuovo,esiti[1].j.duello.codice);
  const ricevente=esiti[0].j.ricevuto?x:y;
  assert.equal((await api(z,"duello-entra",{codice:nuovo})).status,403);
  const inviti=(await api(ricevente,"duello-inviti",{})).j.inviti;
  assert.equal(inviti.filter(i=>i.codice===nuovo).length,1);
  assert.equal((await api(ricevente,"duello-entra",{codice:nuovo})).j.duello.iniziato,true);
  const vista = async u => (await api(u,"duello-stato",{codice:nuovo})).j.duello;
  assert.deepEqual((await vista(x)).serie,{io:1,rivale:0});
  assert.deepEqual((await vista(y)).serie,{io:0,rivale:1});
  await api(y,"duello-mossa",{codice:nuovo,risolta:true,parola:risposte[secondo][0],tentativi:1});
  const terzo=(await api(y,"duello-rivincita",{codice:nuovo,enigma:primo})).j.duello.codice;
  const pari=await api(x,"duello-entra",{codice:terzo});
  assert.deepEqual(pari.j.duello.serie,{io:1,rivale:1});
});

test("Quattro weekend distinti, un ticket per vincitore anche con letture concorrenti",async()=>{
  const a=crea(),x=await a.giocatore("orione"),y=await a.giocatore("perseo");
  const st=a.U.ctx.storage;
  const leggi=async u=>(await a.chiama("/api/acc/tornei",{token:u.token})).j.circuito_annuale.ticket_settimanali;
  for(const giorno of ["2026-11-07","2026-11-14","2026-11-21","2026-11-28","2026-12-05"]){
    await st.put("tn:"+giorno,{membri:{[x.id]:{p:50,fatti:[0,1]},[y.id]:{p:50,fatti:[0]}}});
    await st.put("ticket-pendente:"+giorno,true);
  }
  assert.deepEqual(await Promise.all([leggi(x),leggi(x),leggi(y)]),[4,4,0]);
  assert.equal(await leggi(x),4);
  assert.equal(await st.get("ticket-pendente:2026-12-05"),true);
});

test("Atlante condiviso: una stella al giorno, autori unici e archivio dopo cinque giorni", async () => {
  const {accendiGiorno,atlanteClub}=await import("../eco/cielo_club.js");
  const a=crea(),st=a.U.ctx.storage, club={nome:"Orione",creato:"2026-01-03"};
  const sett="2026-49", giorno="2026-12-01";
  await Promise.all([["1","Nova"],["2","Atlas"],["1","Nova"]].map(([id,n])=>accendiGiorno(st,club,sett,giorno,id,n)));
  let vista=await atlanteClub(st,club,sett);
  assert.deepEqual(vista.corrente.giorni[giorno],["Nova","Atlas"]);
  for(let i=2;i<=5;i++) await accendiGiorno(st,club,sett,"2026-12-0"+i,"1","Nova");
  vista=await atlanteClub(st,club,"2026-50");
  assert.deepEqual(vista.corrente.giorni,{});
  assert.equal(vista.archivio.length,1);
  assert.equal(Object.keys(vista.archivio[0].giorni).length,5);
  assert.equal((await atlanteClub(st,{...club,creato:"2026-12-09"},"2026-50")).archivio.length,0);
});

test("Enigma giornaliero del club: una soluzione verificata accende il cielo comune",async()=>{
  const a=crea(),x=await a.giocatore("altair"),y=await a.giocatore("vega");
  const api=(u,rotta,corpo)=>a.chiama("/api/acc/"+rotta,{token:u.token,corpo});
  const risposte=(await import("../eco/risposte.js")).default, id=Object.keys(risposte)[0];
  assert.equal((await api(x,"club-crea",{nome:"Astrolabio"})).status,200);
  assert.equal((await api(y,"club-entra",{nome:"Astrolabio"})).status,200);
  await api(x,"club-enigma",{enigma:id});
  assert.equal((await api(x,"club-enigma",{id,risolta:true,parola:"errata"})).status,409);
  const r=await api(x,"club-enigma",{id,risolta:true,parola:risposte[id][0]});
  assert.equal(r.status,200,JSON.stringify(r.j));
  const club=(await api(y,"club",{})).j.club;
  assert.deepEqual(club.enigma.autori,["altair"]);
  assert.equal(club.enigma.chiusaDaMe,false);
  assert.equal(r.j.club.enigma.chiusaDaMe,true);
  const doppi = await Promise.all([y,y].map(u=>api(u,"club-enigma",{id,risolta:true,parola:risposte[id][0]})));
  assert.ok(doppi.every(r=>r.status===200));
  const dopo=(await api(x,"club",{})).j.club;
  assert.deepEqual(dopo.enigma.autori,["altair","vega"]);
  assert.equal(dopo.xp,club.xp);
  const vista=club.atlante;
  assert.deepEqual(Object.values(vista.corrente.giorni).flat(),["altair"]);
});

// Avventure narrative. Dati inventati, senza contenuti del catalogo editoriale.
function progettoAvventura() {
  const tappe = Array.from({ length: 10 }, (_, i) => ({ id_editoriale: 'T' + i,
    titolo: 'Scoperta ' + i, parola: 'riservata' + String.fromCharCode(97 + i),
    indizi: ['Indizio uno', 'Indizio due', 'Indizio tre', 'Indizio quattro', 'Indizio cinque'],
    definizione: 'Spiegazione ' + i, scena_prima: 'Inizio scena ' + i, scena_dopo: 'Fine scena ' + i }));
  return { titolo: 'Avventura di prova', taglia: 'medio', prologo: 'L’inizio', epilogo: 'Il finale riservato',
    premio: 'Memoria del cielo', capitoli: [0, 1].map((c) => ({ titolo: 'Capitolo ' + c,
      tappe: tappe.slice(c * 5, c * 5 + 5).map(t => t.id_editoriale) })), tappe };
}

test('avventure: importazione atomica e riservata, revisione, demo, acquisto, progressi e ritiro', async () => {
  const a = crea(), admin = await a.giocatore('editor', { admin: true }), g = await a.giocatore('lettore', { monete: 700 });
  const progetto = progettoAvventura();
  const gestione = (p, corpo, token = admin.token) => a.chiama('/api/gestione/' + p, { token, corpo });
  const acc = (p, corpo) => a.chiama('/api/acc/' + p, { token: g.token, corpo });
  assert.equal((await gestione('avventura-importa', { progetto }, g.token)).status, 403);
  assert.equal((await a.chiama('/api/gestione/avventura-anteprima?id=esp-1')).status, 403);
  const rotto = structuredClone(progetto); rotto.tappe[4] = null;
  assert.equal((await gestione('avventura-importa', { progetto: rotto })).status, 400);
  assert.equal(await a.R.ctx.storage.get('qN'), undefined);
  const doppio = await Promise.all([0, 1].map(() => gestione('avventura-importa', { progetto })));
  const id = doppio[0].j.id;
  assert.equal(doppio[0].status, 200, JSON.stringify(doppio[0].j)); assert.equal(doppio[1].j.id, id);
  assert.equal(await a.R.ctx.storage.get('qN'), 10);
  const ante = (await gestione('avventura-anteprima?id=' + id)).j;
  assert.equal(ante.enigmi.length, 10); assert.ok(Object.values(ante.stati).every(s => s === 'nuovo'));
  const primo = ante.enigmi[0], secondo = ante.enigmi[1];
  const tappa = (e, altro = {}) => acc('espansione-tappa', { id, enigma: e.id, ...altro });
  assert.equal((await tappa(primo, { demo: true })).status, 404);
  assert.equal((await acc('espansioni')).j.pacchetti.length, 0);
  assert.equal((await gestione('espansione-pubblica', { id })).status, 409);
  assert.equal((await gestione('espansione-modifica', { id, avventura: { ...ante.avventura, tappe: [null] } })).status, 400);
  assert.equal((await gestione('avventura-enigma-modifica', { ...secondo, pacchetto: id, definizione: 'Spiegazione rivista' })).status, 200);
  for (const e of ante.enigmi) {
    const r = await gestione('enigma', { id: e.id, stato: 'ok', destinazione: 'espansioni' });
    assert.equal(r.status, 200, JSON.stringify(r.j));
  }
  assert.equal((await acc('espansioni')).j.pacchetti.length, 0, 'un percorso completo attende la pubblicazione esplicita');
  assert.equal((await gestione('espansione-pubblica', { id })).status, 200);
  const catalogo = (await acc('espansioni')).j.pacchetti[0];
  assert.equal(catalogo.demo.id, primo.id); assert.equal(catalogo.racconto.capitoli[0].tappe, 5);
  assert.equal(catalogo.avventura, undefined); assert.deepEqual(catalogo.enigmi, []);
  for (const e of ante.enigmi.slice(1)) assert.ok(!JSON.stringify(catalogo).includes(e.parola));
  assert.ok(!JSON.stringify(catalogo).includes(progetto.epilogo));
  const gratis = (await a.chiama('/api/enigmi?approvati=1')).j.enigmi;
  assert.ok(gratis.every(e => !ante.enigmi.some(t => t.id === e.id)));
  assert.equal((await tappa(secondo, { demo: true })).status, 404);
  assert.equal((await tappa(primo)).status, 403);
  assert.equal((await tappa(primo, { demo: true, risolta: true, parola: primo.parola })).status, 200);
  const dopoDemo = (await acc('espansioni')).j.pacchetti[0];
  assert.equal(dopoDemo.demoGiocata, true); assert.equal(dopoDemo.progresso, undefined); assert.deepEqual(dopoDemo.enigmi, []);
  await attiva(a, admin);
  const acquisto = await acc('espansione-acquista', { id });
  assert.equal(acquisto.status, 200, JSON.stringify(acquisto.j)); assert.equal(acquisto.j.saldo.monete, 420);
  await a.R.ctx.storage.put('q:000000002', { ...secondo, parola: 'sostituita', stato: 'nuovo' });
  const libro = (await acc('espansioni')).j.pacchetti[0];
  assert.equal(libro.enigmi.length, 10); assert.equal(libro.avventura.epilogo, progetto.epilogo);
  assert.equal(libro.enigmi[1].parola, secondo.parola); assert.equal(libro.enigmi[1].definizione, 'Spiegazione rivista');
  assert.deepEqual(libro.progresso.risolte, [primo.id], 'la demo conserva il progresso dopo l’acquisto');
  assert.equal((await tappa(secondo, { account: 'altro-account' })).status, 403);
  assert.equal((await tappa(secondo, { risolta: true, parola: 'errata' })).status, 409);
  assert.equal((await tappa({ id: 'estraneo' })).status, 404);
  const arr = await Promise.all(ante.enigmi.slice(1).map(e => tappa(e)));
  assert.ok(arr.every(r => r.status === 200));
  const completato = (await tappa(secondo, { risolta: true, parola: secondo.parola })).j.progresso;
  assert.equal(completato.esplorate.length, 10); assert.equal(completato.risolte.length, 2);
  assert.equal(completato.memoria.nome, progetto.premio);
  assert.deepEqual((await tappa(secondo)).j.progresso.memoria, completato.memoria);
  assert.equal((await saldo(a, g)).saldo.monete, 420);
  await gestione('espansione-ritira', { id });
  assert.equal((await acc('espansioni')).j.pacchetti[0].enigmi.length, 10);
  await acc('elimina-account', { conferma: 'ELIMINA' });
  assert.equal((await a.U.ctx.storage.list({ prefix: 'avv:' + g.id + ':' })).size, 0);
  assert.equal((await a.U.ctx.storage.list({ prefix: 'avv-premio:' + g.id + ':' })).size, 0);
});

test("Percorso di un nuovo account: ordine Solo, 10 vittorie umane e code separate", async () => {
  const a = crea(), x = await a.giocatore("novizio", { esperto: false }), y = await a.giocatore("rivale");
  const api = (u, route, corpo) => a.chiama("/api/acc/" + route, { token: u.token, corpo });
  const risolti = Object.fromEntries(percorsi.solo.map(id => [id, catalogoPercorsi.get(id).parola]));
  assert.equal((await api(x, "duello-classica-cerca", {})).status, 403);
  for (const route of ["stanza-crea", "torneo-mossa", "club-enigma", "sfida-esito", "espansione-tappa"])
    assert.equal((await api(x, route, {})).status,403);
  const veterano = await a.giocatore("veterano", { esperto: false });
  await a.U.ctx.storage.put("de:" + veterano.id, 1002);
  assert.equal((await api(veterano, "percorso")).j.preesistente, true);
  assert.equal((await api(veterano, "percorso")).j.vittorie, 10);
  const classico = await a.giocatore("vecchiorivale", { esperto: false });
  await a.U.ctx.storage.put("mv:" + classico.id + ":0000001", {tipo:"classica", chiave:"classica:1234:100:" + classico.id});
  const storico = (await api(classico, "percorso")).j;
  assert.equal(storico.solo.length, 10);
  assert.equal(storico.vittorie, 0);
  const fuoriOrdine = { ...risolti, [percorsi.solo[0]]: "risposta errata" };
  assert.deepEqual((await api(x, "percorso", { soluzioni: fuoriOrdine, vittorie: 10 })).j.solo, []);
  const nove = { ...risolti, [percorsi.solo[9]]: "" };
  for (let n = 0; n < 2; n++) assert.equal((await api(x, "percorso", { soluzioni: nove })).j.solo.length, 9);
  assert.equal((await api(x, "duello-classica-cerca", {})).status, 403);
  assert.equal((await api(x, "percorso", { soluzioni: risolti })).j.solo.length, 10);
  for (let n = 0; n < 10; n++) {
    assert.equal((await api(x, "duello-cerca", {})).status, 403);
    const match = (await api(x, "duello-classica-cerca", { enigma: percorsi.classificata[n] })).j.duello;
    assert.ok(percorsi.classica.includes(match.enigma));
    await api(y, "duello-classica-cerca", {});
    const mossa = { codice: match.codice, risolta: true, tentativi: 1 };
    await api(x, "duello-mossa", { ...mossa, parola: "errore" });
    assert.equal((await api(x, "percorso")).j.vittorie, n);
    for (let i = 0; i < 2; i++) await api(x, "duello-mossa", { ...mossa, parola: catalogoPercorsi.get(match.enigma).parola });
    assert.equal((await api(x, "percorso")).j.vittorie, n + 1);
  }
  const esito = await api(x, "duello-cerca", { enigma: percorsi.classica[0] });
  assert.ok(percorsi.classificata.includes(esito.j.duello.enigma));
  const { registraVittoria } = await import("../eco/percorsi.js");
  for (const extra of [{ b: { bot: true } }, { nonVerificata: true }, { motivo: "resa" }]) {
    const st = a.U.ctx.storage;
    await st.put('percorso:' + y.id, { solo: percorsi.solo, vittorie: 0 });
    await registraVittoria(st, { a: x, b: y, codice: "1234", t: 1, enigma: percorsi.classica[0], classica: true, ...extra }, y.id);
    assert.equal((await api(y, "percorso")).j.vittorie, 0);
  }
});

test("Revisione del catalogo, blocco delle modifiche concorrenti e bozze pubblicabili", async () => {
  const a = crea(), admin = await a.giocatore("editor", {admin: true}), st = a.R.ctx.storage;
  const revisione = (await import("../eco/revisione_catalogo.json", {with: {type:"json"}})).default;
  const revisioneApi = () => a.chiama("/api/gestione/catalogo-ripartisci", {token: admin.token, corpo: {}});
  const q = id => 'q:' + id.slice(7).padStart(9, '0');
  for (const r of revisione) await st.put(q(r.id), { id:r.id, parola:r.parola, indizi:r.originali, stato:"ok" });
  await st.put("pa:" + revisione[0].id, "esp-esistente");
  assert.equal((await revisioneApi()).status, 409);
  assert.equal((await st.list({prefix:"pk:"})).size, 0);
  await st.delete("pa:" + revisione[0].id);
  assert.equal((await revisioneApi()).j.pacchetti, 23);
  assert.equal((await revisioneApi()).j.gia, true);
  assert.equal((await st.list({prefix:"q:"})).values().filter(v => v.stato === "no").toArray().length, 13);
  const { pubblica, contenuto } = await import("../eco/raccolta.js");
  const classiche = new Set(percorsi.classica.flatMap(id => catalogoPercorsi.get(id).forme));
  assert.equal(percorsi.classica.length,100);
  const gruppi = [percorsi.solo, percorsi.classica, percorsi.classificata, percorsi.weekend, ...Object.values(percorsi.espansioni)].flat();
  assert.equal(new Set(gruppi).size, gruppi.length);
  for (const id of [...percorsi.classificata,...percorsi.weekend]) assert.ok(!catalogoPercorsi.get(id).forme.some(w => classiche.has(w)));
  for (const [, p] of await st.list({prefix:"pk:"})) {
    assert.equal((await pubblica(st,p.id,"admin")).ok,true);
    const c = await contenuto(st,p.id);
    assert.equal(c.enigmi.length,p.enigmi.length);
    assert.ok(c.enigmi.every(e => !classiche.has(e.parola) && e.indizi.length === 5));
  }
});

test("Affinità: pesi, tetto, vettori reali e parità fra il Worker e l'archivio mobile", async () => {
  const { readFile } = await import("node:fs/promises");
  const { gunzipSync } = await import("node:zlib");
  const { centesimi, percentualiHttp, percentualeTorneo } = await import("../eco/affinita.js");
  assert.deepEqual([[100,0,0,0,0],[0,100,0,0,0],[0,0,100,0,0],[0,0,0,100,0],[0,0,0,0,100],[100,100,100,100,100]]
    .map(v => centesimi(...v)),[3000,3000,2500,1000,500,9999]);
  const root = new URL("../",import.meta.url);
  const env = {ASSETS:{fetch:async req => new Response(await readFile(new URL(new URL(req.url).pathname.slice(1),root)))}};
  const file = await readFile(new URL("apps/gioco/assets/dati/affinita.bin",root));
  const size = file.readUInt32LE(0), h = JSON.parse(file.subarray(4,size+4));
  const vocab = (await readFile(new URL("apps/gioco/assets/dati/vocabolario.txt",root),"utf8")).split("\n").concat(h.extra);
  for (const [parola,tentativo] of [["candela","stoppino"],["bicchiere","bottiglia"],["mosca","mosche"]]) {
    const response = await percentualiHttp(new Request("https://esempio.test/api/affinita/riga?parola="+parola),env);
    assert.equal(response.status,200);
    assert.equal(response.headers.get("x-affinity-vocabolario"),h.vocabolario);
    const [offset,length] = h.righe[parola];
    const start = size + 4 + offset;
    const mobile = gunzipSync(file.subarray(start,start+length));
    assert.deepEqual(Buffer.from(await response.arrayBuffer()),mobile);
    assert.equal(await percentualeTorneo(env,parola,tentativo),mobile.readUInt16LE(2*vocab.indexOf(tentativo))/100);
  }
  // Ogni enigma iniziale deve avere almeno due buone piste distinte dalla soluzione.
  const legami = JSON.parse(await readFile(new URL("eco/legami_editoriali.json", root), "utf8")).vicinanzeSolo;
  for (const id of percorsi.solo) {
    const e = catalogoPercorsi.get(id);
    const [offset, length] = h.righe[e.parola];
    const start = size + 4 + offset;
    const mobile = gunzipSync(file.subarray(start, start + length));
    const vicine = [];
    for (const tentativo of Object.keys(legami[e.parola])) {
      assert.ok(!e.forme.includes(tentativo), tentativo);
      const risultato = await percentualeTorneo(env, e.parola, tentativo);
      assert.ok(risultato !== null && risultato < 100, tentativo);
      if (risultato >= 80) vicine.push(tentativo);
      assert.equal(risultato, mobile.readUInt16LE(2 * vocab.indexOf(tentativo)) / 100);
    }
    assert.ok(vicine.length >= 2, e.parola);
  }
  for (const [prima, dopo] of [["vetro", "acqua"], ["acqua", "tazza"], ["tazza", "boccale"], ["boccale", "calice"]]) {
    assert.ok(await percentualeTorneo(env, "bicchiere", prima) < await percentualeTorneo(env, "bicchiere", dopo));
  }
  assert.ok(await percentualeTorneo(env,"candela","stoppino") >= 30);
  assert.ok(await percentualeTorneo(env,"candela","automobile") <= 5);
});

test("accesso al gioco: migrazione della sessione, scadenza e logout", async () => {
  const a = crea();
  const g = await a.giocatore("sessione");
  const st = a.U.ctx.storage;
  const [chiave] = (await st.list({ prefix: "s:" })).keys();
  assert.ok(chiave.startsWith("s:h:") && !chiave.includes(g.token));
  const entra = token => a.chiama("/api/acc/io", { token });
  const sessione = await st.get(chiave);
  await st.delete(chiave);
  await st.put("s:" + g.token, sessione);
  assert.equal((await entra(g.token)).status, 200);
  assert.equal(await st.get("s:" + g.token), undefined);
  assert.deepEqual(await st.get(chiave), sessione);
  const secondo = await a.U.nuovaSessione(g.id);
  assert.equal((await a.chiama("/api/acc/esci", { token: secondo, corpo: {} })).status, 200);
  assert.equal((await entra(secondo)).status, 401);
  a.orologio.ora += 30 * 86400000 - 1;
  assert.equal((await entra(g.token)).status, 200);
  a.orologio.ora++;
  assert.equal((await entra(g.token)).status, 401);
  assert.equal(await st.get(chiave), undefined);
});

test("Lab: credenziale amministrativa distinta, temporanea e revocabile", async t => {
  const env = { AETHRA_ADMIN_EMAIL: "responsabile@example.test", GOOGLE_WEB_CLIENT_ID_AEHTRA: "lab-test" };
  const a = crea(env);
  const stub = { sub: "lab-test", aud: env.GOOGLE_WEB_CLIENT_ID_AEHTRA, email: env.AETHRA_ADMIN_EMAIL, email_verified: false };
  t.mock.method(globalThis, "fetch", async () => Response.json(stub));
  const login = async () => (await a.chiama("/api/aehtra/account-google", { corpo: { idToken: "test" } })).j;
  const pannello = async k => (await a.chiama("/api/aehtra/piani-elenco?k=" + encodeURIComponent(k))).status;
  assert.equal((await login()).chiaveAdmin, undefined);
  stub.email_verified = true;
  const primo = await login();
  assert.ok(primo.chiaveAdmin && primo.chiaveAdmin !== a.env.AFFINITY_TOKEN);
  const secondo = await login();
  assert.equal(await pannello(primo.chiaveAdmin), 403);
  assert.equal(await pannello(secondo.chiaveAdmin), 200);
  await a.chiama("/api/aehtra/account-esci", { corpo: { sessione: secondo.sessione } });
  assert.equal(await pannello(secondo.chiaveAdmin), 403);
  const terzo = await login();
  const st = a.R.ctx.storage;
  const accesso = await st.get("lab:accesso");
  assert.ok(!JSON.stringify(accesso).includes(terzo.chiaveAdmin));
  assert.ok(accesso.scade > Date.now() && accesso.scade <= Date.now() + 8 * 3600000);
  await st.put("lab:accesso", { ...accesso, scade: Date.now() - 1 });
  assert.equal(await pannello(terzo.chiaveAdmin), 403);
});

test("Google rispetta la sospensione dell'account di gioco", async t => {
  const a = crea({ GOOGLE_CLIENT_ID: "gioco-test" });
  const g = await a.giocatore("sospeso");
  const st = a.U.ctx.storage;
  const u = await st.get("u:" + g.id);
  await st.put("u:" + g.id, { ...u, bloccato: true });
  const prima = await st.list({ prefix: "s:" });
  t.mock.method(globalThis, "fetch", async () => Response.json({
    aud: a.env.GOOGLE_CLIENT_ID, email_verified: true, email: u.email,
  }));
  const r = await a.chiama("/api/acc/google", { corpo: { credential: "test" } });
  assert.equal(r.status, 403);
  assert.equal(r.j.salvataggio, undefined);
  assert.equal(r.j.token, undefined);
  assert.deepEqual(await st.list({ prefix: "s:" }), prima);
});

test("web: risposte personali fuori dalla cache, risorse del gioco disponibili offline", async () => {
  const { default: worker } = await import("../eco/worker_avventure.js");
  const url = "https://affinity.test";
  const a = crea();
  const g = await a.giocatore("privato");
  const req = new Request(url + "/api/acc/io", { headers: { authorization: "Bearer " + g.token } });
  const r = await worker.fetch(req, a.env, {});
  assert.equal(r.status, 200);
  assert.match(r.headers.get("cache-control"), /no-store/);
  const { runInNewContext } = await import("node:vm");
  const { readFile } = await import("node:fs/promises");
  const eventi = {};
  const eliminate = [];
  const copie = new Map();
  let online = true;
  const self = { location: new URL(url), addEventListener(tipo, f) { eventi[tipo] = f; }, clients: { async claim() {} } };
  runInNewContext(await readFile(new URL("../sw.js", import.meta.url), "utf8"), {
    self, URL, caches: {
      async delete(nome) { eliminate.push(nome); },
      async open() {
        return { async put(k, v) { copie.set(k, v); }, async match(k) { return copie.get(k)?.clone(); } };
      },
    },
    fetch: async () => {
      if (!online) throw new Error("offline");
      return new Response("gioco");
    },
  });
  let attivazione;
  eventi.activate({ waitUntil(p) { attivazione = p; } });
  await attivazione;
  assert.deepEqual(eliminate, ["affinity-app-v1", "affinity-app-v2"]);
  const gestita = request => {
    let attesa;
    eventi.fetch({ request, respondWith(p) { attesa = p; } });
    return attesa;
  };
  assert.equal(gestita(req), undefined);
  assert.equal(gestita(new Request(url + "/api/acc/io")), undefined);
  assert.equal(gestita(new Request(url + "/?k=esempio")), undefined);
  const modulo = new Request(url + "/modules/m01.js?v=1");
  assert.equal(await (await gestita(modulo)).text(), "gioco");
  assert.ok(copie.has(url + "/modules/m01.js"));
  online = false;
  assert.equal(await (await gestita(modulo)).text(), "gioco");
});

test("Circuito su quattro qualificati: prenotazione atomica, rimborso, orario e podio", async () => {
  const a = crea(), st = a.U.ctx.storage;
  const g = await Promise.all(["bellatrix","deneb","arturo","polare"].map(n => a.giocatore(n)));
  const api = (u, route, corpo) => a.chiama("/api/acc/" + route, {token:u.token, corpo});
  const circuito = async () => (await api(g[0],"tornei")).j.circuito_annuale;
  let {finale} = await circuito(), id = finale.id;
  assert.equal(id,undefined);
  const entra = u => api(u, "finale-iscriviti", {id});
  const settimane = ["2026-11-07","2026-11-14","2026-11-21","2026-11-28"];
  assert.equal((await entra(g[0])).status,409);
  for (const u of g.slice(0,3)) await st.put("ticket-weekend:"+u.id, settimane);
  assert.deepEqual((await circuito()).finale,{qualificati:3, iscritto:false, aperta:false});
  await st.put("ticket-weekend:"+g[3].id, settimane);
  finale=(await circuito()).finale; id=finale.id; assert.ok(id);
  assert.equal((await entra(g[0])).status,503);
  assert.equal((await circuito()).ticket_settimanali,4);
  await a.riservaTornei(C.ENIGMI_PUNTEGGIO);
  const due = await Promise.all([entra(g[0]), entra(g[0])]);
  assert.deepEqual(due.map(x=>x.status),[200,200],JSON.stringify(due));
  assert.equal((await circuito()).finale.iscritto,true);
  assert.equal((await circuito()).ticket_settimanali,0);
  assert.equal((await api(g[1],"torneo-preventivo-iscrizione",{id})).status,409);
  await api(g[0],"torneo-esci",{id});
  assert.equal((await circuito()).ticket_settimanali,4);
  for (const u of g) assert.equal((await entra(u)).status,200);
  a.orologio.ora = Date.parse(finale.inizio);
  await api(g[0],"torneo-stato",{id});
  const t = await st.get("tr:"+id);
  assert.equal(t.stato,"in_corso");
  for (let i=0;i<3;i++) {
    for (let j=0;j<3-i;j++) {
      const r=await api(g[i],"torneo-mossa",{id,indice:j,azione:"prova",parola:t.enigmi[j].parola});
      assert.equal(r.status,200,JSON.stringify(r.j));
    }
  }
  a.orologio.ora = Date.parse(t.fine)+1;
  await api(g[0],"torneo-stato",{id});
  for (let i=0;i<3;i++) {
    const p=(await api(g[i],"premio-circuito")).j;
    assert.equal(p.senzaVideoFino, a.orologio.ora+[30,7,3][i]*86400000);
    assert.deepEqual(p.mondiali || [],i === 0 ? [id] : []);
  }
  assert.equal((await circuito()).premio.mondiali.length,1);
  const tessera = (await api(g[0],"collezione-mondiale")).j.biglietti[0];
  assert.equal(tessera.nome,g[0].nick);
  assert.deepEqual(tessera.podio.map(v=>v.nick),g.slice(0,3).map(u=>u.nick));
  assert.equal(tessera.data,new Date(a.orologio.ora).toISOString());
});

test("Diretta eliminazione: stelle dai tentativi, parole solo a sfida conclusa", async () => {
  const a=crea(), {g,t}=await preparaTorneo(a,{formato:"eliminazione",capienza:8});
  for (const u of g) await iscrivi(a,u,t);
  const st=a.U.ctx.storage, torneo=await st.get("tr:"+t.id);
  const s=torneo.tabellone.sfide[0][0], primo=g.find(u=>u.id===s.a), secondo=g.find(u=>u.id===s.b);
  const spettatore=await a.giocatore("vega");
  const guarda=async()=> (await a.chiama("/api/acc/torneo-spettatore",{token:spettatore.token,corpo:{partita:t.id}})).j;
  const mossa=(u,azione,parola)=>a.chiama("/api/acc/torneo-mossa",{token:u.token,corpo:{id:t.id,azione,parola}});
  await mossa(primo,"prova","quarzo");
  const prima=await guarda(), cielo=prima.duelli.find(d=>d.enigma===s.enigma);
  assert.equal(cielo.giocatori[0].tentativi,1);
  assert.ok(!JSON.stringify(prima).includes("quarzo"));
  await mossa(primo,"prova",torneo.enigmi[s.enigma].parola);
  await mossa(secondo,"arrenditi");
  const mioStorico = await a.chiama("/api/acc/torneo-stato",{token:primo.token,corpo:{id:t.id,storicoSerie:true}});
  assert.deepEqual(mioStorico.j.torneo.mancheConcluse[0].storico.map(x=>x.parola),["quarzo",torneo.enigmi[s.enigma].parola]);
  const dopo=(await guarda()).duelli.find(d=>d.enigma===s.enigma);
  assert.equal(dopo.chiusa,true);
  assert.equal(dopo.giocatori[0].migliore,100);
  assert.deepEqual(dopo.giocatori[0].parole,["quarzo",torneo.enigmi[s.enigma].parola]);
});

test("Scheda iscrizione: incasso reale dopo un ritiro, scadenza, ripartizione e previsione a capienza piena", async () => {
  const a = crea();
  const {g,t,creatore} = await preparaTorneo(a,{capienza:16,giocatori:5});
  for (const u of g) await iscrivi(a,u,t);
  await a.chiama("/api/acc/torneo-esci",{token:g[0].token,corpo:{id:t.id}});
  const r = await a.chiama("/api/acc/torneo-preventivo-iscrizione",{token:creatore.token,corpo:{id:t.id}});
  assert.equal(r.status,200);
  assert.deepEqual([r.j.posti,r.j.quota,r.j.incassato,r.j.commissioneAttuale,r.j.montepremiAttuale,r.j.montepremiMassimo],
    [4,100,400,40,360,1440]);
  assert.deepEqual(r.j.premiAttuali,[180,108,72]);
  assert.equal(r.j.costoCreazione,250);
  assert.equal(r.j.minimo,4);
  assert.equal(r.j.iscrizioniFino,t.iscrizioniFino);
});

test("Rientro tornei: stessa ricevuta, stesse parole, percentuali e timer per il solo partecipante", async () => {
  for (const formato of ["punteggio","eliminazione"]) {
    const a=crea();
    const {g,t}=await preparaTorneo(a,{formato,capienza:8});
    for (const u of g) await iscrivi(a,u,t);
    const st=a.U.ctx.storage, tr=await st.get("tr:"+t.id);
    // Usa gli stessi asset binari della build; un bersaglio del catalogo rende misurabile la parola errata.
    const {readFile} = await import("node:fs/promises");
    a.env.ASSETS = {fetch:async r=>new Response(await readFile(new URL(".."+new URL(r.url).pathname,import.meta.url)))};
    const sfida=tr.tabellone?.sfide[0][0];
    const mano=sfida?.enigma ?? 0;
    tr.enigmi[mano].parola="bicchiere";
    await st.put("tr:"+t.id,tr);
    const io=sfida?g.find(u=>u.id===sfida.a):g[0], altro=g.find(u=>u.id!==io.id);
    const api=(u,via,d)=>a.chiama("/api/acc/torneo-"+via,{token:u.token,corpo:{id:t.id,...d}});
    const partita=j=>sfida?j.torneo.tabellone.sfide.flat().find(v=>v.mia)?.mia:j.torneo.mio.enigmi[0];
    const dati={indice:0,mano,azione:"prova",parola:"calice",invio:"prova-unica-0001"};
    const r=await api(io,"mossa",dati);
    a.orologio.ora+=8000;
    const secondo=await api(io,"mossa",dati);
    assert.equal(r.status,200);
    assert.ok(r.j.percentuale>80);
    assert.equal(secondo.j.percentuale,r.j.percentuale);
    const m=partita((await api(io,"stato")).j);
    assert.equal(m.tentativi,1);
    assert.deepEqual(m.storico,[{ordine:1,parola:"calice",affinita:r.j.percentuale}]);
    assert.ok(m.secondiRimasti < partita(r.j).secondiRimasti);
    assert.equal(JSON.stringify((await api(altro,"stato")).j).includes("calice"),false);
    assert.equal((await api(io,"mossa",{...dati,parola:"vetro"})).status,409);
    const finale=await api(io,"mossa",{...dati,parola:"bicchiere",invio:"prova-unica-0002"});
    assert.equal(partita(finale.j).storico[1].affinita,100);
  }
});
