// Punto d’ingresso del Worker. Le avventure usano le classi e i dati esistenti
// (stessi nomi dei Durable Object e stessi ID), con rotte editoriali dedicate.
import { percorsoUtente } from './percorsi.js';
import { percentualiHttp, taraturaPrivata } from './affinita.js';
import principale, { Utenti as Account } from '../worker.js';
import { progresso, registraTappa } from './avventure.js';
export { Raccolta, Archivio, Verifica } from '../worker.js';

const admin = new Map([
  ['/api/gestione/avventura-anteprima', ['GET', 'avventura-anteprima']],
  ['/api/gestione/avventura-importa', ['POST', 'avventura-importa']],
  ['/api/gestione/avventura-enigma-modifica', ['POST', 'avventura-enigma-modifica']],
]);
const no = (errore, status) => Response.json({ errore }, { status });

function raccolta(env, percorso, corpo) {
  const headers = { 'x-admin': env.AFFINITY_TOKEN };
  const opzioni = corpo === undefined ? { headers } : { headers, method: 'POST', body: JSON.stringify(corpo) };
  return env.RACCOLTA.get(env.RACCOLTA.idFromName('principale')).fetch(new Request('https://interno/api/eco-int/' + percorso, opzioni));
}

export class Utenti extends Account {
  async fetch(req) {
    const url = new URL(req.url), rotta = url.pathname;
    const editor = admin.get(rotta), tappa = rotta === '/api/acc/espansione-tappa';
    const catalogo = rotta === '/api/acc/espansioni', rimuovi = rotta === '/api/acc/elimina-account';
    if (!editor && !tappa && !catalogo && !rimuovi) return super.fetch(req);
    if (editor && req.method !== editor[0] || tappa && req.method !== 'POST') return no('Metodo non consentito.', 405);
    const sessione = await this.sessione(req);
    if (editor && !sessione?.u.admin) return no('Solo per gli admin.', 403);
    if (!sessione) return no('Accedi di nuovo.', 401);
    const uid = sessione.id, st = this.ctx.storage;
    if (tappa && (await percorsoUtente(st, uid)).solo.length < 10) return no('Completa prima i dieci enigmi in Solo.', 403);
    if (rimuovi) {
      const r = await super.fetch(req);
      if (r.ok) for (const prefix of ['avv:' + uid + ':', 'avv-premio:' + uid + ':']) {
        for (const [k] of await st.list({ prefix })) await st.delete(k);
      }
      return r;
    }
    if (!this.env.AFFINITY_TOKEN) return no('Servizio espansioni non configurato.', 503);
    if (catalogo) {
      // La verifica del possesso resta nel catalogo originale (inclusi i ritirati).
      const r = await super.fetch(req);
      if (!r.ok) return r;
      const lista = await r.json();
      for (const p of lista.pacchetti) {
        if (!p.racconto) continue;
        if (!p.possiede) {
          if (p.demo) p.demoGiocata = (await progresso(st, uid, p.id)).esplorate.includes(p.demo.id);
          continue;
        }
        const c = await raccolta(this.env, 'espansione-contenuto?id=' + encodeURIComponent(p.id));
        if (!c.ok) return no('Percorso temporaneamente non disponibile.', 503);
        p.avventura = (await c.json()).avventura;
        p.progresso = await progresso(st, uid, p.id);
      }
      return Response.json(lista);
    }
    let b;
    if (req.method === 'POST') {
      try { b = await req.json(); } catch { return no('Progetto JSON non valido.', 400); }
      if (!b || typeof b !== 'object' || Array.isArray(b)) return no('Dati non validi.', 400);
    }
    if (editor) {
      const percorso = req.method === 'GET' ? editor[1] + '?id=' + encodeURIComponent(url.searchParams.get('id') || '') : editor[1];
      return raccolta(this.env, percorso, b ? { ...b, chi: sessione.u.nick } : undefined);
    }
    return registraTappa({ uid, st, ora: this.adesso(), rac: async p => (await raccolta(this.env, p)).json() }, b);
  }
}

export default {
  ...principale,
  async fetch(req, env, ctx) {
    const url = new URL(req.url);
    const percorso = url.pathname;
    if (percorso === '/api/affinita/disponibilita') return Response.json({privata:!!taraturaPrivata(env)}, {headers:{'cache-control':'no-store'}});
    if (percorso === '/api/affinita/riga') return percentualiHttp(req,env);
    const risposta = admin.has(percorso)
      ? await env.UTENTI.get(env.UTENTI.idFromName('utenti')).fetch(req)
      : await principale.fetch(req, env, ctx);
    if (!/^\/api\/(acc|gestione|aehtra|admin)(?:\/|$)/.test(percorso) &&
        !url.searchParams.has('k') && !req.headers.has('authorization') && !req.headers.has('x-admin')) return risposta;
    const privata = new Response(risposta.body, risposta);
    privata.headers.set('Cache-Control', 'private, no-store');
    privata.headers.set('Referrer-Policy', 'no-referrer');
    privata.headers.set('X-Content-Type-Options', 'nosniff');
    return privata;
  },
};
