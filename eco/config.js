// Economia, tornei ed espansioni: regole e calcoli PURI (nessuna lettura o scrittura di dati).
// Tutti i numeri qui sono configurazione versionata: cambiano solo salendo di ECO_VERSIONE,
// così un preventivo emesso con regole vecchie viene rifiutato e rifatto (mai addebiti a sorpresa).
export const ECO_VERSIONE = 2;

// ---- tre numeri distinti: monete (spendibili), XP (progressione, non scende mai), rating classificata (duelli)
export const RATING_INIZIALE = 1000, RATING_MIN = 100, RATING_MAX = 3000;
export const MONETE_MAX = 10000000;

// ---- espansioni di SUREKSI
export const TAGLIE = { piccolo: 5, medio: 10, grande: 20 };
export const PREZZI_ESPANSIONI = { piccolo: 150, medio: 280, grande: 500 }; // monete, bozza: l'admin può cambiarli prima di pubblicare
export const PREZZO_MIN = 10, PREZZO_MAX = 5000;

// ---- XP e monete di una partita risolta (formula attuale del motore: tentativi × indizi)
const MONETE = [
  [32, 28, 26, 24, 20],
  [30, 27, 25, 23, 20],
  [28, 26, 24, 22, 20],
  [26, 24, 23, 21, 20],
  [24, 23, 22, 21, 20],
  [22, 22, 21, 20, 20],
];
export function moneteDiPartita(tentativi, indizi, extraSvelati = 0) {
  const n = Math.floor(tentativi), i = Math.floor(indizi);
  if (!(n >= 1 && n <= 500) || !(i >= 1 && i <= 5)) return 0;
  const riga = n === 1 ? 0 : n === 2 ? 1 : n <= 5 ? 2 : n <= 10 ? 3 : n <= 20 ? 4 : 5;
  const m = MONETE[riga][i - 1];
  return extraSvelati > 0 ? Math.ceil(m / 2) : m;
}
// XP: base 100 al primo tentativo con un indizio, diminuisce senza mai salire con tentativi e indizi.
export function xpDiPartita(tentativi, indizi) {
  const n = Math.floor(tentativi), i = Math.floor(indizi);
  if (!(n >= 1 && n <= 500) || !(i >= 1 && i <= 5)) return 0;
  const base = 100 - 15 * (i - 1) - Math.min(30, 3 * (n - 1));
  return Math.max(30, base);
}
// tetto di monete ripetibili al giorno dalle sole partite (le missioni hanno il loro): contro farming
export const TETTO_MONETE_PARTITE_GIORNO = 600;
export const TETTO_PARTITE_GIORNO = 60;

// ---- rating classificata: Elo, K=32 nei primi 10 duelli classificati, K=20 dopo
export function kElo(duelliGiocati) { return duelliGiocati < 10 ? 32 : 20; }
export function nuovoRating(rVincitore, rPerdente, duelliVincitore, duelliPerdente) {
  const atteso = 1 / (1 + Math.pow(10, (rPerdente - rVincitore) / 400));
  const dv = Math.round(kElo(duelliVincitore) * (1 - atteso));
  const dp = Math.round(kElo(duelliPerdente) * (1 - atteso));
  const vincitore = Math.min(RATING_MAX, rVincitore + dv);
  const perdente = Math.max(RATING_MIN, rPerdente - dp);
  return {
    vincitore, perdente,
    deltaVincitore: vincitore - rVincitore, deltaPerdente: perdente - rPerdente,
  };
}

