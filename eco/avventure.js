import { TAGLIE, PREZZI_ESPANSIONI, PREZZO_MIN, PREZZO_MAX } from './config.js';

const testo = (v, max) => (typeof v === 'string' ? v : '').replace(/[<>\u0000-\u001f]/g, ' ').trim().slice(0, max);
const norma = v => String(v ?? '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9 ]/g, ' ').replace(/\s+/g, ' ').trim();
const qk = id => 'q:' + String(Number(id.slice(7))).padStart(9, '0');
const scene = ['osservatorio', 'atlante', 'avventura', 'lanterne', 'cittadella', 'castello', 'anfiteatro', 'orizzonte'];
const errore = messaggio => ({ errore: messaggio, status: 400 });

export function preparaProgetto(dati) {
  if (!dati || typeof dati !== 'object') return errore('Incolla un progetto JSON.');
  const taglia = String(dati.taglia || 'medio'), n = TAGLIE[taglia];
  if (!n || !Array.isArray(dati.tappe) || dati.tappe.length !== n) return errore('La taglia richiede esattamente 5, 10 o 20 tappe.');
  if (!Array.isArray(dati.capitoli) || dati.capitoli.length !== n / 5) return errore('Prevedi un capitolo ogni cinque tappe.');
  const titolo = testo(dati.titolo, 60), prologo = testo(dati.prologo, 600), epilogo = testo(dati.epilogo || dati.tappe.at(-1)?.scena_dopo, 600);
  if (titolo.length < 3 || !prologo || !epilogo) return errore('Servono titolo, prologo ed epilogo.');
  const prezzo = dati.prezzoMonete ?? dati.economia?.prezzo_base_attuale_in_monete ?? PREZZI_ESPANSIONI[taglia];
  if (!Number.isInteger(prezzo) || prezzo < PREZZO_MIN || prezzo > PREZZO_MAX) return errore('Prezzo in monete non valido.');
  const tappe = [], ids = new Set(), parole = new Set();
  for (const [i, t] of dati.tappe.entries()) {
    if (!t || typeof t !== 'object') return errore('Tappa non valida.');
    const id = testo(t.id_editoriale || t.id || String(i + 1), 40), parola = testo(t.parola, 60).toLowerCase();
    const indizi = Array.isArray(t.indizi) ? t.indizi.map(v => testo(v, 220)) : [];
    if (!id || ids.has(id) || parola.length < 2 || parole.has(norma(parola))) return errore('Ogni tappa deve avere un identificativo e una soluzione distinti.');
    if (indizi.length !== 5 || indizi.some(v => !v)) return errore('Ogni enigma richiede cinque indizi completi.');
    if (indizi.some(v => (' ' + norma(v) + ' ').includes(' ' + norma(parola) + ' '))) return errore('Un indizio contiene la soluzione: ' + id);
    const prima = testo(t.scena_prima ?? t.prima, 400), dopo = testo(t.scena_dopo ?? t.dopo, 400);
    if (!prima || !dopo || !testo(t.titolo, 80)) return errore('Completa titolo e scene di ogni tappa.');
    ids.add(id); parole.add(norma(parola));
    tappe.push({ id, titolo: testo(t.titolo, 80), prima, dopo, parola, indizi,
      difficolta: ['easy', 'normal', 'hard', 'expert'].includes(t.difficolta || t.difficolta_proposta) ? (t.difficolta || t.difficolta_proposta) : 'normal',
      forme: [...new Set((Array.isArray(t.forme || t.forme_da_valutare) ? (t.forme || t.forme_da_valutare) : []).map(v => testo(v, 60).toLowerCase()).filter(Boolean))].slice(0, 8),
      definizione: testo(t.definizione || indizi.at(-1), 300) });
  }
  const assegnate = new Set(), capitoli = [];
  for (const c of dati.capitoli) {
    if (!c || !testo(c.titolo, 80) || !Array.isArray(c.tappe) || c.tappe.length !== 5) return errore('Ogni capitolo deve contenere cinque tappe e un titolo.');
    const elenco = c.tappe.map(String);
    if (new Set(elenco).size !== elenco.length) return errore('Un capitolo contiene tappe duplicate.');
    if (elenco.some(id => !ids.has(id) || assegnate.has(id))) return errore('Controlla le tappe dei capitoli: mancano riferimenti o ci sono duplicati.');
    elenco.forEach(id => assegnate.add(id));
    capitoli.push({ titolo: testo(c.titolo, 80), introduzione: testo(c.introduzione, 400), conclusione: testo(c.conclusione, 400), tappe: elenco });
  }
  if (assegnate.size !== n) return errore('Tutte le tappe devono appartenere a un capitolo.');
  const perId = new Map(tappe.map(t => [t.id, t]));
  return { titolo, taglia, prezzoMonete: prezzo, tema: testo(dati.tema || titolo, 200), descrizione: testo(dati.descrizione || dati.obiettivo, 300),
    scena: scene.includes(dati.scena) ? dati.scena : 'osservatorio', prologo, epilogo, capitoli,
    premio: testo(dati.premio || dati.economia?.ricompensa_proposta || 'Costellazione di ' + titolo, 100),
    tappe: capitoli.flatMap(c => c.tappe.map(id => perId.get(id))) };
}

export async function importaProgetto(st, dati, chi, ora) {
  const p = preparaProgetto(dati);
  if (p.errore) return p;
  const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(JSON.stringify(p))))].map(v => v.toString(16).padStart(2, '0')).join('');
  return st.transaction(async txn => {
    const gia = await txn.get('avv-import:' + hash);
    if (gia) return { ok: true, gia: true, id: gia, pacchetto: await txn.get('pk:' + gia) };
    const num = ((await txn.get('pkN')) || 0) + 1, id = 'esp-' + num;
    let qn = (await txn.get('qN')) || 0;
    const mappa = new Map(), enigmi = [], tappe = [];
    for (const t of p.tappe) {
      const eid = 'aehtra-' + (++qn);
      mappa.set(t.id, eid); enigmi.push(eid);
      await txn.put(qk(eid), { id: eid, parola: t.parola, indizi: t.indizi, forme: t.forme,
        definizione: t.definizione, difficolta: t.difficolta, stato: 'nuovo', autore: chi,
        categoria: p.tema, perEspansione: id, creato: new Date(ora).toISOString() });
      await txn.put('ris:' + eid, { dest: 'espansioni' });
      await txn.put('pa:' + eid, id);
      tappe.push({ enigma: eid, titolo: t.titolo, prima: t.prima, dopo: t.dopo });
    }
    const avventura = { versione: 1, scena: p.scena, prologo: p.prologo, epilogo: p.epilogo, premio: p.premio,
      capitoli: p.capitoli.map(c => ({ ...c, tappe: c.tappe.map(x => mappa.get(x)) })), tappe };
    const pacchetto = { id, taglia: p.taglia, titolo: p.titolo, tema: p.tema, descrizione: p.descrizione,
      prezzoMonete: p.prezzoMonete, stato: 'bozza', enigmi, avventura,
      versione: 1, manuale: true, creato: new Date(ora).toISOString(),
      audit: [{ t: new Date(ora).toISOString(), chi, azione: 'importata avventura da revisionare' }] };
    await txn.put('pk:' + id, pacchetto); await txn.put('pkN', num);
    await txn.put('qN', qn); await txn.put('qData', new Date(ora).toISOString());
    await txn.put('avv-import:' + hash, id);
    return { ok: true, id, pacchetto };
  });
}

