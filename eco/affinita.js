// Unità del risultato: centesimi di punto percentuale. Il 100% è gestito
// separatamente con le forme esatte, prima di consultare questa scala.
export function centesimi(contesto, relazione, categoria, semantica, neurale) {
  const totale = 30 * contesto + 30 * relazione + 25 * categoria + 10 * semantica + 5 * neurale;
  return Math.min(9999, Math.max(0, Math.round(totale)));
}

// Impostare solo come segreto Worker. Un valore non valido lascia attivo il
// funzionamento precedente finché il passaggio non viene verificato.
export function taraturaPrivata(env) {
  const campi = env.AFFINITY_TARATURA_PRIVATA?.split(",").map(x=>Number(x.trim()));
  if (campi?.length !== 5 || campi.some(x=>!Number.isFinite(x) || x <= 0) ||
      Math.abs(campi.reduce((a,b)=>a+b,0)-100) > 1e-8 ||
      campi.join(",") === "30,30,25,10,5") return null;
  return campi;
}

export const percorsoDati = '/apps/gioco/assets/dati/';

export function indicizza(vocabolario, extra, base, extraVettori) {
  const parole = [...vocabolario.split('\n'), ...extra];
  const dimensioni = 300;
  const vettori = new Int8Array(base.length + extraVettori.length);
  vettori.set(base);
  vettori.set(extraVettori, base.length);
  if (vettori.length !== parole.length * dimensioni) throw Error('Vocabolario e vettori incompatibili');
  const indice = new Map(parole.map((p, i) => [p, i]));
  const norme = new Float64Array(parole.length);
  for (let i = 0; i < parole.length; i++) {
    let norma = 0;
    for (let k = i * dimensioni; k < (i + 1) * dimensioni; k++) norma += vettori[k] * vettori[k];
    norme[i] = Math.sqrt(norma);
  }
  return { indice, norme, vettori, dimensioni };
}

function valutaCoppia(modello, target, ipotesi, segnali, privata) {
  const { norme, vettori, dimensioni } = modello;
  let neurale = 0;
  if (norme[target] && norme[ipotesi]) {
    let dot = 0;
    const a = ipotesi * dimensioni, b = target * dimensioni;
    for (let k = 0; k < dimensioni; k++) dot += vettori[a + k] * vettori[b + k];
    neurale = 100 * Math.max(0, Math.min(1, dot / (norme[target] * norme[ipotesi])));
  }
  const componenti = [segnali & 255, (segnali >>> 8) & 255, (segnali >>> 16) & 255, segnali >>> 24, neurale];
  if (!privata) return centesimi(...componenti);
  return Math.min(9999, Math.max(0, Math.round(componenti.reduce((n,x,i)=>n+x*privata[i],0))));
}

export function rigaPercentuali(modello, parola, evidenze) {
  const target = modello.indice.get(parola);
  if (target === undefined) return null;
  const riga = new Uint16Array(modello.norme.length);
  const pesi = new Uint32Array(riga.length);
  for (let i = 0; i < evidenze.length; i += 2) pesi[evidenze[i]] = evidenze[i + 1];
  for (let i = 0; i < riga.length; i++) riga[i] = valutaCoppia(modello, target, i, pesi[i]);
  return riga;
}

async function asset(env, path) {
  const r = await env.ASSETS.fetch(new Request(new URL(path, 'https://affinity.invalid')));
  if (!r.ok) throw Error('Dati del modello non disponibili');
  return r;
}

const modelli = new WeakMap();
function carica(env) {
  if (modelli.has(env.ASSETS)) return modelli.get(env.ASSETS);
  const richiesta = (async () => {
    const [voc, extra, vet, supplemento, versione] = await Promise.all([
      asset(env, percorsoDati + 'vocabolario.txt').then(r => r.text()),
      asset(env, '/data/affinita/extra.json').then(r => r.json()),
      asset(env, percorsoDati + 'vettori.bin').then(r => r.arrayBuffer()),
      asset(env, '/data/affinita/vettori-extra.bin').then(r => r.arrayBuffer()),
      asset(env, '/data/affinita/versione.json').then(r => r.json()),
    ]);
    return { modello: indicizza(voc, extra, new Int8Array(vet), new Int8Array(supplemento)), firma: versione.firma, frammenti: new Map() };
  })().catch(e => { modelli.delete(env.ASSETS); throw e; });
  modelli.set(env.ASSETS, richiesta);
  return richiesta;
}

async function evidenzePer(env, archivio, id, parola) {
  const shard = id % 64;
  if (!archivio.frammenti.has(shard)) {
    const file = await asset(env, '/data/affinita/' + shard + '.gz');
    const blob = new Uint8Array(await file.arrayBuffer());
    const raw = new Response(blob);
    const json = blob[0] === 31 && blob[1] === 139 ? new Response(raw.body.pipeThrough(new DecompressionStream('gzip'))) : raw;
    const dati = await json.json();
    if (archivio.frammenti.size >= 4) archivio.frammenti.delete(archivio.frammenti.keys().next().value);
    archivio.frammenti.set(shard, dati);
  }
  return archivio.frammenti.get(shard)[parola] || [];
}

// I tornei tengono la soluzione sul server e restituiscono solo la percentuale del tentativo.
export async function percentualeTorneo(env, parola, tentativo, {obbligatoria = false} = {}) {
  try {
    const archivio = await carica(env);
    const a = archivio.modello.indice.get(parola), b = archivio.modello.indice.get(tentativo);
    if (a === undefined || b === undefined) return null;
    const riga = await evidenzePer(env, archivio, a, parola);
    let segnali = 0;
    for (let i = 0; i < riga.length; i += 2) if (riga[i] === b) { segnali = riga[i + 1]; break; }
    return valutaCoppia(archivio.modello, a, b, segnali, taraturaPrivata(env)) / 100;
  } catch (errore) {
    if (obbligatoria) throw errore;
    return null;
  }
}

export async function percentualiHttp(req, env) {
  if (req.method !== 'GET') return new Response(null, {status: 405});
  const url = new URL(req.url);
  const parola = (url.searchParams.get('parola') || '').trim().toLowerCase();
  if (!parola || parola.length > 64) return new Response(null, {status: 400});
  try {
    const archivio = await carica(env);
    const id = archivio.modello.indice.get(parola);
    if (id === undefined) return new Response(null, {status: 404});
    const cache = globalThis.caches?.default;
    const chiave = new Request(new URL('/api/affinita/riga/v1/' + archivio.firma + '/' + encodeURIComponent(parola), url.origin));
    const nota = await cache?.match(chiave);
    if (nota) return nota;
    const evidenze = await evidenzePer(env, archivio, id, parola);
    const riga = rigaPercentuali(archivio.modello, parola, evidenze);
    const risposta = new Response(riga.buffer, {headers: {
      'content-type': 'application/octet-stream',
      'x-affinity-vocabolario': archivio.firma,
      'cache-control': 'public, max-age=86400',
    }});
    if (cache) await cache.put(chiave, risposta.clone());
    return risposta;
  } catch {
    return new Response(null, {status: 503, headers: {'retry-after': '30'}});
  }
}
