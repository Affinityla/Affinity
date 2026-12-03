// Lato Utenti (account): saldo del server, espansioni comprate e tornei online.
// cx = { st, ora, token, uid, nick, rac(percorso, corpo?) }  — rac parla con la Raccolta con la chiave interna.
import { enigmi as catalogo, rispostaEsatta } from "./percorsi.js";
import { percentualeTorneo, taraturaPrivata } from "./affinita.js";
import {QUOTA_QUALIFICAZIONE, POSTI_QUALIFICAZIONE, orariQualificazioni, prenotazione,
  ingressoGratis, rimborsaQualificazione, premiaQualificazione} from "./qualificazioni.js";
import {regolaSerie, riservaSerie, nuovaSerie, chiudiManche} from "./serie_torneo.js";
import {leggiRivali, pianoRivale, portafoglioRivale, esisteRivale} from "./rivali.js";
import * as C from "./config.js";
import { aggiornaPlus, statoPlus } from "./pagamenti.js";
import * as L from "./ledger.js";

const J = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { "content-type": "application/json" } });
const no = (errore, st = 400, extra = {}) => J({ errore, ...extra }, st);
const iso = (t) => new Date(t).toISOString();

// ---------- interruttore delle scritture (feature flag): spento finché la verifica completa non passa
export async function config(st) { return (await st.get("cfg:eco")) || { scritture: false, audit: [] }; }
// Accensione una tantum chiesta da Andrei il 1/12/2026 alle 20:19 («attiva le operazioni con monete»).
// Vale una sola volta: se poi l'admin le spegne dal pannello, restano spente.
export async function attivazioneUnaTantum(st) {
  if (await st.get("cfg:eco:attivazione-20261201")) return;
  const c = await config(st);
  c.scritture = true;
  c.audit = [...(c.audit || []), { t: new Date().toISOString(), chi: "andrei (richiesta in chat)", scritture: true, nota: "accensione una tantum dal codice del server" }].slice(-50);
  await st.put("cfg:eco", c);
  await st.put("cfg:eco:attivazione-20261201", new Date().toISOString());
}
export async function scrittureAttive(st) { return !!(await config(st)).scritture; }
const SPENTE = "Le operazioni con monete non sono ancora attive: le stiamo verificando.";

async function valutaIpotesi(env, enigma, parola) {
  const esatta = giusta(enigma, parola);
  const punteggio = esatta ? 100 : await percentualeTorneo(env, enigma.parola, parola.normalize("NFC").trim().toLowerCase(), {obbligatoria:true});
  return {punteggio, esatta};
}

export async function anteprimaAffinita(env, b) {
  const enigma = catalogo.get(b.id) ?? {parola:b.soluzione, forme:b.forme ?? []};
  if (typeof enigma.parola !== "string" || !enigma.parola.trim() || enigma.parola.length > 64 ||
      !Array.isArray(enigma.forme ?? []) || (enigma.forme?.length ?? 0) > 100 ||
      !Array.isArray(b.ipotesi) || b.ipotesi.length > 200 ||
      b.ipotesi.some(t => typeof t !== "string" || !t.trim() || t.length > 64)) return no("Dati della prova non validi.");
  const risultati = [];
  try {
    for (const parola of b.ipotesi) risultati.push({parola, ...await valutaIpotesi(env, enigma, parola)});
  } catch { return no("Percentuali temporaneamente indisponibili.", 503); }
  return J({risultati});
}

export async function affinitaTentativo(cx,b) {
  const {st,uid,ora,env,token} = cx;
  if (!taraturaPrivata(env)) return J({privata:false});
  const parola = typeof b.parola === "string" ? b.parola.normalize("NFC").trim().toLowerCase() : "";
  if (!parola || parola.length > 64) return no("Tentativo non valido.");
  const sfida = b.sessione ? await C.verifica(token,b.sessione) : null;
  if (b.sessione && (!sfida || sfida.k !== "affinita" || sfida.u !== uid || sfida.exp <= ora || sfida.id !== b.enigma))
    return no("Sessione affinità scaduta.",409);
  const enigma = catalogo.get(String(b.enigma || ""));
  if (!enigma) return no("Enigma non disponibile per l’affinità online.",404);
  const giorno = iso(ora).slice(0,10), chiave = "affinita-quota:"+uid;
  const autorizzato = await st.transaction(async txn=>{
    const v = await txn.get(chiave);
    const n = v?.giorno === giorno ? v.n : 0;
    if (n >= 1000) return false;
    await txn.put(chiave,{giorno,n:n+1});
    return true;
  });
  if (!autorizzato) return no("Hai raggiunto il limite giornaliero di tentativi online.",429);
  const sessione = b.sessione || await C.firma(token,{k:"affinita",u:uid,id:enigma.id,exp:ora+4*3600000});
  try {
    const {punteggio, esatta} = await valutaIpotesi(env, enigma, parola);
    return J({privata:true,sessione,punteggio,esatta});
  } catch {
    return no("Percentuale temporaneamente indisponibile. Riprova.",503);
  }
}