// ---- tornei online
export const FORMATI = ["punteggio", "eliminazione"];
export const VISIBILITA = ["pubblico", "party"];
// capienze consentite: scelte solo fra queste; il server rifiuta ogni altro valore
export const CAPIENZE = {
  pubblico: { punteggio: [8, 16, 32, 64], eliminazione: [8, 16, 32] },
  party: { punteggio: [4, 6, 8], eliminazione: [4, 8] },
};
export const COSTO_CREAZIONE = {
  pubblico: { punteggio: { 8: 200, 16: 250, 32: 350, 64: 500 }, eliminazione: { 8: 200, 16: 250, 32: 350 } },
  party: { punteggio: { 4: 0, 6: 0, 8: 0 }, eliminazione: { 4: 0, 8: 0 } },
};
export const QUOTA_INGRESSO = {
  pubblico: { punteggio: { 8: 20, 16: 100, 32: 25, 64: 25 }, eliminazione: { 8: 25, 16: 100, 32: 30 } },
  party: { punteggio: { 4: 0, 6: 0, 8: 0 }, eliminazione: { 4: 0, 8: 0 } },
};
export const COMMISSIONE_PERCENTUALE = 10; // trattenuta del sistema sulle quote (è un pozzo di monete)
export const MINIMO_PARTENZA = { punteggio: 4, eliminazione: 4 };
export const ISCRIZIONI_ORE = 24; // oltre, il torneo parte con i presenti (se almeno il minimo) o viene annullato e rimborsato
export const NONCE_SCADENZA_MS = 120000;
export const ENIGMI_PUNTEGGIO = 5; // enigmi uguali per tutti
export const SECONDI_ENIGMA = 120; // tempo massimo per ogni enigma
export const SECONDI_PAUSA = 0; // fra un enigma e l'altro non c'è pausa obbligata
export const SECONDI_RICONNESSIONE = 45; // senza notizie per tanto = abbandono se il turno è in corso
export const SPAREGGI_MAX = 3;

export const PREMIATI = {
  punteggio: { 8: 3, 16: 3, 32: 5, 64: 8, 4: 1, 6: 2 },
  eliminazione: { 8: 4, 16: 4, 32: 4, 4: 2 },
};
const RIPARTIZIONI = {
  1: [100], 2: [65, 35], 3: [50, 30, 20], 4: [50, 30, 10, 10],
  5: [35, 25, 18, 12, 10], 8: [30, 20, 14, 10, 8, 7, 6, 5],
};

export function capienzaValida(visibilita, formato, capienza) {
  const v = CAPIENZE[visibilita], f = v && v[formato];
  return !!f && f.includes(Math.floor(capienza));
}
export function regolePubbliche() {
  const out = { costoCreazione: COSTO_CREAZIONE, quotaIngresso: QUOTA_INGRESSO, commissionePercentuale: COMMISSIONE_PERCENTUALE, premiati: PREMIATI, capienze: CAPIENZE };
  return out;
}
export function montepremiDa(quote) {
  // montepremi = quote raccolte meno commissione (arrotondata per difetto: il resto resta al sistema)
  return Math.floor((quote * (100 - COMMISSIONE_PERCENTUALE)) / 100);
}
export function ripartizione(formato, capienza, montepremi) {
  const n = (PREMIATI[formato] || {})[capienza] || 0;
  const perc = RIPARTIZIONI[n] || [];
  const quote = perc.map((p) => Math.floor((montepremi * p) / 100));
  let resto = montepremi - quote.reduce((a, b) => a + b, 0);
  if (quote.length) quote[0] += resto; // il resto dell'arrotondamento va al primo
  return quote;
}
export function preventivoTorneo(visibilita, formato, capienza, ingressoLibero = false) {
  if (!VISIBILITA.includes(visibilita) || !FORMATI.includes(formato) || !capienzaValida(visibilita, formato, capienza)) return null;
  const cap = Math.floor(capienza);
  const costo = COSTO_CREAZIONE[visibilita][formato][cap];
  const quota = ingressoLibero ? 0 : QUOTA_INGRESSO[visibilita][formato][cap];
  const pubblico = visibilita === "pubblico";
  const montepremi = pubblico ? montepremiDa(quota * cap) : 0;
  const premi = montepremi > 0 ? ripartizione(formato, cap, montepremi) : [];
  return { visibilita, formato, capienza: cap, costo, quota, montepremi, premiati: premi.length, premi, commissione: pubblico ? quota * cap - montepremi : 0, versione: ECO_VERSIONE };
}

