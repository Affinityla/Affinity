import catalogo from '../apps/gioco/assets/dati/enigmi.json' with { type: 'json' };
import revisione from './revisione_catalogo.json' with { type: 'json' };
import { PREZZI_ESPANSIONI, normalizza } from './config.js';

export const percorsi = catalogo.percorsi;
export const enigmi = new Map([...catalogo.enigmi, ...catalogo.classicaExtra].map(e => [e.id, e]));
const formeClassiche = new Set([...percorsi.solo, ...percorsi.classica].flatMap(id => {
  const e = enigmi.get(id);
  return [e.parola, ...e.forme].map(normalizza);
}));
const testoRisposta = x => typeof x === 'string' ? x.trim().toLowerCase().normalize('NFC').replace(/[’`]/g, "'").replace(/\s+/g,' ') : '';
export function rispostaEsatta(forme, tentativo) {
  const t = testoRisposta(tentativo);
  return t !== '' && forme.some(x => testoRisposta(x) === t);
}
export function soluzioneClassica(e) {
  return [e.parola, ...(e.forme || [])].some(f => formeClassiche.has(normalizza(f)));
}
export function scegliDuello(classica, proposto, esclusi = []) {
  const candidati = classica ? percorsi.classica.filter(id => !esclusi.includes(id)) : percorsi.classificata;
  const lista = candidati.length ? candidati : percorsi.classica;
  return lista.includes(proposto) ? proposto : lista[crypto.getRandomValues(new Uint32Array(1))[0] % lista.length];
}

async function storicoClassico(txn, uid) {
  const prefix = 'mv:' + uid + ':';
  let start = prefix;
  for (;;) {
    const movimenti = await txn.list({ prefix, start, limit: 128 });
    for (const [k, movimento] of movimenti) {
      if (movimento.tipo === 'classica' && movimento.chiave?.startsWith('classica:')) return true;
      start = k + '\u0000';
    }
    if (movimenti.size < 128) return false;
  }
}

async function recuperaPercorso(txn, uid) {
  const chiave = 'percorso:' + uid;
  const salvato = await txn.get(chiave);
  if (salvato) return salvato;
  // Solo i duelli classificati modificano questo rating. Il registro classico
  // documenta la partecipazione, ma non contiene l'ID dell'enigma vinto.
  const classificata = (await txn.get('de:' + uid)) != null;
  const classica = classificata || await storicoClassico(txn, uid);
  const p = { solo: classica ? [...percorsi.solo] : [], vittorie: classificata ? 10 : 0 };
  if (classica) p.preesistente = true;
  await txn.put(chiave, p);
  return p;
}

export async function percorsoUtente(st, uid) {
  return (await st.get('percorso:' + uid)) ?? st.transaction(txn => recuperaPercorso(txn, uid));
}

export async function registraSolo(st, uid, soluzioni) {
  return st.transaction(async txn => {
    const p = await recuperaPercorso(txn, uid);
    const precedenti = p.solo.length;
    for (const id of percorsi.solo.slice(precedenti)) {
      if (!rispostaEsatta(enigmi.get(id).forme, soluzioni?.[id])) break;
      p.solo.push(id);
    }
    if (p.solo.length !== precedenti) await txn.put('percorso:' + uid, p);
    return p;
  });
}
export async function registraVittoria(st, d, uid) {
  if (!d.classica || !d.b || d.a.bot || d.nonVerificata || !percorsi.classica.includes(d.enigma)) return;
  if (d.motivo === "resa" || d.motivo === "abbandono") return;
  if (d.b.bot && !(d.b.rivale && d.a.id === uid && d.a.risolta)) return;
  await st.transaction(async txn => {
    const p = await recuperaPercorso(txn, uid);
    const vinte = p.classicheRisolte || [];
    if (p.vittorie >= 10 || p.solo.length !== 10 || vinte.includes(d.enigma)) return;
    const k = 'vittoria-classica:' + d.codice + ':' + d.t;
    if (await txn.get(k)) return;
    await txn.put(k, true);
    await txn.put('percorso:' + uid, { ...p, classicheRisolte: [...vinte,d.enigma], vittorie: p.vittorie + 1 });
  });
}

// Un solo passaggio editoriale. Controlla prima tutte le copie vive: nessun
// acquisto, modifica successiva dell'admin o enigma Daily viene sovrascritto.
export async function applicaRevisione(st, chi, ora) {
  return st.transaction(async txn => {
    const marker = 'editoriale:catalogo-2026-12';
    const gia = await txn.get(marker);
    if (gia) return { ...gia, gia: true };
    const data = new Date(ora).toISOString();
    const daily = new Set([...(await txn.get('dyCoda') || []),
      await txn.get('dy:' + new Date(ora).toLocaleDateString('sv-SE', { timeZone: 'Europe/Rome' }))]);
    const records = new Map();
    const key = id => 'q:' + id.slice(7).padStart(9, '0');
    for (const r of revisione) {
      const v = await txn.get(key(r.id));
      if (!v || v.stato !== 'ok' || v.parola !== r.parola ||
          JSON.stringify(v.indizi) !== JSON.stringify(r.originali) ||
          daily.has(r.id) || await txn.get('ris:' + r.id) || await txn.get('pa:' + r.id)) {
        return { errore: 'Il catalogo è cambiato: ricontrolla ' + r.id + ' (' + r.parola + ').', status: 409 };
      }
      records.set(r.id, v);
    }
    const gruppi = new Map(Object.entries(percorsi.espansioni).map(([nome, ids]) => [nome, [...ids]]));
    for (const ids of gruppi.values()) {
      for (const id of ids) {
        if (await txn.get('pa:' + id) || await txn.get('ris:' + id) || await txn.get('cb:' + id)) {
          return { errore: 'Assegnazione o revisione esistente per ' + id, status: 409 };
        }
      }
    }
    for (const r of revisione) {
      const v = records.get(r.id);
      if (r.forme) v.forme = r.forme;
      if (r.indizi) { v.indizi = r.indizi; v.definizione = r.indizi.at(-1); }
      if (['duplicato', 'revisione'].includes(r.destinazione)) {
        v.stato = 'no';
        v.motivo = r.motivo;
      } else if (r.destinazione === 'torneo-party') {
        await txn.put('ris:' + v.id, { dest: 'torneo-party', chi, t: data });
      } else if (r.destinazione !== 'classica') {
        if (!gruppi.has(r.destinazione)) gruppi.set(r.destinazione, []);
        gruppi.get(r.destinazione).push(v.id);
      }
      await txn.put(key(v.id), { ...v, revisionato: data });
    }
    let num = await txn.get('pkN') || 0;
    for (const [titolo, ids] of gruppi) {
      const id = 'esp-' + (++num), taglia = ids.length === 5 ? 'piccolo' : 'medio';
      for (const eid of ids) {
        if (enigmi.has(eid)) await txn.put('base:' + eid, { ...enigmi.get(eid), stato: 'ok' });
        await txn.put('ris:' + eid, { dest: 'espansioni', espansione: id, chi, t: data });
        await txn.put('pa:' + eid, id);
      }
      await txn.put('pk:' + id, { id, titolo, tema: titolo, taglia, enigmi: ids,
        versione: 1, stato: 'bozza', manuale: true, creato: data, prezzoMonete: PREZZI_ESPANSIONI[taglia],
        audit: [{ chi, t: data, azione: 'Revisione del catalogo' }] });
    }
    await txn.put('pkN', num);
    await txn.put('qVersione', (await txn.get('qVersione') || 0) + 1);
    const risultato = { ok: true, pacchetti: gruppi.size, revisionati: revisione.length };
    await txn.put(marker, risultato);
    return risultato;
  });
}