export function validaPercorso(avventura, enigmi) {
  if (!avventura || avventura.versione !== 1 || !scene.includes(avventura.scena) || !Array.isArray(avventura.tappe) || !Array.isArray(avventura.capitoli)) return false;
  const stringa = (v, max) => typeof v === 'string' && v.trim().length > 0 && v.length <= max;
  if (!stringa(avventura.prologo, 600) || !stringa(avventura.epilogo, 600) || !stringa(avventura.premio, 100)) return false;
  if (!avventura.tappe.every(t => t && stringa(t.enigma, 60) && stringa(t.titolo, 80) && stringa(t.prima, 400) && stringa(t.dopo, 400))) return false;
  if (!avventura.capitoli.every(c => c && stringa(c.titolo, 80) && [c.introduzione, c.conclusione].every(v => v == null || typeof v === 'string' && v.length <= 400) && Array.isArray(c.tappe) && c.tappe.length === 5)) return false;
  const ids = avventura.tappe.map(t => t.enigma);
  return ids.length === enigmi.length && new Set(ids).size === ids.length && ids.every(id => enigmi.includes(id)) &&
    JSON.stringify(avventura.capitoli.flatMap(c => c.tappe)) === JSON.stringify(ids) && JSON.stringify(avventura).length <= 40000;
}