// ---- classifica a punteggio con pari merito
// giocatori: [{id, punti, risolti, tempo, ordine}] -> [{id, posizione, ...}] (posizione uguale = pari merito)
export function classificaPunteggio(giocatori) {
  const v = [...giocatori].sort((a, b) => b.punti - a.punti || b.risolti - a.risolti || a.tempo - b.tempo || a.ordine - b.ordine);
  let pos = 0, prec = null;
  return v.map((g, i) => {
    const uguale = prec && prec.punti === g.punti && prec.risolti === g.risolti && prec.tempo === g.tempo;
    if (!uguale) pos = i + 1;
    prec = g;
    return { ...g, posizione: pos };
  });
}
// Distribuisce i premi: chi pareggia divide la somma dei premi delle posizioni che occupa;
// il resto della divisione va a chi si è iscritto prima. Somma sempre uguale al montepremi assegnato.
export function distribuisciPremi(classifica, premi) {
  const out = {};
  let i = 0;
  while (i < classifica.length) {
    let j = i;
    while (j + 1 < classifica.length && classifica[j + 1].posizione === classifica[i].posizione) j++;
    const gruppo = classifica.slice(i, j + 1);
    let somma = 0;
    for (let k = i; k <= j; k++) somma += premi[k] || 0;
    if (somma > 0) {
      const parte = Math.floor(somma / gruppo.length);
      let resto = somma - parte * gruppo.length;
      const perOrdine = [...gruppo].sort((a, b) => a.ordine - b.ordine);
      for (const g of perOrdine) { out[g.id] = parte + (resto > 0 ? 1 : 0); if (resto > 0) resto--; }
    }
    i = j + 1;
  }
  return out;
}

// ---- punteggio di un enigma in un torneo a punteggio (uguale per tutti)
export function puntiEnigmaTorneo(risolto, indizi, secondi) {
  if (!risolto) return 0;
  const i = Math.max(1, Math.min(5, Math.floor(indizi)));
  return Math.max(20, 100 - 15 * (i - 1)) + (secondi < 60 ? 10 : 0);
}

// ---- tabellone a eliminazione: potenza di due, byte ai primi se i presenti non bastano
export function potenzaDiDue(n) { let p = 1; while (p < n) p *= 2; return p; }
// ordine delle teste di serie: 1 contro l'ultima, ecc. (i sorteggiati arrivano già mescolati dal server)
export function generaTabellone(ids) {
  const dim = potenzaDiDue(Math.max(2, ids.length));
  const slot = [...ids];
  while (slot.length < dim) slot.push(null); // bye
  // abbinamenti classici: i bye sono distribuiti in modo che nessuno ne abbia due
  const ordine = [0];
  while (ordine.length < dim) { const m = ordine.length * 2; const n = []; for (const x of ordine) { n.push(x); n.push(m - 1 - x); } ordine.length = 0; ordine.push(...n); }
  const turno1 = [];
  for (let i = 0; i < dim; i += 2) turno1.push({ a: slot[ordine[i]], b: slot[ordine[i + 1]] });
  return { dimensione: dim, turni: Math.log2(dim), turno1 };
}