// ================= SALDO E PARTITE =================
export async function economia(cx) {
  const { st, uid } = cx;
  const eco = await L.leggi(st, uid), ant = await L.anteprimaMigrazione(st, uid), cfg = await config(st);
  return J({
    modalita: cfg.scritture ? "scrittura" : "lettura",
    saldo: L.vista(eco),
    anteprima: eco ? null : { monete: ant.monete, xp: ant.xp, rating: ant.rating, ratingVerificato: ant.ratingVerificato },
    confronto: { salvataggioTelefono: { monete: ant.monete, punti: ant.xp }, server: eco ? { monete: eco.monete, xp: eco.xp } : null,
      differenzaMonete: eco ? eco.monete - ant.monete : 0 },
    cronologia: eco ? await L.cronologia(st, uid, 30) : [],
    regole: { versione: C.ECO_VERSIONE, tettoMonetePartiteGiorno: C.TETTO_MONETE_PARTITE_GIORNO },
  });
}
// Partita risolta: il client manda SOLO l'ID stabile e i fatti della partita; importi calcolati qui.
export async function partitaEsito(cx, b) {
  const { st, uid, ora } = cx;
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const pid = String(b.partita || "").replace(/[^\w.:-]/g, "").slice(0, 80), enigma = String(b.enigma || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  const { tentativi: tent, indizi: ind, secondi: sec, extraSvelati: extra = 0 } = b;
  if (pid.length < 6 || !enigma) return no("Partita senza identificativo.");
  if (![tent, ind, sec, extra].every(Number.isSafeInteger) || typeof b.risolta !== "boolean" ||
      tent < 1 || tent > 500 || ind < 1 || ind > 5 || sec < 0 || sec > 86400 || extra < 0) return no("Dati della partita non validi.");
  const risolta = b.risolta && sec >= 3;
  const giorno = new Date(ora).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  return st.transaction(async (txn) => {
    // ripetere la stessa partita restituisce lo stesso esito (idempotenza)
    const gia = await txn.get("lk:partita:" + uid + ":" + pid);
    if (gia) { const eco = await txn.get("eco:" + uid); return J({ ok: true, duplicato: true, saldo: L.vista(eco) }); }
    const tk = "tpg:" + giorno + ":" + uid, t = (await txn.get(tk)) || { monete: 0, partite: 0 };
    // monete e XP una sola volta per enigma (come nell'app): la rivincita non riaccredita
    const giaRisolto = risolta && !!(await txn.get("lk:xp:" + uid + ":" + enigma));
    let monete = risolta && !giaRisolto ? C.moneteDiPartita(tent, ind, extra) : 0;
    if (t.partite >= C.TETTO_PARTITE_GIORNO) monete = 0;
    monete = Math.max(0, Math.min(monete, C.TETTO_MONETE_PARTITE_GIORNO - t.monete));
    let xp = risolta && !giaRisolto ? C.xpDiPartita(tent, ind) : 0;
    const r = await L.muoviTxn(txn, uid, { chiave: "partita:" + uid + ":" + pid, tipo: "partita", monete, xp, rif: enigma }, ora);
    if (risolta && !giaRisolto) await txn.put("lk:xp:" + uid + ":" + enigma, r.voce.n);
    await txn.put(tk, { monete: t.monete + monete, partite: t.partite + 1 });
    return J({ ok: true, duplicato: false, monete, xp, saldo: L.vista(r.eco) });
  });
}

// ================= ESPANSIONI =================
export async function espansioni(cx) {
  const { st, uid } = cx;
  const r = await cx.rac("espansioni-pubblicate");
  const out = [];
  for (const p of r.pacchetti || []) {
    const mia = await st.get("own:" + uid + ":" + p.id);
    if (mia) {
      const c = await cx.rac("espansione-contenuto?id=" + encodeURIComponent(p.id));
      out.push({ ...p, possiede: true, enigmi: c.enigmi || [] });
    } else out.push({ ...p, possiede: false, enigmi: [] });
  }
  // anche i pacchetti comprati e poi ritirati dallo Shop restano giocabili da chi li ha
  for (const [k] of await st.list({ prefix: "own:" + uid + ":" })) {
    const id = k.split(":").pop();
    if (out.some((x) => x.id === id)) continue;
    const s = await cx.rac("espansione?id=" + encodeURIComponent(id));
    if (!s.vista) continue;
    const c = await cx.rac("espansione-contenuto?id=" + encodeURIComponent(id));
    out.push({ ...s.vista, possiede: true, enigmi: c.enigmi || [] });
  }
  return J({ pacchetti: out, saldo: L.vista(await L.leggi(st, uid)) });
}
export async function espansioneAcquista(cx, b) {
  const { st, uid, ora } = cx;
  const id = String(b.id || "").replace(/[^\w-]/g, "").slice(0, 40);
  if (!id) return no("Pacchetto mancante.");
  if (await st.get("own:" + uid + ":" + id)) {
    const c = await cx.rac("espansione-contenuto?id=" + encodeURIComponent(id));
    return J({ ok: true, gia: true, enigmi: c.enigmi || [], saldo: L.vista(await L.leggi(st, uid)) });
  }
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const s = await cx.rac("espansione?id=" + encodeURIComponent(id));
  if (!s.vista) return no("Pacchetto non trovato.", 404);
  if (s.vista.stato !== "pronto") return no("Questo pacchetto non è in vendita.", 409);
  const prezzo = Math.floor(+s.vista.prezzoMonete);
  if (!(prezzo >= C.PREZZO_MIN && prezzo <= C.PREZZO_MAX)) return no("Prezzo non valido.", 409);
  const r = await st.transaction(async (txn) => {
    if (await txn.get("own:" + uid + ":" + id)) return { ok: true, gia: true, eco: await txn.get("eco:" + uid) };
    const m = await L.muoviTxn(txn, uid, { chiave: "acq:" + uid + ":" + id, tipo: "espansione", monete: -prezzo, rif: id, nota: s.vista.titolo }, ora);
    if (!m.ok) return m;
    await txn.put("own:" + uid + ":" + id, { t: iso(ora), prezzo, versione: s.vista.versione, voce: m.voce.n });
    return { ok: true, gia: m.duplicato, eco: m.eco };
  });
  if (!r.ok) return no(r.errore, r.codice === "saldo" ? 402 : 409, { saldo: r.saldo, serve: r.serve });
  const c = await cx.rac("espansione-contenuto?id=" + encodeURIComponent(id));
  return J({ ok: true, gia: !!r.gia, pacchetto: { ...s.vista, possiede: true, enigmi: c.enigmi || [] }, enigmi: c.enigmi || [], saldo: L.vista(r.eco) });
}

// ================= TORNEI =================
const TK = (id) => "tr:" + id;
async function attivi(st) { return (await st.get("trAttivi")) || []; }
async function segnaAttivo(txn, id, si) {
  const a = (await txn.get("trAttivi")) || [];
  const n = si ? [...new Set([...a, id])] : a.filter((x) => x !== id);
  await txn.put("trAttivi", n);
}
function condizioniIscrizione(t) {
  const lordo = t.escrow || 0;
  const netto = C.montepremiDa(lordo);
  return {
    rivaliAmmessi:!!t.rivaliAmmessi, incassato: lordo, montepremiAttuale: netto, commissioneAttuale: lordo - netto,
    commissionePercentuale: C.COMMISSIONE_PERCENTUALE, minimo: C.MINIMO_PARTENZA[t.formato],
    premiAttuali: C.premiEffettivi(t.formato, t.capienza, t.iscritti.length, netto),
    iscrizioniFino: t.iscrizioniFino, posti: t.iscritti.length, capienza: t.capienza,
    costoCreazione: t.costo, montepremiMassimo: t.montepremiMassimo, premi: t.premiPrevisti,
  };
}
function vistaTorneo(t, uid, ora) {
  const io = t.iscritti.find((x) => x.id === uid);
  const base = { id: t.id, rivaliAmmessi:!!t.rivaliAmmessi, ...(t.mondiale ? {mondiale:true} : {}), ...(t.qualificazione ? {qualificazione:true, fascia:t.fascia} : {}), ...(t.finaleCircuito ? {finaleCircuito: true} : {}), formato: t.formato, visibilita: t.visibilita, capienza: t.capienza, posti: t.iscritti.length, stato: t.stato,
    quota: t.quota, costoCreazione: t.costo, montepremi: t.risultato?.montepremi ?? (t.visibilita === "pubblico" ? C.montepremiDa(t.escrow) : 0), montepremiMassimo: t.montepremiMassimo,
    premiati: t.premiPrevisti.length, premi: t.premiPrevisti, creatore: t.creatoreNick, creato: t.creato, iscrizioniFino: t.iscrizioniFino,
    iscritto: !!io, creatoreIo: t.creatore === uid, ...(t.visibilita === "party" && (io || t.creatore === uid) ? { codice: t.codice } : {}),
    ...(t.annullato ? { annullato: t.annullato } : {}), versione: t.versioneRegole };
  if (t.stato === "iscrizioni") {
    if (!t.mondiale && !t.qualificazione && !t.finaleCircuito) Object.assign(base, condizioniIscrizione(t));
    return base;
  }
  base.iniziato = t.iniziato;
  base.rivali = t.iscritti.filter(g=>g.rivale).map(g=>g.nick);
  base.iscrittiNick = t.iscritti.map((x) => x.nick);
  if (t.formato === "punteggio") {
    base.enigmiTotali = t.enigmi.length; base.fine = t.fine;
    if (io) base.mio = vistaGiocatorePunteggio(t, uid, ora);
  } else if (t.tabellone) base.tabellone = vistaTabellone(t, uid, ora);
  if (t.risultato) base.risultato = t.risultato;
  return base;
}

// --- preventivi firmati
// Il primo classificato del weekend riceve un ticket. La data di sabato
// identifica il premio anche se il primo accesso avviene settimane dopo.
async function ticketWeekend(st, uid, ora) {
  const oggi = new Intl.DateTimeFormat("sv-SE", {timeZone: "Europe/Rome"}).format(new Date(ora));
  for (const [chiave] of await st.list({prefix: "ticket-pendente:"})) {
    const sabato = chiave.slice("ticket-pendente:".length);
    const lunedi = new Date(Date.parse(sabato + "T12:00:00Z") + 2 * 86400000).toISOString().slice(0, 10);
    if (oggi < lunedi) continue;
    await st.transaction(async txn => {
      if (!await txn.get(chiave)) return;
      const tn = await txn.get("tn:" + sabato);
      const podio = Object.entries(tn?.membri || {}).filter(([, m]) => m.p > 0)
        .sort((a, b) => b[1].p - a[1].p || b[1].fatti.length - a[1].fatti.length);
      if (podio.length && (await esisteRivale(txn,podio[0][0]) || await txn.get("u:" + podio[0][0]))) {
        const k = "ticket-weekend:" + podio[0][0];
        const settimane = await txn.get(k) || [];
        if (!settimane.includes(sabato)) await txn.put(k, [...settimane, sabato]);
      }
      await txn.delete(chiave);
    });
  }
  return (await st.get("ticket-weekend:" + uid) || []).length;
}

// Le iscrizioni aprono al quarto qualificato. Il sabato scelto resta stabile durante i rientri.
async function calendarioFinale(st, ora) {
  return st.transaction(async txn => {
    const saldi = await txn.list({prefix:"ticket-weekend:"});
    const qualificati = new Set([...saldi].filter(([,v]) => v.length >= 4).map(([k]) => k.slice("ticket-weekend:".length)));
    let f = await txn.get("circuito:prossima");
    if (!f) {
      // Conserva una finale della versione 601 con prenotazioni ancora valide.
      for (const id of await attivi(txn)) if (id.startsWith("finale")) {
        const t = await txn.get(TK(id));
        if (t?.finaleCircuito && t.stato === "iscrizioni") { f = {id, inizio:t.iscrizioniFino}; break; }
      }
    }
    if (f && Date.parse(f.inizio) > ora) {
      const t = await txn.get(TK(f.id));
      if (!t || t.stato === "iscrizioni") {
        for (const g of t?.iscritti || []) qualificati.add(g.id);
        return {...f, qualificati: qualificati.size};
      }
    }
    if (qualificati.size < 4) return {qualificati: qualificati.size};
    const sabato = new Date(ora + 48*3600000);
    sabato.setUTCHours(18,0,0,0);
    sabato.setUTCDate(sabato.getUTCDate() + (6 - sabato.getUTCDay() + 7) % 7);
    if (+sabato < ora + 48*3600000) sabato.setUTCDate(sabato.getUTCDate()+7);
    let id = "finale" + iso(sabato).slice(0,10).replaceAll("-","");
    // Una finale annullata dall'admin conserva il suo storico.
    while (await txn.get(TK(id))) { sabato.setUTCDate(sabato.getUTCDate()+7); id = "finale" + iso(sabato).slice(0,10).replaceAll("-",""); }
    f = {id, inizio:iso(sabato)};
    await txn.put("circuito:prossima", f);
    return {...f, qualificati:qualificati.size};
  });
}

function calendarioMondiale(ora) {
  const d = new Date(ora);
  function ultimaData(anno) {
    const ultimo = new Date(Date.UTC(anno,11,31,18));
    ultimo.setUTCDate(31 - (ultimo.getUTCDay()+1)%7);
    return ultimo;
  }
  let inizio = ultimaData(d.getUTCFullYear());
  if (+inizio <= ora) inizio = ultimaData(d.getUTCFullYear()+1);
  return {id: "mondiale"+inizio.getUTCFullYear(), inizio:iso(inizio)};
}

export async function collezioneMondiale(cx) {
  const p = await cx.st.get("podio-circuito:"+cx.uid) || {};
  const biglietti = [];
  for (const id of p.mondiali || []) {
    const t = await cx.st.get(TK(id));
    const podio = t?.risultato?.classifica?.slice(0,3) || [];
    biglietti.push({id, nome:podio[0]?.nick || cx.nick, data:t?.risultato?.quando || null, podio,
      usatoPer:p.utilizzati?.[id] || null});
  }
  return J({biglietti});
}

async function restituisciTicket(txn, g) {
  if (g.passMondiale) {
    const k = "podio-circuito:"+g.id, p = await txn.get(k);
    if (p?.utilizzati) { delete p.utilizzati[g.passMondiale]; await txn.put(k,p); }
    return;
  }
  if (!g.ticket?.length) return;
  const k = "ticket-weekend:" + g.id;
  await txn.put(k, [...new Set([...(await txn.get(k) || []), ...g.ticket])]);
}

export async function finaleIscriviti(cx, b) {
  const {st, uid, ora} = cx;
  await avanzaTutti(cx);
  await ticketWeekend(st, uid, ora);
  const mondiale = String(b.id || "").startsWith("mondiale");
  const f = mondiale ? calendarioMondiale(ora) : await calendarioFinale(st, ora);
  if (!f.id || b.id !== f.id) return no("Le iscrizioni per questa finale sono chiuse.", 409);
  const k = "ticket-weekend:" + uid;
  const corrente = await st.get(TK(f.id));
  if (corrente?.iscritti.some(g => g.id === uid)) return J({iscritto: true});
  const passLibero = p => p?.mondiali?.find(id => !p.utilizzati?.[id]);
  if (mondiale && !passLibero(await st.get("podio-circuito:"+uid))) return no("Serve un ticket mondiale disponibile.",409);
  if (!mondiale && (await st.get(k) || []).length < 4) return no("Servono quattro ticket del weekend.", 409);
  const n = mondiale ? riservaSerie(8,true) : C.ENIGMI_PUNTEGGIO;
  const riserva = corrente ? null : await cx.rac("torneo-enigmi?pubblico=1&n=" + n + "&min=" + n + "&finale=" + f.id);
  if (!corrente && riserva?.enigmi?.length !== n) return no("La finale attende gli enigmi riservati. I tuoi ticket sono al sicuro.", 503);
  const esito = await st.transaction(async txn => {
    const t = await txn.get(TK(f.id)) || {
      id: f.id, rivaliAmmessi:true, finaleCircuito: !mondiale, mondiale, serieAttive: mondiale, formato: mondiale ? "eliminazione" : "punteggio", visibilita: "pubblico", capienza: mondiale ? 8 : 32, costo: 0, quota: 0,
      premiPrevisti: [], montepremiMassimo: 0, escrow: 0, creatore: "sistema", creatoreNick: "Allusive",
      creato: iso(ora), iscrizioniFino: f.inizio, stato: "iscrizioni", iscritti: [], eventi: [],
      enigmiRiserva: riserva.enigmi, enigmi: [], versioneRegole: C.ECO_VERSIONE
    };
    if (t.iscritti.some(g => g.id === uid)) return null;
    if (t.stato !== "iscrizioni" || t.iscritti.length >= t.capienza || ora >= Date.parse(f.inizio)) return "Iscrizioni chiuse.";
    const g = {id: uid, nick: cx.nick, ordine:t.iscritti.length+1, t:iso(ora)};
    if (mondiale) {
      const pk = "podio-circuito:"+uid, p = await txn.get(pk);
      g.passMondiale = passLibero(p);
      if (!g.passMondiale) return "Serve un ticket mondiale disponibile.";
      p.utilizzati = {...p.utilizzati, [g.passMondiale]:f.id};
      await txn.put(pk,p);
    } else {
      const ticket = await txn.get(k) || [];
      if (ticket.length < 4) return "Servono quattro ticket del weekend.";
      g.ticket = ticket.slice(0,4);
      await txn.put(k,ticket.slice(4));
    }
    t.iscritti.push(g);
    await txn.put(TK(f.id), t);
    await txn.put("trm:" + uid + ":" + f.id, 1);
    await segnaAttivo(txn, f.id, true);
    return null;
  });
  if (esito) return no(esito, 409);
  await programmaSveglia(cx);
  return J({iscritto: true});
}

export async function qualificazioneIscriviti(cx,b) {
  const {st,uid,ora} = cx;
  await avanzaTutti(cx);
  const evento = orariQualificazioni(ora).find(x=>x.fascia===b.fascia);
  if (!evento) return no("Questa fascia è chiusa.",409);
  const chiave = prenotazione(evento.settimana,uid);
  const precedente = await st.get(chiave);
  const prenotata = precedente ? await st.get(TK(precedente)) : null;
  if (prenotata && prenotata.stato !== "iscrizioni") return no("Hai già partecipato questa settimana.",409);
  for (let numero=1;;numero++) {
    const id = evento.fascia + "t" + numero;
    const aperto = await st.get(TK(id));
    if (aperto?.iscritti.some(g=>g.id===uid)) return J({ok:true,id});
    if (aperto && (aperto.stato !== "iscrizioni" || aperto.iscritti.length >= POSTI_QUALIFICAZIONE)) continue;
    const quotaPrevista = await st.get(ingressoGratis(uid)) ? 0 : QUOTA_QUALIFICAZIONE;
    if (!await st.get(chiave) && b.quota !== quotaPrevista) return no("La quota è cambiata. Aggiorna le fasce e riprova.",409);
    const riserva = aperto ? null : await cx.rac("torneo-enigmi?pubblico=1&n=5&min=5&finale="+id);
    if (!aperto && riserva.enigmi?.length !== C.ENIGMI_PUNTEGGIO) return no("Questa fascia attende gli enigmi riservati.",503);
    const movimento = crypto.randomUUID();
    const esito = await st.transaction(async txn=>{
      const t = await txn.get(TK(id)) || {
        id, rivaliAmmessi:true, qualificazione:evento.settimana, fascia:evento.fascia, formato:"punteggio", visibilita:"pubblico",
        capienza:POSTI_QUALIFICAZIONE, costo:0, quota:0, premiPrevisti:[], montepremiMassimo:0, escrow:0,
        creatore:"sistema", creatoreNick:"Allusive", creato:iso(ora), iscrizioniFino:evento.inizio, stato:"iscrizioni",
        iscritti:[], eventi:[], enigmiRiserva:riserva?.enigmi, enigmi:[], versioneRegole:C.ECO_VERSIONE
      };
      const precedente = await txn.get(chiave);
      if (precedente === id) return {ok:true};
      const prima = precedente ? await txn.get(TK(precedente)) : null;
      if (prima && prima.stato !== "iscrizioni") return {errore:"Hai già partecipato questa settimana."};
      if (t.stato !== "iscrizioni" || t.iscritti.length >= t.capienza) return {prossimo:true};
      let giocatore = prima?.iscritti.find(g=>g.id===uid);
      if (giocatore) {
        prima.iscritti = prima.iscritti.filter(g=>g.id!==uid);
        await txn.put(TK(prima.id),prima);
        await txn.delete("trm:"+uid+":"+prima.id);
      } else {
        const gratis = !!await txn.get(ingressoGratis(uid));
        const quota = gratis ? 0 : QUOTA_QUALIFICAZIONE;
        if (b.quota !== quota) return {errore:"La quota è cambiata. Aggiorna le fasce e riprova."};
        if (quota && !await scrittureAttive(txn)) return {errore:SPENTE};
        if (quota) {
          const addebito = await L.muoviTxn(txn,uid,{chiave:"q-iscrizione:"+movimento,
            tipo:"torneo-iscrizione",monete:-quota,rif:id},ora);
          if (!addebito.ok) return addebito;
        } else await txn.delete(ingressoGratis(uid));
        giocatore = {id:uid,nick:cx.nick,quotaPagata:quota,gratis,movimento};
      }
      t.iscritti.push({...giocatore,ordine:Math.max(0,...t.iscritti.map(g=>g.ordine))+1,t:iso(ora)});
      await txn.put(TK(id),t);
      await txn.put(chiave,id);
      await txn.put("trm:"+uid+":"+id,1);
      await segnaAttivo(txn,id,true);
      return {ok:true};
    });
    if (esito.prossimo) continue;
    if (!esito.ok) return no(esito.errore,esito.codice==="saldo"?402:409);
    await programmaSveglia(cx);
    return J({ok:true,id,saldo:L.vista(await L.leggi(st,uid))});
  }
}

export async function tornei(cx) {
  const { st, uid, ora } = cx;
  await avanzaTutti(cx);
  const out = [];
  for (const id of await attivi(st)) {
    const t = await st.get(TK(id)); if (!t) continue;
    const mio = t.creatore === uid || t.iscritti.some((x) => x.id === uid);
    if (t.visibilita === "party" && !mio) continue;
    out.push(vistaTorneo(t, uid, ora));
  }
  for (const [k] of await st.list({ prefix: "trm:" + uid + ":", reverse: true, limit: 20 })) {
    const id = k.split(":").pop(); if (out.some((x) => x.id === id)) continue;
    const t = await st.get(TK(id)); if (t) out.push(vistaTorneo(t, uid, ora));
  }
  // costo per visibilità → formato → capienza (come lo legge l'app)
  const regole = {};
  for (const v of C.VISIBILITA) { regole[v] = {}; for (const f of C.FORMATI) { regole[v][f] = {}; for (const c of C.CAPIENZE[v][f]) regole[v][f][c] = C.COSTO_CREAZIONE[v][f][c]; } }
  const capienze = [...new Set([...C.CAPIENZE.pubblico.punteggio, ...C.CAPIENZE.pubblico.eliminazione])].sort((a, b) => a - b);
  // dirette: tornei pubblici in corso (solo nomi dei giocatori e formato; nessuna parola né indizio)
  const partite_live = [];
  for (const id of await attivi(st)) {
    const t = await st.get(TK(id));
    if (!t || t.stato !== "in_corso" || t.visibilita !== "pubblico") continue;
    partite_live.push({ id: t.id, giocatori: t.iscritti.slice(0, 6).map((x) => "@" + x.nick),
      formato: (t.formato === "eliminazione" ? "Eliminazione" : "Punteggio") + " · " + t.iscritti.length + " giocatori" });
  }
  const ticket = await ticketWeekend(st, uid, ora);
  const f = await calendarioFinale(st, ora), prenotata = out.find(t => t.id === f.id);
  const finale = {...f, iscritto: !!prenotata?.iscritto, aperta: !!f.id && (!prenotata || prenotata.stato === "iscrizioni" && prenotata.posti < prenotata.capienza)};
  const orari = orariQualificazioni(ora);
  const scelta = orari[0] ? await st.get(prenotazione(orari[0].settimana,uid)) : null;
  const qualifica = {quota: await st.get(ingressoGratis(uid)) ? 0 : QUOTA_QUALIFICAZIONE, scelta,
    fasce:orari.map(f=>({...f, tabelloni:out.filter(t=>t.fascia===f.fascia && t.stato==="iscrizioni")}))};
  const premio = await st.get("podio-circuito:" + uid);
  const m = calendarioMondiale(ora), tab = out.find(t=>t.id===m.id);
  const mondiale = {...m, iscritto:!!tab?.iscritto, disponibile:!!premio?.mondiali?.some(id=>!premio.utilizzati?.[id]),
    aperta: !tab || tab.stato === "iscrizioni" && tab.posti < tab.capienza};
  return J({ regole, capienze, capienzePer: C.CAPIENZE, dettaglio: C.regolePubbliche(), versione: C.ECO_VERSIONE, tornei: out, scritture: await scrittureAttive(st),
    regoleGioco: REGOLE_PUBBLICHE, circuito_annuale: { ticket_settimanali: ticket, finale, mondiale, premio, qualifica }, partite_live });
}
export const REGOLE_PUBBLICHE = [
  "Gli enigmi li sceglie il server; nessuno vede la soluzione prima di aver finito il proprio enigma.",
  `Ogni enigma ha ${C.SECONDI_ENIGMA} secondi dal momento in cui lo apri; il tempo non si ferma se esci dall'app.`,
  "Riconnessione: rientrando ritrovi l'enigma dove l'avevi lasciato, con il tempo che resta.",
  "Abbandono: chi esce dal torneo resta in classifica con i punti già fatti e non riprende la quota.",
  "Punteggio: vince chi fa più punti; a parità chi ha risolto più enigmi, poi chi ha impiegato meno tempo; se resta tutto uguale è pari merito e i premi di quelle posizioni si dividono (il resto della divisione va a chi si è iscritto prima).",
  "Nei nuovi tabelloni si gioca al meglio di 3, in semifinale e finale di 5. Nel Mondiale si gioca al meglio di 5, in semifinale di 7 e in finale di 10. A parità nella serie si confrontano indizi, tentativi e tempo totali, poi ordine di iscrizione.",
  `Tabelloni precedenti: in ogni sfida vince chi risolve con meno indizi, poi meno tentativi, poi meno tempo; se resta pari si gioca uno spareggio (massimo ${C.SPAREGGI_MAX}), poi passa chi si è iscritto prima. Chi non apre l'enigma entro il tempo perde la sfida.`,
  `Iscrizioni aperte ${C.ISCRIZIONI_ORE} ore: il torneo parte appena è pieno; alla scadenza parte con almeno ${C.MINIMO_PARTENZA.punteggio} iscritti, altrimenti è annullato e tutti sono rimborsati (anche il costo di creazione).`,
  "Il creatore può annullare finché nessuno si è iscritto (gli torna il costo di creazione). Dopo, solo l'admin può annullare: tutte le quote e il costo tornano indietro.",
  "Nei tornei pubblici abilitati i posti necessari alla partenza possono essere occupati da rivali simulati. Pagano la quota, consumano i ticket e possono vincere i premi.",
  "Il Party con amici non ha quota né montepremi e non cambia il rating.",
];
export async function torneoPreventivo(cx, b) {
  const { uid, ora, token } = cx;
  const p = C.preventivoTorneo(String(b.visibilita || ""), String(b.formato || ""), Math.floor(+b.capienza || 0), b.ingressoLibero === true);
  if (!p) return no("Formato, visibilità o numero di posti non consentiti.");
  const nonce = await C.firma(token, { k: "crea", u: uid, p: { v: p.visibilita, f: p.formato, c: p.capienza, libero: b.ingressoLibero === true }, costo: p.costo, quota: p.quota, mp: p.montepremi, ver: C.ECO_VERSIONE, exp: ora + C.NONCE_SCADENZA_MS, n: crypto.randomUUID() });
  return J({ ...p, nonce, scade: iso(ora + C.NONCE_SCADENZA_MS) });
}
async function leggiNonce(cx, nonce, tipo) {
  const c = await C.verifica(cx.token, nonce);
  if (!c || c.k !== tipo || c.u !== cx.uid) return { errore: "Preventivo non valido: richiedine uno nuovo.", status: 400 };
  if (c.ver !== C.ECO_VERSIONE) return { errore: "Le regole sono cambiate: richiedi un nuovo preventivo.", status: 409 };
  return { c };
}
function codiceParty() {
  const A = "ABCDEFGHJKMNPQRSTUVWXYZ23456789", r = crypto.getRandomValues(new Uint8Array(6));
  return [...r].map((x) => A[x % A.length]).join("");
}
export async function torneoCrea(cx, b) {
  const { st, uid, ora } = cx;
  const nonce = String(b.preventivo || b.nonce || "");
  const { c, errore, status } = await leggiNonce(cx, nonce, "crea");
  if (errore) return no(errore, status);
  const nk = "nz:" + c.n;
  // stesso preventivo inviato due volte: restituisce il torneo già creato
  const usato = await st.get(nk);
  if (usato) { const t = await st.get(TK(usato)); return J({ ok: true, gia: true, torneo: t ? vistaTorneo(t, uid, ora) : null }); }
  if (c.exp < ora) return no("Preventivo scaduto: richiedine uno nuovo.", 409);
  const p = C.preventivoTorneo(c.p.v, c.p.f, c.p.c, c.p.libero === true); // ricalcolo
  if (!p || p.costo !== c.costo || p.quota !== c.quota || p.montepremi !== c.mp) return no("I costi sono cambiati: richiedi un nuovo preventivo.", 409);
  if (p.costo > 0 && !(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  // enigmi scelti dal server (tenuti nascosti nel torneo); fuori dalla transazione perché stanno nella Raccolta
  const quanti = p.formato === "punteggio" ? C.ENIGMI_PUNTEGGIO
    : p.visibilita === "party" ? (p.capienza === 8 ? 13 : 10) : riservaSerie(p.capienza, false);
  // tornei pubblici (monete in palio): enigmi che i telefoni non hanno; Party: enigmi approvati del gioco
  const e = await cx.rac("torneo-enigmi?n=" + quanti + "&min=" + quanti + (p.visibilita === "pubblico" ? "&pubblico=1" : ""));
  if (!e.enigmi || e.enigmi.length < quanti) return no(p.visibilita === "pubblico" ? "Ora non ci sono abbastanza enigmi riservati ai tornei: riprova più tardi." : "Non ci sono abbastanza enigmi approvati per un torneo ora.", 503);
  const r = await st.transaction(async (txn) => {
    const ancora = await txn.get(nk);
    if (ancora) return { gia: true, id: ancora };
    const id = "t" + ora.toString(36) + crypto.getRandomValues(new Uint8Array(3)).reduce((s, x) => s + x.toString(16).padStart(2, "0"), "");
    if (p.costo > 0) {
      const m = await L.muoviTxn(txn, uid, { chiave: "tc:" + uid + ":" + id, tipo: "torneo-creazione", monete: -p.costo, rif: id }, ora);
      if (!m.ok) return m;
    }
    const t = { id, rivaliAmmessi:p.visibilita==="pubblico", serieAttive: p.formato === "eliminazione", formato: p.formato, visibilita: p.visibilita, capienza: p.capienza, costo: p.costo, quota: p.quota, premiPrevisti: p.premi, montepremiMassimo: p.montepremi,
      creatore: uid, creatoreNick: cx.nick, creato: iso(ora), iscrizioniFino: iso(ora + C.ISCRIZIONI_ORE * 3600000), stato: "iscrizioni", iscritti: [], escrow: 0,
      enigmiRiserva: e.enigmi, enigmi: [], versioneRegole: C.ECO_VERSIONE, eventi: [{ t: iso(ora), cosa: "creato da @" + cx.nick }] };
    if (p.visibilita === "party") { t.codice = codiceParty(); t.iscritti.push({ id: uid, nick: cx.nick, ordine: 1, t: iso(ora) }); await txn.put("trc:" + t.codice, id); }
    await txn.put(TK(id), t); await txn.put(nk, id); await segnaAttivo(txn, id, true);
    await txn.put("trm:" + uid + ":" + id, 1);
    return { ok: true, id };
  });
  if (r.ok === false) return no(r.errore, r.codice === "saldo" ? 402 : 409, { saldo: r.saldo, serve: r.serve });
  await programmaSveglia(cx);
  const t = await st.get(TK(r.id));
  return J({ ok: true, gia: !!r.gia, torneo: vistaTorneo(t, uid, ora), saldo: L.vista(await L.leggi(st, uid)) });
}
async function trovaTorneo(st, b) {
  if (b.codice) { const id = await st.get("trc:" + String(b.codice).toUpperCase().replace(/[^A-Z0-9]/g, "")); return id ? st.get(TK(id)) : null; }
  return st.get(TK(String(b.id || "").replace(/[^\w]/g, "").slice(0, 40)));
}
export async function torneoPreventivoIscrizione(cx, b) {
  const { st, uid, ora } = cx;
  await avanzaTutti(cx);
  const t = await trovaTorneo(st, b);
  if (!t) return no("Torneo non trovato.", 404);
  if (t.finaleCircuito || t.mondiale || t.qualificazione) return no("Per questo torneo serve l’ingresso con ticket.", 409);
  if (t.stato !== "iscrizioni") return no("Le iscrizioni sono chiuse.", 409);
  if (t.iscritti.some((x) => x.id === uid)) return no("Sei già iscritto.", 409);
  if (t.iscritti.length >= t.capienza) return no("Il torneo è pieno.", 409);
  if (t.visibilita === "party" && String(b.codice || "").toUpperCase() !== t.codice) return no("Per un Party serve il codice dell'amico che l'ha creato.", 403);
  const nonce = await C.firma(cx.token, { k: "iscr", u: uid, t: t.id, quota: t.quota, ver: C.ECO_VERSIONE, exp: ora + C.NONCE_SCADENZA_MS, n: crypto.randomUUID() });
  return J({ id: t.id, quota: t.quota, ...condizioniIscrizione(t),
    nonce, scade: iso(ora + C.NONCE_SCADENZA_MS) });
}
export async function torneoUnisciti(cx, b) {
  const { st, uid, ora } = cx;
  const { c, errore, status } = await leggiNonce(cx, String(b.preventivo || b.nonce || ""), "iscr");
  if (errore) return no(errore, status);
  if (b.id && String(b.id) !== c.t) return no("Il preventivo è di un altro torneo.", 400);
  await avanzaTutti(cx);
  const r = await st.transaction(async (txn) => {
    const t = await txn.get(TK(c.t));
    if (!t) return { errore: "Torneo non trovato.", status: 404 };
    if (t.iscritti.some((x) => x.id === uid)) return { ok: true, gia: true };
    if (t.finaleCircuito || t.mondiale || t.qualificazione) return {errore: "Per questo torneo serve l’ingresso con ticket.", status: 409};
    if (c.exp < ora) return { errore: "Preventivo scaduto: richiedine uno nuovo.", status: 409 };
    if (t.stato !== "iscrizioni") return { errore: "Le iscrizioni sono chiuse.", status: 409 };
    if (t.iscritti.length >= t.capienza) return { errore: "Il torneo è pieno.", status: 409 };
    if (t.quota !== c.quota) return { errore: "La quota è cambiata: richiedi un nuovo preventivo.", status: 409 };
    if (t.quota > 0) {
      if (!(await scrittureAttive(txn))) return { errore: SPENTE, status: 503 };
    }
    // ogni iscrizione ha il suo numero: chi esce prima dell'inizio e rientra paga di nuovo (e il rimborso precedente resta unico)
    t.ingressi = t.ingressi || {};
    const volta = (t.ingressi[uid] || 0) + 1;
    if (t.quota > 0) {
      const m = await L.muoviTxn(txn, uid, { chiave: "tq:" + uid + ":" + t.id + ":" + volta, tipo: "torneo-iscrizione", monete: -t.quota, rif: t.id }, ora);
      if (!m.ok) return m;
      if (!m.duplicato) t.escrow += t.quota;
    }
    t.ingressi[uid] = volta;
    t.iscritti.push({ id: uid, nick: cx.nick, ordine: t.iscritti.length + 1, t: iso(ora), volta });
    t.eventi.push({ t: iso(ora), cosa: "@" + cx.nick + " si iscrive" });
    await txn.put(TK(t.id), t); await txn.put("trm:" + uid + ":" + t.id, 1);
    return { ok: true, pieno: t.iscritti.length >= t.capienza };
  });
  if (r.ok === false || r.errore) return no(r.errore, r.codice === "saldo" ? 402 : r.status || 409, { saldo: r.saldo, serve: r.serve });
  if (r.pieno) await avanza(cx, c.t);
  const t = await st.get(TK(c.t));
  return J({ ok: true, gia: !!r.gia, torneo: vistaTorneo(t, uid, ora), saldo: L.vista(await L.leggi(st, uid)) });
}

// --- avvio, annullamento, rimborsi, premi
async function rimborsaTutti(txn, t, ora, motivo, rimborsaCreazione) {
  if (t.qualificazione) for (const g of t.iscritti) await rimborsaQualificazione(txn,t,g,ora);
  if (t.finaleCircuito || t.mondiale) for (const g of t.iscritti) await restituisciTicket(txn, g);
  for (const g of t.iscritti) if (t.quota > 0)
    await L.muoviTxn(txn, g.id, { chiave: "rq:" + g.id + ":" + t.id + ":" + (g.volta || 1), tipo: "torneo-rimborso", monete: t.quota, rif: t.id, nota: motivo }, ora);
  if (rimborsaCreazione && t.costo > 0)
    await L.muoviTxn(txn, t.creatore, { chiave: "rc:" + t.creatore + ":" + t.id, tipo: "torneo-rimborso-creazione", monete: t.costo, rif: t.id, nota: motivo }, ora);
  t.escrow = 0;
}
export async function annullaTorneo(cx, id, chi, motivo, daAdmin) {
  const { st, ora } = cx;
  const r = await st.transaction(async (txn) => {
    const t = await txn.get(TK(id));
    if (!t) return { errore: "Torneo non trovato.", status: 404 };
    if (t.stato === "annullato") return { ok: true, gia: true };
    if (t.stato === "concluso") return { errore: "Il torneo è già concluso.", status: 409 };
    if (!daAdmin) {
      if (t.creatore !== chi) return { errore: "Solo chi l'ha creato può annullarlo.", status: 403 };
      const altri = t.iscritti.filter((x) => x.id !== chi).length;
      if (t.stato !== "iscrizioni" || altri > 0) return { errore: "Ci sono già iscritti: può annullarlo solo l'admin.", status: 409 };
    }
    await rimborsaTutti(txn, t, ora, motivo, true);
    t.stato = "annullato"; t.annullato = { quando: iso(ora), motivo: String(motivo || "").slice(0, 200), da: daAdmin ? "admin" : "creatore" };
    t.eventi.push({ t: iso(ora), cosa: "annullato: " + t.annullato.motivo });
    await txn.put(TK(id), t); await segnaAttivo(txn, id, false);
    return { ok: true };
  });
  return r;
}
function prendiEnigma(t) { const e = t.enigmiRiserva.shift(); if (e) t.enigmi.push(e); return e; }
function mescola(a) { const v = [...a]; for (let i = v.length - 1; i > 0; i--) { const j = crypto.getRandomValues(new Uint32Array(1))[0] % (i + 1); [v[i], v[j]] = [v[j], v[i]]; } return v; }

// Dopo la scadenza completiamo solo i posti necessari alla partenza.
async function completaIscrizioni(tx, t, ora) {
  const minimo = Math.min(t.capienza, C.MINIMO_PARTENZA[t.formato]);
  if (t.iscritti.length >= minimo) return;
  const disponibili = mescola(await leggiRivali(tx));
  const scritture = await scrittureAttive(tx);
  for (const p of disponibili) {
    if (t.iscritti.length >= minimo) break;
    const id = 'bot:'+p.id;
    if (t.iscritti.some(g=>g.id===id)) continue;
    const g = {id, nick:p.nick, rivale:p.id, ordine:1+Math.max(0,...t.iscritti.map(g=>g.ordine)), t:iso(ora)};
    if (t.mondiale) {
      const k='podio-circuito:'+id, podio=await tx.get(k);
      g.passMondiale=podio?.mondiali?.find(pass=>!podio.utilizzati?.[pass]);
      if (!g.passMondiale) continue;
      podio.utilizzati={...podio.utilizzati,[g.passMondiale]:t.id};
      await tx.put(k,podio);
    } else if (t.finaleCircuito) {
      const k='ticket-weekend:'+id, saldo=await tx.get(k) || [];
      if (saldo.length<4) continue;
      g.ticket=saldo.slice(0,4);
      await tx.put(k,saldo.slice(4));
    } else {
      if (t.qualificazione && await tx.get(prenotazione(t.qualificazione,id))) continue;
      const gratis=t.qualificazione && !!await tx.get(ingressoGratis(id));
      const quota=t.qualificazione ? (gratis?0:QUOTA_QUALIFICAZIONE) : t.quota;
      if (quota) {
        if (!scritture) continue;
        const saldo=await portafoglioRivale(tx,id,ora);
        if (saldo.monete<quota) continue;
        const esito=await L.muoviTxn(tx,id,{chiave:'tq:'+id+':'+t.id+':1',tipo:'torneo-iscrizione',monete:-quota,rif:t.id},ora);
        if (!esito.ok) continue;
        if (!t.qualificazione && !esito.duplicato) t.escrow+=quota;
      }
      if (t.qualificazione) {
        Object.assign(g,{quotaPagata:quota,gratis, movimento:t.id+':'+id});
        if (gratis) await tx.delete(ingressoGratis(id));
        await tx.put(prenotazione(t.qualificazione,id),t.id);
      }
    }
    t.iscritti.push(g);
    (t.profiliRivali ||= {})[id]=p;
  }
}

// Le mosse seguono l'orologio della manche, anche se la sveglia arriva in ritardo.
// Ogni tentativo attraversa lo stesso giudice usato per le mosse dei giocatori.
async function giocaRivaliTorneo(tx,t,ora) {
  if (!t.profiliRivali || t.stato!=='in_corso') return;
  for (const [id,profilo] of Object.entries(t.profiliRivali)) {
    const punteggio=t.formato==='punteggio';
    const sfida=punteggio ? null : t.tabellone.sfide.at(-1).find(s=>!s.bye && !s.vincitore && (s.a===id || s.b===id));
    if (!punteggio && (!sfida || ora<sfida.inizio || sfida.enigma<0)) continue;
    const inizio=punteggio ? Date.parse(t.iniziato) : sfida.inizio;
    let apre=inizio;
    const prima=punteggio ? 0 : sfida.enigma;
    const fine=punteggio ? t.enigmi.length : prima+1;
    for (let i=prima;i<fine && apre<=ora;i++) {
      const muovi=(azione,quando,parola) => punteggio
        ? mossaPunteggio(t,id,{indice:i,azione,parola},quando)
        : mossaEliminazione(t,id,{mano:i,azione,parola},quando);
      if (sfida?.serie) sfida.serie.presenti={...sfida.serie.presenti,[id]:true};
      let x=punteggio ? t.giocatori[id].enigmi[i] : sfida.g[id];
      if (!x) {
        muovi('apri',apre);
        x=punteggio ? t.giocatori[id].enigmi[i] : sfida.g[id];
      }
      if (!x) break;
      if (!x.finito) {
        const piano=x.piano ||= pianoRivale(t.enigmi[i],profilo,{torneo:true});
        const ultimo=Math.min(C.SECONDI_ENIGMA, (piano.at(-1)?.secondi ?? 0)+1);
        const tracce=[];
        for (const m of piano.slice(x.tentativi)) {
          const quando=x.inizio+m.secondi*1000;
          if (quando>ora || m.secondi>C.SECONDI_ENIGMA) break;
          while (x.indizi<m.indizi) muovi('indizio',quando);
          const esito=muovi('prova',quando,m.parola);
          if (esito.traccia) tracce.push({uid:id,ordine:x.tentativi,parola:m.parola,affinita:esito.giusta?100:null});
          if (x.finito) break;
        }
        if (sfida && tracce.length) {
          const k='cielo-duello:'+t.id+':'+i;
          await tx.put(k,[...(await tx.get(k) || []),...tracce]);
        }
        if (!x.finito && x.inizio+ultimo*1000<=ora) muovi('arrenditi',x.inizio+ultimo*1000);
        if (x.finito) delete x.piano;
      }
      if (!x.finito) break;
      apre=x.inizio+((x.secondi || 0)+1)*1000;
    }
  }
}

// Fa avanzare UN torneo secondo l'orologio del server (idempotente: chiamarlo due volte non cambia niente)
export async function avanza(cx, id) {
  const { st, ora } = cx;
  return st.transaction(async (txn) => {
    const t = await txn.get(TK(id));
    if (!t || t.stato === "annullato" || t.stato === "concluso") { if (t) await segnaAttivo(txn, id, false); return; }
    if (t.stato === "iscrizioni") {
      const pieno = t.iscritti.length >= t.capienza, scaduto = ora >= Date.parse(t.iscrizioniFino);
      if (!scaduto && (t.finaleCircuito || t.mondiale || t.qualificazione || !pieno)) return;
      if (scaduto && t.rivaliAmmessi && t.visibilita==="pubblico" && t.iscritti.length)
        await completaIscrizioni(txn,t,ora);
      if (!pieno && t.iscritti.length < C.MINIMO_PARTENZA[t.formato]) {
        await rimborsaTutti(txn, t, ora, "iscritti insufficienti alla scadenza", true);
        t.stato = "annullato"; t.annullato = { quando: iso(ora), motivo: "iscritti insufficienti", da: "sistema" };
        await txn.put(TK(id), t); await segnaAttivo(txn, id, false); return;
      }
      t.stato = "in_corso"; t.iniziato = iso(ora);
      if (t.formato === "punteggio") {
        for (let i = 0; i < C.ENIGMI_PUNTEGGIO; i++) prendiEnigma(t);
        t.fine = iso(ora + (t.enigmi.length * C.SECONDI_ENIGMA + 1800) * 1000); // tutti gli enigmi entro mezz'ora oltre il tempo di gioco
        t.giocatori = {}; for (const g of t.iscritti) t.giocatori[g.id] = { enigmi: [] };
      } else {
        const tab = C.generaTabellone(mescola(t.iscritti.map((x) => x.id)));
        t.tabellone = { dimensione: tab.dimensione, turni: tab.turni, turno: 1, sfide: [] };
        apriTurno(t, tab.turno1, ora);
      }
      t.eventi.push({ t: iso(ora), cosa: "inizia con " + t.iscritti.length + " giocatori" });
    }
    await giocaRivaliTorneo(txn,t,ora);
    if (t.formato === "punteggio") avanzaPunteggio(t, ora); else avanzaEliminazione(t, ora);
    if (t.stato === "da_premiare") await premia(txn, t, ora);
    await txn.put(TK(id), t);
    if (t.stato === "concluso" || t.stato === "annullato") await segnaAttivo(txn, id, false);
  });
}
export async function avanzaTutti(cx) { for (const id of await attivi(cx.st)) await avanza(cx, id); }

async function premia(txn, t, ora) {
  let classifica;
  if (t.formato === "punteggio") {
    classifica = C.classificaPunteggio(t.iscritti.map((g) => {
      const s = statPunteggio(t, g.id); return { id: g.id, nick: g.nick, ordine: g.ordine, punti: s.punti, risolti: s.risolti, tempo: s.tempo };
    }));
  } else classifica = classificaEliminazione(t);
  const pubblico = t.visibilita === "pubblico";
  const montepremi = pubblico ? C.montepremiDa(t.escrow) : 0;
  const premi = pubblico ? C.premiEffettivi(t.formato, t.capienza, t.iscritti.length, montepremi) : [];
  const quote = C.distribuisciPremi(classifica, premi);
  for (const [id, m] of Object.entries(quote)) if (m > 0)
    await L.muoviTxn(txn, id, { chiave: "tp:" + id + ":" + t.id, tipo: "torneo-premio", monete: m, rif: t.id, nota: "piazzamento nel torneo" }, ora);
  if (t.qualificazione) await premiaQualificazione(txn,t,classifica);
  if (t.finaleCircuito) {
    // Pari punti, soluzioni e tempo: vale l'ordine di iscrizione già usato dalla classifica.
    for (const [i, g] of classifica.entries()) {
      g.posizione = i + 1;
      if (i >= 3 || !g.risolti) continue;
      const k = "podio-circuito:" + g.id, p = await txn.get(k) || {};
      const giorni = [30, 7, 3][i];
      p.senzaVideoFino = Math.max(ora, p.senzaVideoFino || 0) + giorni * 86400000;
      if (i === 0) p.mondiali = [...new Set([...(p.mondiali || []), t.id])];
      await txn.put(k, p);
      g.premioCircuito = (i === 0 ? "Ticket mondiale · " : "") + giorni + " giorni senza video";
    }
  }
  t.risultato = { classifica: classifica.map((g) => ({ nick: g.nick, posizione: g.posizione, ...(t.profiliRivali?.[g.id] ? {simulato:true} : {}), ...(g.punti != null ? { punti: g.punti, risolti: g.risolti, tempo: g.tempo } : {}), ...(g.premioCircuito ? {premioCircuito:g.premioCircuito} : {}), premio: quote[g.id] || 0 })),
    montepremi, trattenuta: pubblico ? t.escrow - montepremi : 0, quando: iso(ora) };
  t.stato = "concluso"; t.escrow = 0;
}

// --- formato a punteggio: ognuno gioca gli stessi enigmi nel proprio tempo, entro t.fine
function statoEnigma(t, uid, i, ora) {
  const g = t.giocatori[uid], s = g.enigmi[i];
  if (s && !s.finito && ora - s.inizio > C.SECONDI_ENIGMA * 1000) { s.finito = true; s.scaduto = true; s.secondi = C.SECONDI_ENIGMA; }
  return s;
}
function statPunteggio(t, uid) {
  let punti = 0, risolti = 0, tempo = 0;
  for (const s of t.giocatori[uid].enigmi) if (s) { punti += s.punti || 0; if (s.risolto) risolti++; tempo += s.secondi || 0; }
  return { punti, risolti, tempo };
}
function avanzaPunteggio(t, ora) {
  if (t.stato !== "in_corso") return;
  let tuttiFiniti = true;
  for (const g of t.iscritti) {
    const gg = t.giocatori[g.id];
    for (let i = 0; i < t.enigmi.length; i++) statoEnigma(t, g.id, i, ora);
    const finiti = gg.uscito || (gg.enigmi.length === t.enigmi.length && gg.enigmi.every((s) => s && s.finito));
    if (!finiti) tuttiFiniti = false;
  }
  if (tuttiFiniti || ora >= Date.parse(t.fine)) {
    for (const g of t.iscritti) for (let i = 0; i < t.enigmi.length; i++) { const s = t.giocatori[g.id].enigmi[i]; if (s && !s.finito) { s.finito = true; s.scaduto = true; s.secondi = Math.min(C.SECONDI_ENIGMA, Math.round((ora - s.inizio) / 1000)); } }
    t.stato = "da_premiare";
  }
}
function vistaGiocatorePunteggio(t, uid, ora) {
  const g = t.giocatori && t.giocatori[uid]; if (!g) return null;
  const enigmi = t.enigmi.map((e, i) => {
    const s = g.enigmi[i];
    if (!s) return { indice: i, stato: "da_aprire" };
    const out = { indice: i, stato: s.finito ? (s.risolto ? "risolto" : "finito") : "in_corso", indizi: e.indizi.slice(0, s.indizi), tentativi: s.tentativi, punti: s.punti || 0 };
    if (!s.finito) out.secondiRimasti = Math.max(0, C.SECONDI_ENIGMA - Math.floor((ora - s.inizio) / 1000));
    else out.soluzione = e.parola; // la soluzione solo dopo aver finito il proprio enigma
    return out;
  });
  return { enigmi, ...statPunteggio(t, uid), uscito: !!g.uscito };
}
function giusta(e, parola) {
  return rispostaEsatta([e.parola, ...(e.forme || [])], parola);
}
function mossaPunteggio(t, uid, b, ora) {
  const g = t.giocatori[uid];
  if (g.uscito) return { errore: "Sei uscito da questo torneo.", status: 409 };
  const i = Math.floor(+b.indice);
  if (!(i >= 0 && i < t.enigmi.length)) return { errore: "Enigma non valido.", status: 400 };
  for (let k = 0; k < i; k++) if (!(g.enigmi[k] && statoEnigma(t, uid, k, ora).finito)) return { errore: "Finisci prima gli enigmi precedenti.", status: 409 };
  const e = t.enigmi[i];
  let s = statoEnigma(t, uid, i, ora);
  const azione = String(b.azione || "prova");
  if (!s) { s = g.enigmi[i] = { inizio: ora, indizi: 1, tentativi: 0, finito: false }; if (azione === "apri") return { ok: true }; }
  if (s.finito) return { ok: true, finito: true };
  if (azione === "apri") return { ok: true };
  if (azione === "indizio") { if (s.indizi < Math.min(5, e.indizi.length)) s.indizi++; return { ok: true }; }
  if (azione === "arrenditi") { s.finito = true; s.secondi = Math.round((ora - s.inizio) / 1000); s.punti = 0; return { ok: true }; }
  if (s.tentativi >= 200) return { errore: "Troppi tentativi.", status: 429 };
  const parola = String(b.parola || "").trim();
  if (!parola || parola.length > 64) return {errore: "Inserisci una parola di massimo 64 caratteri.", status: 400};
  s.tentativi++;
  const traccia = {enigma:i, ordine:s.tentativi, parola};
  if (giusta(e, parola)) {
    s.finito = true; s.risolto = true; s.secondi = Math.max(1, Math.round((ora - s.inizio) / 1000));
    s.punti = s.secondi >= 4 ? C.puntiEnigmaTorneo(true, s.indizi, s.secondi) : 0;
    return { ok: true, giusta: true, traccia };
  }
  return { ok: true, giusta: false, parolaSegreta: e.parola, traccia };
}

// --- formato a eliminazione: sfide 1 contro 1, tabellone tenuto dal server
function nuovaSfida(t, a, b, ora, spareggio = 0, indiceParty) {
  const indice = indiceParty ?? (prendiEnigma(t) ? t.enigmi.length - 1 : -1);
  return { a, b, enigma: indice, inizio: ora, scade: ora + (C.SECONDI_ENIGMA + C.SECONDI_RICONNESSIONE) * 1000, spareggio, g: {}, vincitore: null };
}
function apriTurno(t, coppie, ora) {
  // Nei Party privati ogni tavolo del turno usa la stessa batteria, in ordine ruotato.
  let batteria;
  if (t.serieAttive && t.visibilita === "party") {
    batteria = Array.from({length: regolaSerie(false,coppie.length).limite}, () => {
      prendiEnigma(t); return t.enigmi.length-1;
    });
  }
  t.tabellone.sfide.push(coppie.map((c, i) => {
    if (!c.a || !c.b) return { a: c.a, b: c.b, bye: true, vincitore: c.a || c.b, motivo: "bye" };
    const sequenza = batteria && batteria.map((_,j) => batteria[(i+j)%batteria.length]);
    const s = nuovaSfida(t, c.a, c.b, ora, 0, sequenza?.[0]);
    if (t.serieAttive) s.serie = nuovaSerie(!!t.mondiale, coppie.length);
    if (sequenza) s.serie.sequenza = sequenza;
    if (s.enigma < 0) { s.vincitore = ordineDi(t, c.a) < ordineDi(t, c.b) ? c.a : c.b; s.motivo = "nessun enigma disponibile: passa chi si è iscritto prima"; }
    return s;
  }));
}
const ordineDi = (t, id) => (t.iscritti.find((x) => x.id === id) || { ordine: 1e9 }).ordine;
function decidiSfida(t, s, ora) {
  if (s.vincitore || s.bye) return;
  for (const id of [s.a, s.b]) { const x = s.g[id]; if (x && !x.finito && ora - x.inizio > C.SECONDI_ENIGMA * 1000) { x.finito = true; x.scaduto = true; x.secondi = C.SECONDI_ENIGMA; } }
  const A = s.g[s.a], B = s.g[s.b];
  const fattoA = A && A.finito, fattoB = B && B.finito;
  const tempoScaduto = ora >= s.scade;
  if (!(fattoA && fattoB) && !tempoScaduto) return;
  // chi non ha aperto l'enigma entro la scadenza perde (abbandono o assenza); se mancano entrambi passa chi si è iscritto prima
  if (!A && !B) { s.vincitore = ordineDi(t, s.a) < ordineDi(t, s.b) ? s.a : s.b; s.motivo = "assenza di entrambi"; return; }
  if (!A || (A.uscito && !(B && B.uscito))) { s.vincitore = s.b; s.motivo = "assenza o abbandono"; return; }
  if (!B || B.uscito) { s.vincitore = s.a; s.motivo = "assenza o abbandono"; return; }
  if (!fattoA) { A.finito = true; A.scaduto = true; } if (!fattoB) { B.finito = true; B.scaduto = true; }
  const valore = (x) => [x.risolto ? 0 : 1, x.risolto ? x.indizi : 9, x.risolto ? x.tentativi : 999, x.risolto ? x.secondi : 9999];
  const va = valore(A), vb = valore(B);
  for (let i = 0; i < 4; i++) if (va[i] !== vb[i]) { s.vincitore = va[i] < vb[i] ? s.a : s.b; s.motivo = ["risolto", "meno indizi", "meno tentativi", "meno tempo"][i]; return; }
  s.pari = true; // pareggio pieno: spareggio o, finiti gli spareggi, chi si è iscritto prima
}
function avanzaEliminazione(t, ora) {
  if (t.stato !== "in_corso") return;
  const tab = t.tabellone, turno = tab.sfide[tab.sfide.length - 1];
  for (let i = 0; i < turno.length; i++) {
    const s = turno[i];
    if (s.bye || s.vincitore) continue;
    if (s.serie && s.inizio > ora && !s.g[s.a]?.uscito && !s.g[s.b]?.uscito) continue;
    decidiSfida(t, s, ora);
    if (s.serie) {
      if (!s.vincitore && !s.pari && !s.g[s.a]?.uscito && !s.g[s.b]?.uscito) continue;
      const prima = ordineDi(t,s.a) < ordineDi(t,s.b) ? s.a : s.b;
      if (s.motivo === "assenza di entrambi") s.vincitore = null;
      const r = chiudiManche(s, ora, C.SECONDI_ENIGMA, prima);
      if (r.vincitore) { s.vincitore = r.vincitore; s.motivo = r.motivo; }
      else turno[i] = {...nuovaSfida(t, s.a, s.b, r.ripresa, 0, s.serie.sequenza?.[s.serie.giocate]), serie: s.serie};
      continue;
    }
    if (s.pari && !s.vincitore) {
      // uno spareggio solo se restano enigmi anche per tutte le sfide dei turni successivi
      if (s.spareggio < C.SPAREGGI_MAX && t.enigmiRiserva.length > turno.length - 1) { const n = nuovaSfida(t, s.a, s.b, ora, s.spareggio + 1); n.precedente = { ...s, g: undefined }; turno[i] = n; }
      else { s.vincitore = ordineDi(t, s.a) < ordineDi(t, s.b) ? s.a : s.b; s.motivo = "pari: passa chi si è iscritto prima"; }
    }
  }
  if (!turno.every((s) => s.vincitore)) return;
  if (turno.length === 1) { t.stato = "da_premiare"; return; }
  const coppie = [];
  for (let i = 0; i < turno.length; i += 2) coppie.push({ a: turno[i].vincitore, b: turno[i + 1].vincitore });
  tab.turno++; apriTurno(t, coppie, ora);
  avanzaEliminazione(t, ora); // i bye del turno nuovo si risolvono subito
}
function classificaEliminazione(t) {
  const tab = t.tabellone, pos = {};
  const finale = tab.sfide[tab.sfide.length - 1][0];
  // posizione = 1 vincitore, 2 finalista, 3 perdenti delle semifinali, 5 dei quarti, 9 degli ottavi...
  for (let r = tab.sfide.length - 1; r >= 0; r--) {
    const quanti = tab.sfide[r].length; // sfide del turno: 1 finale, 2 semifinali...
    for (const s of tab.sfide[r]) {
      if (s.bye) continue;
      const perdente = s.vincitore === s.a ? s.b : s.a;
      if (perdente && pos[perdente] == null) pos[perdente] = quanti + 1;
    }
  }
  pos[finale.vincitore] = 1;
  return t.iscritti.map((g) => ({ id: g.id, nick: g.nick, ordine: g.ordine, posizione: pos[g.id] || t.iscritti.length })).sort((a, b) => a.posizione - b.posizione || a.ordine - b.ordine);
}
function vistaTabellone(t, uid, ora) {
  const nick = (id) => id ? (t.iscritti.find((x) => x.id === id) || {}).nick : null;
  return { turno: t.tabellone.turno, turni: t.tabellone.turni, sfide: t.tabellone.sfide.map((r) => r.map((s) => {
    const out = { a: nick(s.a), b: nick(s.b), vincitore: nick(s.vincitore), motivo: s.motivo || null, bye: !!s.bye, spareggio: s.spareggio || 0 };
    if (s.serie) Object.assign(out, {limite: s.serie.limite, manche: Math.min(s.serie.giocate + (s.vincitore ? 0 : 1), s.serie.limite),
      vinteA: s.serie.a.vinte, vinteB: s.serie.b.vinte, ripresa: iso(s.inizio),
      ...(s.vincitore ? {totaliA:s.serie.a, totaliB:s.serie.b} : {})});
    if ((s.a === uid || s.b === uid) && !s.bye && s.enigma >= 0) {
      if (s.serie) {
        const mio = s.a === uid ? s.serie.a : s.serie.b;
        const avversario = s.a === uid ? s.b : s.a;
        const rimangono = s.serie.limite - s.serie.giocate;
        out.sala = {avversario:nick(avversario), pronto:!!s.serie.presenti?.[uid],
          rivalePronto:!!s.serie.presenti?.[avversario], pausaDopo:s.serie.pausaDopo,
          decisiva:!s.vincitore && mio.vinte + 1 - (s.a === uid ? s.serie.b : s.serie.a).vinte > rimangono - 1};
      }

      const e = t.enigmi[s.enigma], x = s.g[uid];
      out.mia = { mano:s.enigma, ...(s.serie ? {pausaSecondi:Math.max(0,Math.ceil((s.inizio-ora)/1000))} : {}), scade: iso(s.scade), indizi: x ? e.indizi.slice(0, x.indizi) : [], tentativi: x ? x.tentativi : 0, finito: !!(x && x.finito), risolto: !!(x && x.risolto),
        ...(x && !x.finito ? { secondiRimasti: Math.max(0, C.SECONDI_ENIGMA - Math.floor((ora - x.inizio) / 1000)) } : {}),
        ...(x && x.finito ? { soluzione: e.parola } : {}) };
    }
    return out;
  })) };
}
function mossaEliminazione(t, uid, b, ora) {
  const turno = t.tabellone.sfide[t.tabellone.sfide.length - 1];
  const s = turno.find((x) => !x.bye && !x.vincitore && (x.a === uid || x.b === uid));
  if (!s) return { errore: "Non hai una sfida in corso: aspetta il prossimo turno.", status: 409 };
  if (b.azione === "pronto" && s.serie) {
    s.serie.presenti = {...s.serie.presenti, [uid]:true};
    if (s.serie.giocate === 0 && s.serie.presenti[s.a] && s.serie.presenti[s.b] &&
        !s.g[s.a] && !s.g[s.b]) {
      for (const id of [s.a,s.b]) s.g[id] = {inizio:ora,indizi:1,tentativi:0,finito:false};
      s.scade = ora + C.SECONDI_ENIGMA * 1000;
    }
    return {ok:true};
  }
  if (s.serie && ora < s.inizio) return {errore: "Pausa ufficiale in corso.", status: 409};
  if (s.serie && b.mano != null && b.mano !== s.enigma) return {errore: "L’enigma è cambiato. Aggiorna il tabellone.", status: 409};
  const e = t.enigmi[s.enigma], azione = String(b.azione || "prova");
  let x = s.g[uid];
  if (!x) { if (ora >= s.scade) return { errore: "Tempo scaduto per questa sfida.", status: 409 }; x = s.g[uid] = { inizio: ora, indizi: 1, tentativi: 0, finito: false }; }
  if (x.finito) return { ok: true, finito: true };
  if (ora - x.inizio > C.SECONDI_ENIGMA * 1000) { x.finito = true; x.scaduto = true; x.secondi = C.SECONDI_ENIGMA; return { ok: true, finito: true }; }
  if (azione === "apri") return { ok: true };
  if (azione === "indizio") { if (x.indizi < Math.min(5, e.indizi.length)) x.indizi++; return { ok: true }; }
  if (azione === "arrenditi") { x.msFine = Math.min(C.SECONDI_ENIGMA*1000, ora-x.inizio); x.finito = true; x.secondi = Math.round((ora - x.inizio) / 1000); return { ok: true }; }
  if (x.tentativi >= 200) return { errore: "Troppi tentativi.", status: 429 };
  const parola = String(b.parola || "").trim();
  if (!parola || parola.length > 64) return {errore: "Inserisci una parola di massimo 64 caratteri.", status: 400};
  x.tentativi++;
  const traccia = {chiave: "cielo-duello:" + t.id + ":" + s.enigma, enigma: s.enigma, ordine: x.tentativi, parola};
  if (giusta(e, parola)) { x.msFine = Math.min(C.SECONDI_ENIGMA*1000, ora-x.inizio); x.finito = true; x.risolto = true; x.secondi = Math.max(1, Math.round((ora - x.inizio) / 1000)); return { ok: true, giusta: true, traccia }; }
  return { ok: true, giusta: false, parolaSegreta: e.parola, traccia };
}

const chiaveStorico = (id, uid, mano) => "tr-parole:" + uid + ":" + id + ":" + mano;

async function vistaPersonale(st, t, uid, ora, conSerie = false) {
  const vista = vistaTorneo(t, uid, ora);
  const mani = vista.mio?.enigmi ?? (vista.tabellone?.sfide.flat() ?? []).map(s => s.mia).filter(Boolean);
  if (conSerie && vista.tabellone) {
    vista.mancheConcluse = [];
    for (const [turno, sfide] of t.tabellone.sfide.entries()) {
      for (const sfida of sfide) {
        if (sfida.a !== uid && sfida.b !== uid) continue;
        for (const [manche, m] of (sfida.serie?.storia || []).entries()) {
          const tentativi = m.tentativi[sfida.a === uid ? 0 : 1];
          if (!tentativi) continue;
          const personale = {turno:turno+1, manche:manche+1, mano:m.enigma, tentativi};
          vista.mancheConcluse.push(personale);
          mani.push(personale);
        }
      }
    }
  }
  await Promise.all(mani.filter(m => m.tentativi > 0).map(async m => {
    const indice = m.indice ?? m.mano;
    const storico = await st.get(chiaveStorico(t.id, uid, indice)) || [];
    // I vecchi duelli pubblici conservavano già le parole nella diretta.
    if (t.formato === "eliminazione" && t.visibilita === "pubblico" && storico.length < m.tentativi) {
      const note = new Set(storico.map(x => x.ordine));
      const diretta = await st.get("cielo-duello:" + t.id + ":" + indice) || [];
      for (const x of diretta) if (x.uid === uid && !note.has(x.ordine))
        storico.push({ordine:x.ordine, parola:x.parola, affinita:x.affinita});
      storico.sort((a,b) => a.ordine - b.ordine);
    }
    m.storico = storico;
  }));
  return vista;
}

export async function torneoStato(cx, b) {
  const { st, uid, ora } = cx;
  const t0 = await trovaTorneo(st, b);
  if (!t0) return no("Torneo non trovato.", 404);
  await avanza(cx, t0.id);
  const t = await st.get(TK(t0.id));
  if (t.visibilita === "party" && t.creatore !== uid && !t.iscritti.some((x) => x.id === uid) && String(b.codice || "").toUpperCase() !== t.codice) return no("Torneo privato.", 403);
  return J({ torneo: await vistaPersonale(st, t, uid, ora, b.storicoSerie === true), regole: REGOLE_PUBBLICHE });
}
export async function torneoMossa(cx, b) {
  const { st, uid, ora } = cx;
  const id = String(b.id || "").replace(/[^\w]/g, "").slice(0, 40);
  const invio = b.invio;
  if (invio != null && (typeof invio !== "string" || !/^[a-zA-Z0-9-]{12,64}$/.test(invio)))
    return no("Identificativo del tentativo non valido.");
  const k = invio ? "tr-invio:"+uid+":"+id+":"+invio : null;
  const parola = String(b.parola || "").trim();
  const firma = JSON.stringify([b.azione,b.indice,b.mano,parola]);
  await avanza(cx, id);
  // L'asset del modello può richiedere I/O: caricalo prima della transazione.
  // La transazione conferma che la mossa si riferisca ancora allo stesso enigma.
  let bersaglio, percentuale;
  if ((b.azione || "prova") === "prova" && parola && parola.length <= 64 && !(k && await st.get(k))) {
    const t = await st.get(TK(id));
    if (t?.stato === "in_corso" && t.iscritti.some(g => g.id === uid)) {
      const indice = t.formato === "punteggio" ? Number(b.indice)
        : t.tabellone.sfide.at(-1).find(s => !s.bye && !s.vincitore && (s.a === uid || s.b === uid))?.enigma;
      const e = t.enigmi[indice];
      if (e && !giusta(e, parola)) {
        bersaglio = e.parola;
        try {
          percentuale = await percentualeTorneo(cx.env, bersaglio, parola.normalize("NFC").toLowerCase(), {obbligatoria: !!taraturaPrivata(cx.env)});
        } catch { return no("Percentuale temporaneamente indisponibile. Riprova.", 503); }
      }
    }
  }
  if (!["prova","pronto","arrenditi","apri","indizio"].includes(b.azione || "prova")) return no("Mossa non valida.");
  const r = await st.transaction(async (txn) => {
    const t = await txn.get(TK(id));
    if (!t) return { errore: "Torneo non trovato.", status: 404 };
    if (!t.iscritti.some((x) => x.id === uid)) return { errore: "Non sei iscritto a questo torneo.", status: 403 };
    const ricevuta = k && await txn.get(k);
    if (ricevuta) return ricevuta.firma === firma ? ricevuta.esito : {errore:"Invio già usato per un’altra mossa.",status:409};
    if (t.stato !== "in_corso") return { errore: t.stato === "iscrizioni" ? "Il torneo non è ancora iniziato." : "Il torneo è finito.", status: 409 };
    const esito = t.formato === "punteggio" ? mossaPunteggio(t, uid, b, ora) : mossaEliminazione(t, uid, b, ora);
    if (esito.errore) return esito;
    if (esito.traccia) {
      if (!esito.giusta && esito.parolaSegreta !== bersaglio)
        return {errore:"L’enigma è cambiato. Aggiorna il torneo.",status:409};
      const {chiave, enigma, ordine, parola} = esito.traccia;
      esito.percentuale = esito.giusta ? 100 : percentuale;
      const tentativo = {ordine, parola, affinita:esito.percentuale};
      const storico = chiaveStorico(id, uid, enigma);
      await txn.put(storico, [...(await txn.get(storico) || []), tentativo]);
      if (chiave && t.visibilita === "pubblico")
        await txn.put(chiave, [...(await txn.get(chiave) || []), {uid, ...tentativo}]);
      delete esito.traccia;
      delete esito.parolaSegreta;
    }
    if (k) await txn.put(k,{firma,esito});
    await txn.put(TK(id), t);
    return esito;
  });
  if (r.errore) return no(r.errore, r.status || 409);
  // Compatibilità con ricevute salvate prima dello storico personale.
  const { parolaSegreta, traccia, ...esito } = r;
  if (parolaSegreta) esito.percentuale = await percentualeTorneo(cx.env, parolaSegreta, parola.toLowerCase());
  if (esito.giusta) esito.percentuale = 100;
  await avanza(cx, id);
  const t = await st.get(TK(id));
  return J({ ...esito, torneo: await vistaPersonale(st, t, uid, ora) });
}
// Abbandono volontario: si resta in classifica con quanto fatto, la quota non torna
export async function torneoEsci(cx, b) {
  const { st, uid, ora } = cx;
  const id = String(b.id || "").replace(/[^\w]/g, "").slice(0, 40);
  await avanza(cx,id);
  const t0 = await st.get(TK(id));
  if (!t0) return no("Torneo non trovato.", 404);
  if (t0.stato === "iscrizioni") {
    // prima dell'inizio: si esce e la quota torna (stessa chiave unica: un solo rimborso)
    const r = await st.transaction(async (txn) => {
      const t = await txn.get(TK(id));
      const g = t.iscritti.find((x) => x.id === uid);
      if (!g) return { ok: true, gia: true };
      if (t.stato !== "iscrizioni") return { errore: "Il torneo è già iniziato.", status: 409 };
      if (t.quota > 0) { await L.muoviTxn(txn, uid, { chiave: "rq:" + uid + ":" + id + ":" + (g.volta || 1), tipo: "torneo-rimborso", monete: t.quota, rif: id, nota: "uscito prima dell'inizio" }, ora); t.escrow -= t.quota; }
      if (t.qualificazione) await rimborsaQualificazione(txn,t,g,ora);
      if (t.finaleCircuito || t.mondiale) await restituisciTicket(txn, g);
      t.iscritti = t.iscritti.filter((x) => x.id !== uid).map((x, i) => ({ ...x, ordine: i + 1 }));
      t.eventi.push({ t: iso(ora), cosa: "@" + cx.nick + " esce prima dell'inizio" });
      await txn.put(TK(id), t);
      return { ok: true };
    });
    if (r.errore) return no(r.errore, r.status);
    return J({ ok: true, rimborsato: t0.quota > 0, saldo: L.vista(await L.leggi(st, uid)) });
  }
  const r = await st.transaction(async (txn) => {
    const t = await txn.get(TK(id));
    if (t.stato !== "in_corso" || !t.iscritti.some((x) => x.id === uid)) return { ok: true };
    if (t.formato === "punteggio") t.giocatori[uid].uscito = true;
    else { const turno = t.tabellone.sfide[t.tabellone.sfide.length - 1]; for (const s of turno) if (!s.vincitore && (s.a === uid || s.b === uid)) { s.g[uid] = { ...(s.g[uid] || { inizio: ora, indizi: 1, tentativi: 0 }), finito: true, uscito: true }; } }
    t.eventi.push({ t: iso(ora), cosa: "@" + cx.nick + " abbandona" });
    await txn.put(TK(id), t);
    return { ok: true };
  });
  await avanza(cx, id);
  return J(r);
}
export async function torneoRisultato(cx, b) {
  const { st, uid, ora } = cx;
  const id = String(b.id || "").replace(/[^\w]/g, "").slice(0, 40);
  await avanza(cx, id);
  const t = await st.get(TK(id));
  if (!t) return no("Torneo non trovato.", 404);
  if (t.visibilita === "party" && t.creatore !== uid && !t.iscritti.some((x) => x.id === uid)) return no("Torneo privato.", 403);
  if (t.stato !== "concluso" && t.stato !== "annullato") return J({ concluso: false, stato: t.stato, torneo: vistaTorneo(t, uid, ora) });
  return J({ concluso: true, stato: t.stato, risultato: t.risultato || null, annullato: t.annullato || null, torneo: vistaTorneo(t, uid, ora) });
}
export async function torneoAnnulla(cx, b) {
  const id = String(b.id || "").replace(/[^\w]/g, "").slice(0, 40);
  const r = await annullaTorneo(cx, id, cx.uid, String(b.motivo || "annullato dal creatore").slice(0, 200), false);
  if (r.errore) return no(r.errore, r.status);
  return J({ ok: true, gia: !!r.gia, saldo: L.vista(await L.leggi(cx.st, cx.uid)) });
}

// Sveglia del Durable Object: finché ci sono tornei attivi passa ogni 30 secondi a chiudere turni scaduti
export async function programmaSveglia(cx) {
  if (!cx.st.getAlarm) return;
  if ((await attivi(cx.st)).length && !(await cx.st.getAlarm())) await cx.st.setAlarm(cx.ora + 30000);
}
export async function sveglia(cx) {
  await avanzaTutti(cx);
  if ((await attivi(cx.st)).length) await cx.st.setAlarm(cx.ora + 30000);
}

// ================= ADMIN =================
export async function adminEconomia(cx, b) {
  const { st, ora } = cx;
  const cfg = await config(st);
  if (b.scritture != null) {
    const vuole = !!b.scritture;
    if (vuole && b.conferma !== "ATTIVA") return no("Per attivare scrivi conferma: «ATTIVA». Fallo solo dopo la verifica completa.");
    cfg.scritture = vuole;
    cfg.audit = [...(cfg.audit || []), { t: iso(ora), chi: cx.nick || "admin", scritture: vuole, nota: String(b.nota || "").slice(0, 200) }].slice(-50);
    await st.put("cfg:eco", cfg);
  }
  let giocatore = null;
  if (b.nick) {
    const id = await st.get("n:" + String(b.nick).trim().toLowerCase().replace(/^@/, ""));
    if (id) giocatore = { nick: b.nick, saldo: L.vista(await L.leggi(st, id)), anteprima: await L.anteprimaMigrazione(st, id), cronologia: await L.cronologia(st, id, 100) };
  }
  const tornei = [];
  for (const id of await attivi(st)) { const t = await st.get(TK(id)); if (t) tornei.push({ id, formato: t.formato, visibilita: t.visibilita, stato: t.stato, iscritti: t.iscritti.length, capienza: t.capienza, escrow: t.escrow, creatore: t.creatoreNick }); }
  return J({ scritture: cfg.scritture, audit: cfg.audit || [], versione: C.ECO_VERSIONE, tornei, giocatore });
}

// ================= MOVIMENTI DELL'APP (oltre a partite, espansioni e tornei) =================
const giornoRoma = (ora) => new Date(ora).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
// Il saldo sul server nasce qui (dopo che l'app ha salvato i progressi): da quel momento il telefono manda i movimenti.
export async function economiaAvvia(cx) {
  const { st, uid, ora } = cx;
  if (!(await scrittureAttive(st))) return J({ attivo: false, saldo: null });
  const eco = await st.transaction((txn) => L.assicuraTxn(txn, uid, ora));
  return J({ attivo: true, saldo: L.vista(eco) });
}
export async function movimento(cx, b) {
  const { st, uid, ora } = cx;
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const voce = String(b.voce || "").slice(0, 40), chiave = String(b.chiave || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  const rif = String(b.rif == null ? "" : b.rif).replace(/[^\w.:-]/g, "").slice(0, 60);
  if (chiave.length < 8) return no("Movimento senza identificativo.");
  const giorno = giornoRoma(ora);
  // ---- spese: il telefono indica quanto, il server controlla solo che il saldo basti
  if (voce.startsWith("spesa:")) {
    const n = Math.floor(+b.monete || 0);
    if (!(n >= 1 && n <= C.SPESA_MAX)) return no("Importo non valido.");
    const r = await L.muovi(st, uid, { chiave: "mv:" + uid + ":" + chiave, tipo: voce, monete: -n, rif }, ora);
    if (!r.ok) return no(r.errore, 402, { saldo: r.saldo });
    return J({ ok: true, duplicato: r.duplicato, monete: -n, saldo: L.vista(r.eco) });
  }
  const regola = C.VOCI[voce];
  if (!regola) return no("Voce sconosciuta.", 400);
  return st.transaction(async (txn) => {
    const ck = "mv:" + uid + ":" + chiave;
    if (await txn.get("lk:" + ck)) { const eco = await txn.get("eco:" + uid); return J({ ok: true, duplicato: true, saldo: L.vista(eco) }); }
    const gk = "vg:" + giorno + ":" + uid, g = (await txn.get(gk)) || { tot: 0 };
    const vg = g[voce] || { n: 0, m: 0 };
    let monete = 0;
    if (regola.unaVolta && (await txn.get("vu:" + uid + ":" + voce))) return J({ ok: true, monete: 0, motivo: "già ricevuto", saldo: L.vista(await txn.get("eco:" + uid)) });
    if (regola.perChiave) {
      if (!rif) return J({ errore: "Manca il riferimento." }, 400);
      if (await txn.get("vc:" + uid + ":" + voce + ":" + rif)) return J({ ok: true, monete: 0, motivo: "già ricevuto", saldo: L.vista(await txn.get("eco:" + uid)) });
    }
    if (regola.volteGiorno && vg.n >= regola.volteGiorno) monete = 0;
    else if (regola.tipo === "fisso") monete = regola.monete;
    else if (regola.tipo === "tetto") monete = Math.max(0, Math.min(regola.max, Math.floor(+b.monete || 0)));
    else if (regola.tipo === "accesso") {
      const a = (await txn.get("acc:" + uid)) || { ultimo: "", serie: 0 };
      if (a.ultimo === giorno) monete = 0;
      else {
        const ieri = giornoRoma(ora - 86400000);
        a.serie = a.ultimo === ieri ? (a.serie % 7) + 1 : 1; a.ultimo = giorno;
        await txn.put("acc:" + uid, a);
        monete = C.PREMI_ACCESSO[a.serie - 1];
      }
    }
    if (regola.giornoMax) monete = Math.min(monete, Math.max(0, regola.giornoMax - vg.m));
    monete = Math.min(monete, Math.max(0, C.TETTO_GUADAGNI_GIORNO - g.tot));
    const r = await L.muoviTxn(txn, uid, { chiave: ck, tipo: voce, monete, rif }, ora);
    vg.n++; vg.m += monete; g[voce] = vg; g.tot += monete;
    await txn.put(gk, g);
    if (regola.unaVolta) await txn.put("vu:" + uid + ":" + voce, 1);
    if (regola.perChiave) await txn.put("vc:" + uid + ":" + voce + ":" + rif, 1);
    return J({ ok: true, duplicato: false, monete, saldo: L.vista(r.eco) });
  });
}
// Ruota e forziere: il premio lo estrae il server. Gettoni, scudi e oggetti restano sul telefono (non sono monete).
export async function ruotaGira(cx, b) {
  const { st, uid, ora } = cx;
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const chiave = String(b.chiave || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  if (chiave.length < 8) return no("Giro senza identificativo.");
  const gratis = !!b.gratis, giorno = giornoRoma(ora);
  return st.transaction(async (txn) => {
    const fatto = await txn.get("rg:" + uid + ":" + chiave);
    if (fatto) return J({ ok: true, duplicato: true, ...fatto, saldo: L.vista(await txn.get("eco:" + uid)) });
    if (gratis) {
      if ((await txn.get("rgg:" + uid)) === giorno) return J({ errore: "Il giro gratis di oggi l'hai già fatto." }, 409);
      await txn.put("rgg:" + uid, giorno);
    } else {
      const m = await L.muoviTxn(txn, uid, { chiave: "ruota-costo:" + uid + ":" + chiave, tipo: "spesa:ruota", monete: -C.COSTO_RUOTA }, ora);
      if (!m.ok) return J({ errore: m.errore, saldo: m.saldo }, 402);
    }
    const i = C.estrai(C.RUOTA, crypto.getRandomValues(new Uint32Array(1))[0] / 4294967296), p = C.RUOTA[i];
    let monete = p.monete || 0;
    if (p.oggetto && b.possiede && Array.isArray(b.possiede) && b.possiede.includes(p.oggetto)) monete = p.oppureMonete;
    let eco = await txn.get("eco:" + uid);
    if (monete) eco = (await L.muoviTxn(txn, uid, { chiave: "ruota:" + uid + ":" + chiave, tipo: "ruota", monete, rif: p.nome }, ora)).eco;
    const esito = { indice: i, premio: p.nome, monete, gettoni: p.gettoni || 0, scudi: p.scudi || 0, oggetto: monete ? "" : p.oggetto || "" };
    await txn.put("rg:" + uid + ":" + chiave, esito);
    return J({ ok: true, duplicato: false, ...esito, saldo: L.vista(eco) });
  });
}
export async function forziereApri(cx) {
  const { st, uid, ora } = cx;
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const giorno = giornoRoma(ora);
  return st.transaction(async (txn) => {
    const fk = "fz:" + uid + ":" + giorno, fatto = await txn.get(fk);
    if (fatto) return J({ ok: true, duplicato: true, ...fatto, saldo: L.vista(await txn.get("eco:" + uid)) });
    const i = C.estrai(C.FORZIERE, crypto.getRandomValues(new Uint32Array(1))[0] / 4294967296), p = C.FORZIERE[i];
    let eco = await L.assicuraTxn(txn, uid, ora);
    if (p.monete) eco = (await L.muoviTxn(txn, uid, { chiave: "forziere:" + uid + ":" + giorno, tipo: "forziere", monete: p.monete }, ora)).eco;
    const esito = { indice: i, premio: p.nome, monete: p.monete || 0, gettoni: p.gettoni || 0, scudi: p.scudi || 0 };
    await txn.put(fk, esito);
    return J({ ok: true, duplicato: false, ...esito, saldo: L.vista(eco) });
  });
}

// ================= PARLARE CON SUREKSI (pass di stagione + messaggi o tempo) =================
async function statoAethra(rd, uid, ora) {
  const a = (await rd.get("ae:" + uid)) || { pass: 0, crediti: 0, finoA: 0 };
  const s = C.stagioneDi(ora);
  const plus = await statoPlus(rd, uid, ora);
  return { a, plus, stagione: s.n, passAttivo: a.pass === s.n, fineStagione: s.fine, tempoAttivo: a.finoA > ora };
}
const tettoAethra = x => x.plus ? C.AETHRA_PLUS_TETTO_GIORNO : C.AETHRA_TETTO_GIORNO;
const chiaveGiornoAethra = (uid, ora) => "aeg:" + giornoRoma(ora) + ":" + uid;

function vistaAethra(x, oggi = 0) {
  const tettoGiorno = tettoAethra(x);
  return { stagione: x.stagione, passAttivo: x.passAttivo, fineStagione: new Date(x.fineStagione).toISOString(), crediti: x.a.crediti,
    senzaLimitiFino: x.tempoAttivo ? iso(x.a.finoA) : null,
    inclusoInPlus: !!x.plus, plusFino: x.plus ? iso(x.plus.scade) : null,
    puoParlare: !!x.plus || x.passAttivo && (x.tempoAttivo || x.a.crediti > 0),
    oggi, tettoGiorno, rimastiOggi: Math.max(0, tettoGiorno - oggi) };
}
export async function aethraStato(cx) {
  const { st, uid, ora } = cx;
  await aggiornaPlus(cx);
  const x = await statoAethra(st, uid, ora);
  const oggi = (await st.get(chiaveGiornoAethra(uid, ora))) || 0;
  return J({ ...vistaAethra(x, oggi), offerte: C.AETHRA_OFFERTE, scritture: await scrittureAttive(st), saldo: L.vista(await L.leggi(st, uid)) });
}
function applicaOfferta(a, o, x, ora) {
  if (o.tipo === "pass") { a.pass = x.stagione; a.crediti += o.crediti || 0; }
  if (o.tipo === "crediti") a.crediti += o.crediti;
  if (o.tipo === "tempo") a.finoA = Math.max(a.finoA || 0, ora) + o.giorni * 86400000;
}
export async function aethraAcquista(cx, b) {
  const { st, uid, ora } = cx;
  await aggiornaPlus(cx);
  const id = String(b.offerta || ""), o = C.AETHRA_OFFERTE[id];
  if (!o) return no("Offerta non valida.");
  if (!(await scrittureAttive(st))) return no(SPENTE, 503, { attivo: false });
  const chiave = String(b.chiave || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  if (chiave.length < 8) return no("Acquisto senza identificativo.");
  return st.transaction(async (txn) => {
    const x = await statoAethra(txn, uid, ora);
    if (await txn.get("lk:aeacq:" + uid + ":" + chiave)) return J({ ok: true, duplicato: true, ...vistaAethra(x), saldo: L.vista(await txn.get("eco:" + uid)) });
    if (x.plus) return J({ errore: "SUREKSI è già inclusa nel tuo Allusive Plus." }, 409);
    if (o.tipo === "pass" && x.passAttivo) return J({ errore: "Hai già il pass di questa stagione." }, 409);
    if (o.tipo !== "pass" && !x.passAttivo) return J({ errore: "Prima serve il pass SUREKSI di questa stagione." }, 409);
    const m = await L.muoviTxn(txn, uid, { chiave: "aeacq:" + uid + ":" + chiave, tipo: "aethra:" + id, monete: -o.monete, rif: id, nota: o.nome }, ora);
    if (!m.ok) return J({ errore: m.errore, saldo: m.saldo }, 402);
    applicaOfferta(x.a, o, x, ora);
    await txn.put("ae:" + uid, x.a);
    return J({ ok: true, ...vistaAethra({ ...x, passAttivo: x.a.pass === x.stagione, tempoAttivo: x.a.finoA > ora }), saldo: L.vista(m.eco) });
  });
}
// Prima di ogni messaggio: controlla e prenota (un credito se non c'è il tempo illimitato). Se SUREKSI non risponde, si restituisce.
export async function aethraConsuma(cx, b) {
  const { st, uid, ora } = cx;
  const chiave = String(b.chiave || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  if (chiave.length < 8) return no("Messaggio senza identificativo.");
  await aggiornaPlus(cx);
  return st.transaction(async (txn) => {
    const x = await statoAethra(txn, uid, ora), gk = chiaveGiornoAethra(uid, ora), oggi = (await txn.get(gk)) || 0;
    const ck = "aec:" + uid + ":" + chiave, gia = await txn.get(ck);
    if (gia) return J({ ok: true, duplicato: true, ...vistaAethra(x, oggi) });
    if (!x.plus && !x.passAttivo) return J({ errore: "Per parlare con SUREKSI serve il pass di questa stagione.", codice: "pass" }, 402);
    if (oggi >= tettoAethra(x)) {
      return J({ errore: "Hai esaurito i messaggi di oggi. La quota si rinnova a mezzanotte (ora italiana).",
        codice: "tetto", accesso: vistaAethra(x, oggi) }, 429);
    }
    let usato = x.plus ? "plus" : "tempo";
    if (!x.plus && !x.tempoAttivo) {
      if (x.a.crediti <= 0) return J({ errore: "Hai finito i messaggi: prendine altri o un periodo senza limiti.", codice: "crediti" }, 402);
      x.a.crediti--; usato = "credito";
      await txn.put("ae:" + uid, x.a);
    }
    await txn.put(gk, oggi + 1);
    await txn.put(ck, { usato, t: ora });
    return J({ ok: true, usato, ...vistaAethra(x, oggi + 1) });
  });
}
export async function aethraRimborsa(cx, b) {
  const { st, uid, ora } = cx;
  const chiave = String(b.chiave || "").replace(/[^\w.:-]/g, "").slice(0, 80);
  return st.transaction(async (txn) => {
    const ck = "aec:" + uid + ":" + chiave, c = await txn.get(ck);
    if (c && !c.rimborsato) {
      if (c.usato === "credito") {
        const a = (await txn.get("ae:" + uid)) || { pass: 0, crediti: 0, finoA: 0 };
        a.crediti++;
        await txn.put("ae:" + uid, a);
      }
      const gk = chiaveGiornoAethra(uid, c.t);
      await txn.put(gk, Math.max(0, ((await txn.get(gk)) || 0) - 1));
      await txn.put(ck, { ...c, rimborsato: true });
    }
    const x = await statoAethra(txn, uid, ora);
    const oggi = (await txn.get(chiaveGiornoAethra(uid, ora))) || 0;
    return J({ ok: true, accesso: vistaAethra(x, oggi) });
  });
}
// Regalo dell'admin: pass di questa stagione, messaggi e/o giorni senza limiti (non servono monete)
export async function adminAethraRegala(cx, b) {
  const { st, ora } = cx;
  const id = await st.get("n:" + String(b.nick || "").trim().toLowerCase().replace(/^@/, ""));
  if (!id) return no("Giocatore non trovato.", 404);
  const crediti = Math.max(0, Math.min(5000, Math.floor(+b.crediti || 0))), giorni = Math.max(0, Math.min(365, Math.floor(+b.giorni || 0)));
  if (!b.pass && !crediti && !giorni) return no("Scegli pass, messaggi o giorni.");
  return st.transaction(async (txn) => {
    const x = await statoAethra(txn, id, ora);
    if (b.pass) x.a.pass = x.stagione;
    x.a.crediti += crediti;
    if (giorni) x.a.finoA = Math.max(x.a.finoA || 0, ora) + giorni * 86400000;
    x.a.regali = [...(x.a.regali || []), { t: iso(ora), chi: cx.nick, pass: !!b.pass, crediti, giorni }].slice(-30);
    await txn.put("ae:" + id, x.a);
    const l = (await txn.get("r:" + id)) || [];
    l.push({ id: "ae" + ora.toString(36), monete: 0, gettoni: 0, scudi: 0, oggetto: "", quando: iso(ora),
      messaggio: "Regalo per parlare con SUREKSI: " + [b.pass ? "pass di stagione" : "", crediti ? crediti + " messaggi" : "", giorni ? giorni + " giorni senza limiti" : ""].filter(Boolean).join(", ") + "." });
    await txn.put("r:" + id, l.slice(-50));
    return J({ ok: true, ...vistaAethra({ ...x, passAttivo: x.a.pass === x.stagione, tempoAttivo: x.a.finoA > ora }) });
  });
}


function cieloSfida(s, mosse, nick) {
  const best = {[s.a]: 0, [s.b]: 0};
  let leader, sorpasso;
  for (const m of mosse || []) {
    if (m.affinita == null) continue;
    best[m.uid] = Math.max(best[m.uid], m.affinita);
    const avanti = best[s.a] === best[s.b] ? null : best[s.a] > best[s.b] ? s.a : s.b;
    if (avanti && leader && leader !== avanti) sorpasso = nick(avanti);
    if (avanti) leader = avanti;
  }
  return {enigma: s.enigma, chiusa: !!s.vincitore || !!s.mancheChiusa, vincitore: s.vincitore ? nick(s.vincitore) : null,
    sorpasso, giocatori: [s.a, s.b].map(id => ({
      nick: nick(id), migliore: best[id], tentativi: s.g[id]?.tentativi || 0,
      ...(s.vincitore || s.mancheChiusa ? {parole: (mosse || []).filter(m => m.uid === id).map(m => m.parola)} : {})
    }))};
}

// Diretta testuale di un torneo pubblico: solo eventi già convalidati dal server (enigmi finiti, sfide decise).
// Mai parole, indizi o mosse in corso. Chi gioca nello stesso torneo la vede solo dopo aver finito la sua partita.
export async function torneoSpettatore(cx, b) {
  const { st, uid, ora } = cx;
  const id = String(b.partita || "").replace(/[^\w]/g, "").slice(0, 40);
  await avanza(cx, id);
  const t = await st.get(TK(id));
  if (!t || t.visibilita !== "pubblico") return no("Diretta non disponibile.", 404);
  if (!["in_corso", "concluso"].includes(t.stato)) return no("Diretta non disponibile per questo torneo.", 409);
  const io = t.iscritti.find((x) => x.id === uid);
  if (io && t.stato === "in_corso") {
    let finito = false;
    if (t.formato === "punteggio") { const g = t.giocatori[uid]; finito = g.uscito || (g.enigmi.length === t.enigmi.length && g.enigmi.every((x) => x && x.finito)); }
    else finito = !t.tabellone.sfide.at(-1).some((s) => !s.vincitore && (s.a === uid || s.b === uid));
    if (!finito) return no("Finisci prima la tua partita: poi puoi guardare le altre.", 409);
  }
  const nick = (x) => "@" + ((t.iscritti.find((g) => g.id === x) || {}).nick || "?");
  const cielo = async mano => {
    const mosse=await st.get("cielo-duello:"+id+":"+mano) || [];
    for (const m of mosse) if (m.affinita==null && t.profiliRivali?.[m.uid])
      m.affinita=await percentualeTorneo(cx.env,t.enigmi[mano].parola,m.parola);
    return mosse;
  };
  const eventi = [], duelli = [];
  let turno = "";
  if (t.formato === "punteggio") {
    turno = t.enigmi.length + " enigmi uguali per tutti";
    for (const g of t.iscritti) (t.giocatori[g.id].enigmi || []).forEach((x, i) => {
      if (x && x.finito) eventi.push({ giocatore: "@" + g.nick, tentativo: (x.risolto ? "ha risolto" : "non ha risolto") + " l'enigma " + (i + 1) + (x.risolto ? " · " + (x.punti || 0) + " punti" : ""), t: x.inizio + (x.secondi || 0) * 1000 });
    });
  } else {
    for (const round of [...t.tabellone.sfide].reverse()) {
      for (const s of round) if (!s.bye && s.enigma >= 0) {
        for (const mano of s.serie?.storia || []) if (mano.enigma !== s.enigma) {
          const g = {[s.a]: {tentativi:mano.tentativi[0]}, [s.b]: {tentativi:mano.tentativi[1]}};
          duelli.push(cieloSfida({...s, g, enigma:mano.enigma, vincitore:mano.vincitore, mancheChiusa:true}, await cielo(mano.enigma), nick));
        }
        const ultima = s.serie?.storia.at(-1);
        const live = ultima?.enigma === s.enigma ? {...s, vincitore:ultima.vincitore, mancheChiusa:true} : s;
        duelli.push(cieloSfida(live, await cielo(s.enigma), nick));
      }
    }
    turno = "Turno " + t.tabellone.turno + " di " + t.tabellone.turni;
    t.tabellone.sfide.forEach((r, k) => r.forEach((s) => {
      if (s.vincitore && !s.bye) eventi.push({ giocatore: nick(s.vincitore), tentativo: "batte " + nick(s.vincitore === s.a ? s.b : s.a) + " al turno " + (k + 1) + (s.motivo ? " (" + s.motivo + ")" : ""), t: s.scade || 0 });
    }));
  }
  eventi.sort((a, b) => b.t - a.t);
  return J({ torneo: (t.formato === "eliminazione" ? "Torneo a eliminazione" : "Torneo a punteggio") + " di @" + t.creatoreNick, turno,
    duelli, eventi: eventi.slice(0, 60).map(({ t: _t, ...e }) => e), finita: t.stato === "concluso", stato: t.stato, ...(t.risultato ? { risultato: t.risultato } : {}) });
}