export async function progresso(st, uid, id) {
  return (await st.get('avv:' + uid + ':' + id)) || { esplorate: [], risolte: [], premio: false };
}

export async function registraTappa(cx, b) {
  const { st, uid, ora } = cx, id = String(b.id || '');
  const utente = await st.get('u:' + uid);
  if (b.account && b.account !== utente?.codice) return Response.json({ errore: 'Il progresso appartiene a un altro account.' }, { status: 403 });
  const possiede = !!await st.get('own:' + uid + ':' + id);
  if (!possiede && b.demo !== true) return Response.json({ errore: 'Acquista l’espansione per registrarne il percorso.' }, { status: 403 });
  let enigma, avventura, titolo;
  if (possiede) {
    const c = await cx.rac('espansione-contenuto?id=' + encodeURIComponent(id));
    avventura = c.avventura; titolo = c.titolo;
    if (avventura) enigma = (c.enigmi || []).find(e => e.id === b.enigma);
  } else {
    const { vista } = await cx.rac('espansione?id=' + encodeURIComponent(id));
    if (vista?.stato === 'pronto' && vista.demo?.id === b.enigma) enigma = vista.demo;
  }
  if (!enigma) return Response.json({ errore: 'Tappa non trovata.' }, { status: 404 });
  const risolta = b.risolta === true;
  if (risolta && ![enigma.parola, ...(enigma.forme || [])].some(v => norma(v) === norma(b.parola))) return Response.json({ errore: 'Soluzione non confermata.' }, { status: 409 });
  const risultato = await st.transaction(async txn => {
    const p = await progresso(txn, uid, id);
    if (!p.esplorate.includes(enigma.id) || risolta && !p.risolte.includes(enigma.id)) p.aggiornato = new Date(ora).toISOString();
    p.esplorate = [...new Set([...p.esplorate, enigma.id])];
    if (risolta) p.risolte = [...new Set([...p.risolte, enigma.id])];
    if (!p.premio && avventura && avventura.tappe.every(t => p.esplorate.includes(t.enigma))) {
      p.premio = true;
      p.memoria = { id, titolo, nome: avventura.premio, scena: avventura.scena, quando: new Date(ora).toISOString() };
      await txn.put('avv-premio:' + uid + ':' + id, p.memoria);
    }
    await txn.put('avv:' + uid + ':' + id, p);
    return p;
  });
  return Response.json({ ok: true, progresso: risultato });
}


export async function modificaEnigma(st, b, chi, ora) {
  return st.transaction(async txn => {
    const p = await txn.get('pk:' + String(b.pacchetto || ''));
    if (!p?.avventura || p.stato !== 'bozza' || !p.enigmi.includes(b.id)) return { errore: 'Si modificano solo enigmi appartenenti a questa avventura in bozza.', status: 409 };
    const v = await txn.get(qk(b.id));
    if (!v) return { errore: 'Enigma non trovato.', status: 404 };
    const progetto = preparaProgetto({ titolo: p.titolo, taglia: p.taglia, prezzoMonete: p.prezzoMonete,
      prologo: p.avventura.prologo, epilogo: p.avventura.epilogo,
      capitoli: p.avventura.capitoli,
      tappe: await Promise.all(p.enigmi.map(async id => {
        const q = id === b.id ? b : await txn.get(qk(id));
        const t = p.avventura.tappe.find(t => t.enigma === id);
        return { ...q, id_editoriale: id, titolo: t.titolo, scena_prima: t.prima, scena_dopo: t.dopo };
      })) });
    if (progetto.errore) return progetto;
    const t = progetto.tappe.find(t => t.id === b.id);
    Object.assign(v, { parola: t.parola, indizi: t.indizi, forme: t.forme, definizione: t.definizione,
      difficolta: t.difficolta, stato: 'nuovo', revisionato: new Date(ora).toISOString() });
    await txn.put(qk(b.id), v);
    p.versione++; p.audit.push({ t: new Date(ora).toISOString(), chi, azione: 'modificato enigma da revisionare', enigma: b.id });
    await txn.put('pk:' + p.id, p);
    return { ok: true };
  });
}