// ---- nonce (preventivo con scadenza breve): firmato con HMAC, valore e scadenza dentro
const enc = new TextEncoder();
const b64 = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
async function chiave(segreto) { return crypto.subtle.importKey("raw", enc.encode("eco-nonce:" + segreto), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]); }
export async function firma(segreto, carico) {
  const corpo = b64(enc.encode(JSON.stringify(carico)));
  const f = b64(await crypto.subtle.sign("HMAC", await chiave(segreto), enc.encode(corpo)));
  return corpo + "." + f;
}
export async function verifica(segreto, nonce) {
  const t = String(nonce || ""), i = t.indexOf(".");
  if (i < 1) return null;
  const corpo = t.slice(0, i), f = t.slice(i + 1);
  const atteso = b64(await crypto.subtle.sign("HMAC", await chiave(segreto), enc.encode(corpo)));
  if (atteso.length !== f.length) return null;
  let diff = 0; for (let k = 0; k < atteso.length; k++) diff |= atteso.charCodeAt(k) ^ f.charCodeAt(k);
  if (diff !== 0) return null;
  try { return JSON.parse(atob(corpo.replace(/-/g, "+").replace(/_/g, "/"))); } catch (e) { return null; }
}

// ---- confronto di risposte: accetta maiuscole, accenti e spazi; non fa correzione di refusi (lo decide il server, non il client)
export function normalizza(t) {
  return String(t == null ? "" : t).toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, " ").trim();
}

// Premi effettivi: i premiati non sono mai più dei partecipanti; con meno partecipanti si usa la ripartizione più corta
export function premiEffettivi(formato, capienza, partecipanti, montepremi) {
  const previsti = (PREMIATI[formato] || {})[capienza] || 0;
  let n = Math.min(previsti, partecipanti);
  while (n > 0 && !RIPARTIZIONI[n]) n--;
  if (n <= 0 || montepremi <= 0) return [];
  const quote = RIPARTIZIONI[n].map((p) => Math.floor((montepremi * p) / 100));
  quote[0] += montepremi - quote.reduce((a, b) => a + b, 0);
  return quote;
}

// ---- movimenti dell'app oltre alle partite (dicembre 2026)
// fisso: l'importo lo decide il server · tetto: il telefono lo indica, il server lo limita · ogni voce ha un massimo al giorno
// unaVolta: una sola volta in assoluto · perChiave: una volta per «rif» (es. livello 12, missione del giorno)
export const VOCI = {
  "tutorial": { tipo: "fisso", monete: 20, unaVolta: true },
  "party-fine": { tipo: "fisso", monete: 30, volteGiorno: 3 },
  "duello-loki": { tipo: "fisso", monete: 15, volteGiorno: 10 },
  "video": { tipo: "fisso", monete: 25, volteGiorno: 5 },
  "enigma-personale": { tipo: "fisso", monete: 40, volteGiorno: 1 },
  "accesso": { tipo: "accesso" }, // calendario dei 7 giorni: lo conta il server
  "daily-bonus": { tipo: "fisso", monete: 40, volteGiorno: 1 },
  "livello": { tipo: "tetto", max: 30, perChiave: true, giornoMax: 300 },
  "lampo": { tipo: "tetto", max: 60, giornoMax: 300 },
  "ipotesi": { tipo: "tetto", max: 40, giornoMax: 200 },
  "filo": { tipo: "tetto", max: 120, giornoMax: 300 },
  "detective": { tipo: "tetto", max: 100, giornoMax: 300 },
  "prova": { tipo: "tetto", max: 100, volteGiorno: 1 },
  "minigioco": { tipo: "tetto", max: 60, giornoMax: 300 },
  "avventura": { tipo: "tetto", max: 30, giornoMax: 300 },
  "missione": { tipo: "fisso", monete: 20, perChiave: true, giornoMax: 60 },
  "stagione": { tipo: "tetto", max: 1000, perChiave: true, giornoMax: 3000 },
  "loki": { tipo: "tetto", max: 100, unaVolta: true },
};
export const PREMI_ACCESSO = [10, 15, 20, 25, 30, 40, 50];
export const TETTO_GUADAGNI_GIORNO = 2000; // somma di tutte le voci a tetto/fisse in un giorno
export const SPESA_MAX = 5000;
export const RUOTA = [
  { nome: "20 monete", peso: 30, monete: 20 }, { nome: "1 gettone", peso: 18, gettoni: 1 }, { nome: "50 monete", peso: 18, monete: 50 },
  { nome: "1 scudo", peso: 12, scudi: 1 }, { nome: "100 monete", peso: 10, monete: 100 }, { nome: "3 gettoni", peso: 7, gettoni: 3 },
  { nome: "300 monete", peso: 4, monete: 300 }, { nome: "Cornice Galassia", peso: 1, oggetto: "galassia", oppureMonete: 500 },
];
export const COSTO_RUOTA = 50;
export const FORZIERE = [
  { nome: "40 monete", peso: 40, monete: 40 }, { nome: "80 monete", peso: 25, monete: 80 }, { nome: "2 gettoni", peso: 18, gettoni: 2 },
  { nome: "1 scudo", peso: 12, scudi: 1 }, { nome: "150 monete", peso: 5, monete: 150 },
];
export function estrai(lista, casuale) {
  const tot = lista.reduce((s, x) => s + x.peso, 0);
  let r = Math.floor(casuale * tot);
  for (let i = 0; i < lista.length; i++) { r -= lista[i].peso; if (r < 0) return i; }
  return 0;
}

