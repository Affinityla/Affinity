import { test } from "node:test";
import assert from "node:assert/strict";
import { crea } from "./ambiente.mjs";

const route = "/api/gestione/enigma-modifica-bozza";
const list = "/api/gestione/enigmi?filtro=nuovi";

test("admin web: solo l'admin legge e modifica le bozze; stato e soluzione restano invariati", async () => {
  const a = crea();
  const admin = await a.giocatore("admintest", { admin: true });
  const utente = await a.giocatore("utente");
  const [id] = await a.enigmi(1, { stato: "nuovo" });
  assert.equal((await a.chiama(list)).status, 403);
  assert.equal((await a.chiama(list, { token: utente.token })).status, 403);
  const coda = (await a.chiama(list, { token: admin.token })).j.enigmi;
  const e = coda.find(x => x.id === id);
  const prima = e.indizi;
  const dopo = ["Un indizio di prova aggiornato", ...prima.slice(1)];
  const corpo = { id, prima, dopo, chi: "impostore", stato: "ok", parola: "sbagliata" };
  assert.equal((await a.chiama(route, { corpo })).status, 403);
  assert.equal((await a.chiama(route, { corpo, token: utente.token })).status, 403);
  assert.equal((await a.chiama("/api/enigmi-modifica-bozza", { corpo, token: utente.token })).status, 404);
  assert.equal((await a.chiama(route, { corpo, token: admin.token })).status, 200);
  const aggiornato = (await a.chiama(list, { token: admin.token })).j.enigmi.find(x => x.id === id);
  assert.deepEqual(aggiornato.indizi, dopo);
  assert.equal(aggiornato.parola, e.parola);
  assert.equal(aggiornato.stato, "nuovo");
  assert.equal(aggiornato.modificheAdmin[0].chi, admin.nick);
  assert.equal((await a.chiama(route, { corpo, token: admin.token })).status, 409);
});

test("admin web: non si modificano pubblicati, proposte e indizi non validi", async () => {
  const a = crea();
  const { token } = await a.giocatore("admintest", { admin: true });
  const [ok] = await a.enigmi(1, { stato: "ok" });
  const [nuovo] = await a.enigmi(1, { stato: "nuovo" });
  const prima = ["uno", "due", "tre", "quattro", "cinque"];
  const dopo = ["Un indizio di prova aggiornato", ...prima.slice(1)];
  const cambia = (id, d) => a.chiama(route, { token, corpo: { id, prima, dopo: d } });
  assert.equal((await cambia(ok, dopo)).status, 409);
  assert.equal((await cambia("pr-esempio", dopo)).status, 400);
  assert.equal((await cambia(nuovo, ["<div>markup</div>", ...prima.slice(1)])).status, 400);
  assert.equal((await cambia(nuovo, ["corto", ...prima.slice(1)])).status, 400);
  assert.equal((await cambia(nuovo, prima)).j.invariato, true);
  assert.equal((await cambia("aehtra-9999", dopo)).status, 404);
  assert.equal((await a.chiama(route, { token })).status, 405);
});

test("piano admin: niente azioni su bozze cambiate o già decise", async () => {
  const a = crea();
  const { token } = await a.giocatore("admintest", { admin: true });
  const [approvano, rimando, elimino] = await a.enigmi(3, { stato: "nuovo" });
  const coda = (await a.chiama(list, { token })).j.enigmi;
  const azione = (id, nome, add = {}, giusto = true) => {
    const e = coda.find(x => x.id === id);
    return a.chiama("/api/gestione/" + nome, { token, corpo: {
      id, ...add, atteso: { parola: e.parola, indizi: giusto ? e.indizi : ["Dati cambiati"] },
    } });
  };
  assert.equal((await azione(approvano, "enigma", { stato: "ok" }, false)).status, 409);
  assert.equal((await azione(rimando, "rifai", { motivo: "Il primo indizio contraddice la soluzione." }, false)).status, 409);
  assert.equal((await azione(elimino, "elimina", { motivo: "Duplicato già presente nel catalogo." }, false)).status, 409);
  assert.equal((await azione(approvano, "enigma", { stato: "ok", destinazione: "espansioni" })).status, 200);
  assert.equal((await azione(approvano, "elimina", { motivo: "Duplicato già presente nel catalogo." })).status, 409);
  assert.equal((await azione(rimando, "rifai", { motivo: "Il primo indizio contraddice la soluzione." })).status, 200);
  assert.equal((await azione(elimino, "elimina", { motivo: "Duplicato già presente nel catalogo." })).status, 200);
  assert.deepEqual((await a.chiama(list, { token })).j.enigmi, []);
  const s = a.R.ctx.storage;
  assert.equal((await s.get("qEliminati"))[0].perche.includes("Duplicato già presente nel catalogo"), true);
  assert.equal([...s.mem.values()].some(e => e.id === rimando && e.stato === "revisione" && e.segnalati[0].motivo.includes("contraddice")), true);
});