// ---- parlare con SUREKSI dal gioco (dicembre 2026): serve il pass di stagione, poi messaggi o tempo
export const STAGIONE_INIZIO = "2026-11-30", STAGIONE_GIORNI = 28; // come l'app
export function stagioneDi(ora) {
  const g = new Date(ora).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  const giorni = Math.floor((Date.parse(g + "T00:00:00Z") - Date.parse(STAGIONE_INIZIO + "T00:00:00Z")) / 86400000);
  const n = Math.max(0, Math.floor(giorni / STAGIONE_GIORNI)) + 1;
  const fine = Date.parse(STAGIONE_INIZIO + "T00:00:00Z") + n * STAGIONE_GIORNI * 86400000;
  return { n, fine };
}
export const AETHRA_OFFERTE = {
  // prezzi in monete (cambio di riferimento: circa 1.000 monete = 1 €); il prezzo in euro è quello dell'App Store
  "pass": { tipo: "pass", monete: 3000, crediti: 30, euro: "2,99 €", nome: "Pass SUREKSI di stagione (con 30 messaggi)" },
  "crediti-60": { tipo: "crediti", monete: 2000, crediti: 60, euro: "1,99 €", nome: "60 messaggi" },
  "crediti-150": { tipo: "crediti", monete: 4000, crediti: 150, euro: "3,99 €", nome: "150 messaggi" },
  "tempo-7": { tipo: "tempo", monete: 3000, giorni: 7, euro: "2,99 €", nome: "7 giorni senza limiti" },
  "tempo-28": { tipo: "tempo", monete: 7000, giorni: 28, euro: "6,99 €", nome: "28 giorni senza limiti" },
};
export const AETHRA_PLUS_TETTO_GIORNO = 50;
export const AETHRA_TETTO_GIORNO = 200; // anche «senza limiti» ha un tetto di sicurezza al giorno

// ---- acquisti con soldi veri (App Store): prodotti da creare in App Store Connect con questi ID
export const PRODOTTO_PLUS = "affinity_plus_mensile";
export const PRODOTTI_APPSTORE = {
  [PRODOTTO_PLUS]: { plus: true },
  "monete_1000": { monete: 1000, euro: "0,99 €" },
  "monete_3300": { monete: 3300, euro: "2,99 €" },
  "monete_6000": { monete: 6000, euro: "4,99 €" },
  "monete_13000": { monete: 13000, euro: "9,99 €" },
  "aethra_pass": { aethra: "pass", euro: "2,99 €" },
  "aethra_60": { aethra: "crediti-60", euro: "1,99 €" },
  "aethra_150": { aethra: "crediti-150", euro: "3,99 €" },
  "aethra_7g": { aethra: "tempo-7", euro: "2,99 €" },
  "aethra_28g": { aethra: "tempo-28", euro: "6,99 €" },
};
