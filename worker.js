import { DurableObject } from "cloudflare:workers";
const TOKEN = "9EY4DA-hObtHiWN_nQqaxq24olHfLHMU";
// Parola d'ordine per insegnare qualcosa ad Aehtra da /insegna.html (da qualunque telefono o
// browser, senza bisogno dell'app): separata dal TOKEN sopra, così non dà accesso all'admin.
const PAROLA_MAESTRO = "AEHTRA-ANDREI-27NOV";
const GOOGLE_CLIENT_ID = ""; // incolla qui l'ID client OAuth di Google per attivare "Continua con Google"
// Accensione/spegnimento del pod RunPod da /pod.html, senza passare dal sito di RunPod.
const RUNPOD_API_KEY = "rpa_1ZOALZJVKE452J5L1D5YVI4R8OBNPZ5PCRFB1C6712bzvd";
// Trova da solo il pod giusto (quello acceso, o il più recente se sono tutti spenti):
// così quando Andrei ne crea uno nuovo (il vecchio finisce le GPU libere) non serve
// aggiornare a mano nessun id.
async function trovaPod() {
  const r = await fetch("https://api.runpod.io/v2/pods", {
    headers: { authorization: `Bearer ${RUNPOD_API_KEY}` },
    signal: AbortSignal.timeout(15000),
  });
  if (!r.ok) throw new Error("RunPod ha risposto " + r.status + ": " + (await r.text()).slice(0, 300));
  const j = await r.json();
  const pod = j.pods || [];
  if (!pod.length) throw new Error("Non risulta nessun pod sull'account RunPod.");
  const acceso = pod.find((p) => p.status === "RUNNING");
  if (acceso) return acceso;
  pod.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));
  return pod[0];
}
const J = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { "content-type": "application/json" } });
const enc = (s) => new TextEncoder().encode(s);
const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

export class Raccolta extends DurableObject {
  async fetch(req) {
    const pth = new URL(req.url).pathname;
    if (pth === "/api/lezioni") {
      const da = +(new URL(req.url).searchParams.get("da") || 0);
      const m = await this.ctx.storage.list({ prefix: "l:", start: "l:" + String(da + 1).padStart(7, "0"), limit: 200 });
      const out = []; let ult = da;
      for (const [k, v] of m) { out.push(v); ult = +k.slice(2); }
      return Response.json({ n: ult, lezioni: out });
    }
    if (pth === "/api/enigmi" || pth === "/api/enigmi-add") {
      const st = this.ctx.storage;
      if (pth === "/api/enigmi-add") {
        let arr; try { arr = await req.json(); } catch (e) { return new Response("json", { status: 400 }); }
        if (!Array.isArray(arr)) arr = [arr];
        let n = (await st.get("qN")) || 0, salvati = 0; const ora = new Date().toISOString();
        for (const x of arr.slice(0, 200)) {
          if (!x || typeof x.parola !== "string" || !Array.isArray(x.indizi) || x.indizi.length < 3) continue;
          const dk = "qd:" + x.parola.toLowerCase().trim().slice(0, 60);
          if (await st.get(dk)) continue;
          await st.put(dk, 1);
          await st.put("q:" + String(++n).padStart(9, "0"), { ...x, id: "aehtra-" + n, creato: x.creato || ora });
          salvati++;
        }
        await st.put("qN", n);
        if (salvati > 0) await st.put("qData", new Date().toISOString());
        return Response.json({ n, salvati });
      }
      const da = +(new URL(req.url).searchParams.get("da") || 0);
      const m = await st.list({ prefix: "q:", start: "q:" + String(da + 1).padStart(9, "0"), limit: 500 });
      const out = []; let ult = da;
      for (const [k, v] of m) { out.push(v); ult = +k.slice(2); }
      return Response.json({ n: ult, totale: (await st.get("qN")) || 0, enigmi: out });
    }
    if (pth === "/api/fb/eventi") {
      const st = this.ctx.storage;
      if (req.method === "POST") {
        let arr; try { arr = await req.json(); } catch (e) { return new Response("json", { status: 400 }); }
        if (!Array.isArray(arr)) arr = [arr];
        arr = arr.filter(x => x && typeof x === "object").slice(0, 300);
        let n = (await st.get("eN")) || 0; const ora = new Date().toISOString();
        for (let i = 0; i < arr.length; i += 100) {
          const lotto = {};
          for (const x of arr.slice(i, i + 100)) lotto["e:" + String(++n).padStart(9, "0")] = { ...x, ricevuto: ora };
          await st.put(lotto);
        }
        await st.put("eN", n);
        if (arr.length > 0) await st.put("eData", new Date().toISOString());
        return Response.json({ n, salvati: arr.length });
      }
      const da = +(new URL(req.url).searchParams.get("da") || 0);
      const m = await st.list({ prefix: "e:", start: "e:" + String(da + 1).padStart(9, "0"), limit: 1000 });
      const out = []; let ult = da;
      for (const [k, v] of m) { out.push(v); ult = +k.slice(2); }
      return Response.json({ n: ult, totale: (await st.get("eN")) || 0, eventi: out });
    }
    if (pth === "/api/aehtra/pod") {
      if (req.method === "POST") {
        let j; try { j = await req.json(); } catch (e) { return new Response("json", { status: 400 }); }
        const url = String(j.url || "").trim();
        if (!/^https:\/\/[\w.-]+\.proxy\.runpod\.net$/.test(url)) return new Response("url", { status: 400 });
        await this.ctx.storage.put("podurl", url);
        await this.ctx.storage.put("podaggiornato", new Date().toISOString());
        return Response.json({ ok: true, url });
      }
      return Response.json({ url: (await this.ctx.storage.get("podurl")) || "", aggiornato: (await this.ctx.storage.get("podaggiornato")) || null });
    }
    if (pth === "/api/bc/partita") {
      // Archivio delle partite di Beach Clash: Aehtra le usa per imparare dal gioco
      const st = this.ctx.storage;
      let j; try { j = await req.json(); } catch (e) { return new Response("json", { status: 400 }); }
      const n = ((await st.get("bcN")) || 0) + 1;
      await st.put("bc:" + String(n).padStart(8, "0"), { ...j, ricevuto: new Date().toISOString() });
      await st.put("bcN", n);
      return Response.json({ ok: true, n });
    }
    if (pth === "/api/bc/partite") {
      const st = this.ctx.storage;
      const da = +(new URL(req.url).searchParams.get("da") || 0);
      const m = await st.list({ prefix: "bc:", start: "bc:" + String(da + 1).padStart(8, "0"), limit: 300 });
      const out = []; let ult = da;
      for (const [k, v] of m) { out.push(v); ult = +k.slice(3); }
      return Response.json({ n: ult, totale: (await st.get("bcN")) || 0, partite: out });
    }
    if (pth === "/api/bc/lezioni-flag") {
      const st = this.ctx.storage;
      if (req.method === "POST") { await st.put("bcLez", new Date().toISOString()); return Response.json({ ok: true }); }
      return Response.json({ fatto: (await st.get("bcLez")) || null });
    }
    if (pth === "/api/lezioni-add" || pth === "/api/lezioni-add-insegnato") {
      const items = await req.json(); let n = (await this.ctx.storage.get("lN")) || 0;
      if (n > 8000) return Response.json({ n, pieno: true });
      let aggiunte = 0;
      for (const it of items) { const dk = "d:" + it.q.toLowerCase().replace(/[^a-z0-9àèéìòù]+/g, " ").trim().slice(0, 80); if (await this.ctx.storage.get(dk)) continue; await this.ctx.storage.put(dk, 1); n++; aggiunte++; await this.ctx.storage.put("l:" + String(n).padStart(7, "0"), it); }
      await this.ctx.storage.put("lN", n);
      if (aggiunte > 0) await this.ctx.storage.put("lData", new Date().toISOString());
      if (pth === "/api/lezioni-add-insegnato" && aggiunte > 0) {
        const m = ((await this.ctx.storage.get("mN")) || 0) + aggiunte;
        await this.ctx.storage.put("mN", m);
        await this.ctx.storage.put("mData", new Date().toISOString());
      }
      return Response.json({ n });
    }
    if (pth === "/api/riaddestramento") {
      if (req.method === "POST") {
        let j; try { j = await req.json(); } catch (e) { return new Response("json", { status: 400 }); }
        const esempi = Math.max(0, +j.esempi || 0);
        const r = ((await this.ctx.storage.get("rN")) || 0) + 1;
        await this.ctx.storage.put("rN", r);
        await this.ctx.storage.put("rData", new Date().toISOString());
        await this.ctx.storage.put("rEsempi", esempi);
        return Response.json({ ok: true, rN: r });
      }
      return Response.json({ rN: (await this.ctx.storage.get("rN")) || 0, rData: (await this.ctx.storage.get("rData")) || null, rEsempi: (await this.ctx.storage.get("rEsempi")) || 0 });
    }
    if (pth === "/api/stato") {
      const st = this.ctx.storage;
      return Response.json({
        lezioniTotali: (await st.get("lN")) || 0, lezioniData: (await st.get("lData")) || null,
        insegnateDaAndrei: (await st.get("mN")) || 0, insegnateData: (await st.get("mData")) || null,
        chatEventi: (await st.get("eN")) || 0, chatData: (await st.get("eData")) || null,
        giocoEnigmi: (await st.get("qN")) || 0, giocoData: (await st.get("qData")) || null,
        riaddestramenti: (await st.get("rN")) || 0, riaddestramentoData: (await st.get("rData")) || null, riaddestramentoEsempi: (await st.get("rEsempi")) || 0,
      });
    }
    if (req.method === "POST") {
      const b = await req.text();
      let j; try { j = JSON.parse(b); } catch (e) { return new Response("json", { status: 400 }); }
      const dev = String(j.dispositivo || "x").replace(/[^\w-]/g, "").slice(0, 40) || "x";
      await this.ctx.storage.put("r:" + dev, { ricevuto: new Date().toISOString(), dati: j });
      return new Response("ok");
    }
    const m = await this.ctx.storage.list({ prefix: "r:" });
    return Response.json(Object.fromEntries(m));
  }
}

async function pbkdf(pw, salt) {
  const k = await crypto.subtle.importKey("raw", enc(pw), "PBKDF2", false, ["deriveBits"]);
  return hex(await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt, iterations: 100000 }, k, 256));
}
const pulisciNome = (n) => String(n || "").replace(/[<>\u0000-\u001f]/g, "").trim().slice(0, 24);
const okNick = (n) => /^[a-z0-9_.]{3,16}$/.test(n);
const okMail = (e) => /^[^\s@]{1,64}@[^\s@]{1,190}\.[^\s@]{2,}$/.test(e) && e.length <= 254;

export class Utenti extends DurableObject {
  async sessione(req) {
    const t = (req.headers.get("authorization") || "").replace(/^Bearer /, "");
    if (!/^[a-f0-9]{64}$/.test(t)) return null;
    const s = await this.ctx.storage.get("s:" + t);
    if (!s) return null;
    const u = await this.ctx.storage.get("u:" + s.id);
    return u ? { t, id: s.id, u } : null;
  }
  async nuovaSessione(id) {
    const t = hex(crypto.getRandomValues(new Uint8Array(32)));
    await this.ctx.storage.put("s:" + t, { id, at: Date.now() });
    return t;
  }
  async nuovoCodice() {
    const A = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    for (let i = 0; i < 20; i++) {
      const r = crypto.getRandomValues(new Uint8Array(8)); let c = "AFF-";
      for (let k = 0; k < 8; k++) { c += A[r[k] % A.length]; if (k === 3) c += "-"; }
      if (!(await this.ctx.storage.get("c:" + c))) return c;
    }
    return "AFF-" + hex(crypto.getRandomValues(new Uint8Array(6))).toUpperCase();
  }
  async conCodice(u) { if (!u.codice) { u.codice = await this.nuovoCodice(); await this.ctx.storage.put("u:" + u.id, u); await this.ctx.storage.put("c:" + u.codice, u.id); } return u; }
  pub(u) { return { id: u.id, codice: u.codice, email: u.email, nick: u.nick, nome: u.nome, provider: u.provider || "email" }; }
  async tentativi(chiave) {
    const f = (await this.ctx.storage.get("f:" + chiave)) || { n: 0, t: Date.now() };
    if (Date.now() - f.t > 600000) { f.n = 0; f.t = Date.now(); }
    return f;
  }
  async fetch(req) {
    const u = new URL(req.url), p = u.pathname.replace("/api/acc/", ""), st = this.ctx.storage;
    if (p === "nick" && req.method === "GET") {
      const n = (u.searchParams.get("n") || "").toLowerCase();
      if (!okNick(n)) return J({ libero: false, motivo: "3-16 caratteri: lettere, numeri, _ e ." });
      return J({ libero: !(await st.get("n:" + n)) });
    }
    if (req.method !== "POST" && req.method !== "GET") return J({ errore: "metodo" }, 405);
    let b = {};
    if (req.method === "POST") { try { b = JSON.parse(await req.text()); } catch (e) { return J({ errore: "json" }, 400); } }
    if (p === "admin-elenco") {
      if (req.headers.get("x-admin") !== TOKEN) return J({ errore: "no" }, 403);
      const m = await st.list({ prefix: "u:" }); const out = [];
      for (const [, v] of m) { const d = await st.get("d:" + v.id); const n = d && d.dati && d.dati.nativa; out.push({ nick: v.nick, nome: v.nome, codice: v.codice, email: v.email, provider: v.provider || "email", creato: v.creato || "", salvataggio: d ? d.quando : "", app: n ? { livello: 1 + Math.min(98, Math.floor((n.punti || 0) / 400)), punti: n.punti || 0, monete: n.monete || 0, parole: (n.risolti || []).length } : null }); }
      out.sort((a, b) => String(b.creato).localeCompare(String(a.creato)));
      return J({ totale: out.length, utenti: out });
    }
    if (p === "registra") {
      const email = String(b.email || "").trim().toLowerCase(), nick = String(b.nick || "").trim().toLowerCase(), nome = pulisciNome(b.nome), pw = String(b.password || "");
      if (!okMail(email)) return J({ errore: "Email non valida." }, 400);
      if (pw.length < 8 || pw.length > 100) return J({ errore: "La password deve avere almeno 8 caratteri." }, 400);
      if (!okNick(nick)) return J({ errore: "Nickname: 3-16 caratteri, solo lettere, numeri, _ e ." }, 400);
      if (nome.length < 1) return J({ errore: "Scegli un nome." }, 400);
      if (await st.get("e:" + email)) return J({ errore: "Questa email è già registrata." }, 409);
      if (await st.get("n:" + nick)) return J({ errore: "Nickname già preso, scegline un altro." }, 409);
      const id = hex(crypto.getRandomValues(new Uint8Array(8))), salt = crypto.getRandomValues(new Uint8Array(16));
      const rec = { id, codice: await this.nuovoCodice(), email, nick, nome, salt: hex(salt), hash: await pbkdf(pw, salt), creato: new Date().toISOString(), provider: "email" };
      await st.put("u:" + id, rec); await st.put("e:" + email, id); await st.put("n:" + nick, id); await st.put("c:" + rec.codice, id);
      return J({ token: await this.nuovaSessione(id), profilo: this.pub(rec), salvataggio: null });
    }
    if (p === "entra") {
      const chi = String(b.chi || "").trim().toLowerCase(), pw = String(b.password || "");
      const f = await this.tentativi(chi);
      if (f.n >= 8) return J({ errore: "Troppi tentativi: riprova tra 10 minuti." }, 429);
      const id = (await st.get("e:" + chi)) || (await st.get("n:" + chi));
      const rec = id && (await st.get("u:" + id));
      const salt = rec && rec.salt ? Uint8Array.from(rec.salt.match(/../g).map((x) => parseInt(x, 16))) : null;
      if (!rec || !salt || (await pbkdf(pw, salt)) !== rec.hash) { f.n++; await st.put("f:" + chi, f); return J({ errore: "Email/nickname o password errati." }, 401); }
      await st.delete("f:" + chi);
      return J({ token: await this.nuovaSessione(rec.id), profilo: this.pub(rec), salvataggio: (await st.get("d:" + rec.id)) || null });
    }
    if (p === "google") {
      if (!GOOGLE_CLIENT_ID) return J({ errore: "Accesso con Google non ancora attivo." }, 501);
      const r = await fetch("https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(String(b.credential || "")));
      const g = r.ok ? await r.json() : null;
      if (!g || g.aud !== GOOGLE_CLIENT_ID || g.email_verified !== "true" || !g.email) return J({ errore: "Accesso Google non valido." }, 401);
      const email = g.email.toLowerCase(); let id = await st.get("e:" + email), nuovo = false, rec;
      if (!id) {
        id = hex(crypto.getRandomValues(new Uint8Array(8))); nuovo = true;
        let nick = (email.split("@")[0].toLowerCase().replace(/[^a-z0-9_.]/g, "").slice(0, 12) || "giocatore"); if (nick.length < 3) nick += "000";
        while (await st.get("n:" + nick)) nick = nick.slice(0, 12) + Math.floor(Math.random() * 9000 + 1000);
        rec = { id, codice: await this.nuovoCodice(), email, nick, nome: pulisciNome(g.given_name || g.name || nick) || nick, creato: new Date().toISOString(), provider: "google" };
        await st.put("u:" + id, rec); await st.put("e:" + email, id); await st.put("n:" + nick, id); await st.put("c:" + rec.codice, id);
      } else rec = await st.get("u:" + id);
      return J({ token: await this.nuovaSessione(id), profilo: this.pub(rec), nuovo, salvataggio: (await st.get("d:" + id)) || null });
    }
    const s = await this.sessione(req);
    if (!s) return J({ errore: "Sessione scaduta: accedi di nuovo." }, 401);
    if (p === "io") return J({ profilo: this.pub(s.u), salvataggio: (await st.get("d:" + s.id)) || null });
    if (p === "profilo") {
      const nick = String(b.nick || s.u.nick).trim().toLowerCase(), nome = pulisciNome(b.nome || s.u.nome);
      if (!okNick(nick)) return J({ errore: "Nickname: 3-16 caratteri, solo lettere, numeri, _ e ." }, 400);
      if (!nome) return J({ errore: "Scegli un nome." }, 400);
      if (nick !== s.u.nick) {
        if (await st.get("n:" + nick)) return J({ errore: "Nickname già preso." }, 409);
        await st.delete("n:" + s.u.nick); await st.put("n:" + nick, s.id);
      }
      s.u.nick = nick; s.u.nome = nome; await st.put("u:" + s.id, s.u);
      return J({ profilo: this.pub(s.u) });
    }
    if (p === "salva") {
      const d = b.dati;
      if (!d || typeof d !== "object" || JSON.stringify(d).length > 1500000) return J({ errore: "Dati non validi o troppo grandi." }, 413);
      await st.put("d:" + s.id, { quando: new Date().toISOString(), dati: d });
      return J({ ok: true });
    }
    if (p === "esci") { await st.delete("s:" + s.t); return J({ ok: true }); }
    return J({ errore: "non trovato" }, 404);
  }
}

const formattaData = (iso) => {
  if (!iso) return null;
  try { return new Date(iso).toLocaleDateString("it-IT", { day: "numeric", month: "long", year: "numeric" }); }
  catch (e) { return iso; }
};
function testoStato(s) {
  const quandoAddestramento = s.riaddestramentoData
    ? "L'ultima volta che ti sei davvero riaddestrata (il tuo modello, con un vero aggiornamento dei pesi tramite LoRA) è stata il " + formattaData(s.riaddestramentoData) + ", con " + (s.riaddestramentoEsempi || 0) + " esempi nuovi, per un totale di " + (s.riaddestramenti || 0) + " riaddestramenti da quando questo viene registrato. Il pod che ti ospita controlla da solo, a intervalli regolari mentre resta acceso, se ci sono abbastanza correzioni nuove e si riaddestra di nuovo automaticamente, senza bisogno che Andrei faccia nulla."
    : "Non risulta ancora nessun riaddestramento vero e proprio registrato (il tuo modello non ha ancora ricevuto un aggiornamento dei pesi tramite LoRA da quando questo viene tracciato); il pod che ti ospita controlla comunque da solo, a intervalli regolari mentre resta acceso, se ci sono abbastanza correzioni nuove per farlo in automatico.";
  return "Informazioni interne su te stessa (Aehtra), da usare SOLO se ti viene chiesto esplicitamente quando hai imparato l'ultima cosa, quando ti sei riaddestrata o cosa hai imparato finora; altrimenti ignora questo messaggio e rispondi normalmente. " +
    quandoAddestramento + " " +
    "A parte il riaddestramento vero e proprio, accumuli anche conoscenza in tre modi diversi: " +
    "(1) dalle chat testuali con chi gioca con te: " + (s.chatEventi || 0) + " scambi/feedback raccolti" + (s.chatData ? ", l'ultimo il " + formattaData(s.chatData) : "") + "; " +
    "(2) dal gioco AFFINITY (parole e indizi inventati o risolti insieme ai giocatori): " + (s.giocoEnigmi || 0) + " enigmi" + (s.giocoData ? ", l'ultimo il " + formattaData(s.giocoData) : "") + "; " +
    "(3) dall'addestramento diretto che Andrei ti dà tramite Claude (lezioni curate a mano su vari argomenti): " + (s.insegnateDaAndrei || 0) + " lezioni insegnate così" + (s.insegnateData ? ", l'ultima il " + formattaData(s.insegnateData) : "") + ". " +
    "In totale la tua base di conoscenza conta " + (s.lezioniTotali || 0) + " lezioni. Quando rispondi su questo, usa questi numeri con naturalezza, in italiano, senza elencare dati tecnici inutili.";
}

const ARGOMENTI = ["informatica di base (computer, file, memoria, processore)", "programmazione per principianti (variabili, cicli, funzioni, errori)", "programmazione intermedia (Python, JavaScript, strutture dati, debug, test, buone pratiche)", "sicurezza informatica difensiva e hacking etico: concetti, tipi di vulnerabilita note (OWASP), come difendersi, password, cifratura, CTF per imparare, sempre con autorizzazione e nel rispetto della legge (niente codice offensivo)", "strumenti e metodo del penetration test autorizzato: fasi, report, scansione solo su sistemi propri o con permesso, laboratori legali per esercitarsi", "internet, reti e sicurezza di base", "intelligenza artificiale e reti neurali spiegate semplici", "il gioco AFFINITY: associazioni di parole, indizi, punteggio", "come si gioca bene a un gioco di parole e indovinelli", "cultura generale italiana", "geografia", "storia", "scienze e natura", "cucina italiana", "sport", "conversazione di tutti i giorni (saluti, gentilezza, piccoli consigli)", "lingua italiana: sinonimi, contrari, modi di dire", "matematica semplice", "parlare bene in italiano: frasi chiare, naturali e corrette, come esprimersi con piu varieta", "comprensione del testo: capire il senso di una frase o un breve racconto, rispondere a domande su cosa si e letto, riassumere", "enigmi e indovinelli semplici: indovinelli brevi e facili con la soluzione spiegata", "enigmi e indovinelli complessi: indovinelli piu elaborati, enigmi logici, giochi di parole difficili, con la soluzione spiegata passo passo", "creare indizi per il gioco AFFINITY: come inventare un indizio collegato a una parola segreta, dal piu facile al piu difficile"];
const gUrl = (env, m) => String(env.GEMINI_API_KEY || "").startsWith("AQ.") ? "https://aiplatform.googleapis.com/v1/publishers/google/models/" + m + ":generateContent" : "https://generativelanguage.googleapis.com/v1beta/models/" + m + ":generateContent";
const MODELLI_CF = ["@cf/qwen/qwen3.8-27b", "@cf/google/gemma-4-26b-a4b-it", "@cf/openai/gpt-oss-20b", "@cf/meta/llama-4-scout-17b-16e-instruct"];
const testoDi = (o) => {
  if (!o) return "";
  let t = o.response || (o.choices && o.choices[0] && o.choices[0].message && o.choices[0].message.content) || o.result || "";
  if (!t && Array.isArray(o.output)) t = o.output.map(x => (x.content || []).map(c => c.text || "").join("")).join("");
  return String(t || "");
};
const ANGOLI = ["domande semplici da principiante", "domande curiose e insolite", "domande pratiche di tutti i giorni", "domande da bambino curioso", "domande più tecniche", "errori comuni e come evitarli", "confronti tra due cose", "perché succedono le cose"];
async function salvaLezioni(env, arr, arg) {
  const st = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
  const ok = arr.filter(x => x && typeof x.q === "string" && typeof x.a === "string" && x.q.length > 5 && x.a.length > 15).slice(0, 12).map(x => ({ q: x.q.slice(0, 200), a: x.a.slice(0, 500), arg }));
  if (!ok.length) return false;
  await st.fetch(new Request("https://x/api/lezioni-add", { method: "POST", body: JSON.stringify(ok) }));
  return true;
}
function estraiJson(t) {
  t = String(t || "").replace(/<think>[\s\S]*?<\/think>/g, "");
  const i = t.indexOf("["), k = t.lastIndexOf("]"); if (i < 0 || k < i) return null;
  try { return JSON.parse(t.slice(i, k + 1)); } catch (e) { return null; }
}
async function generaLezioni(env, quale) {
  const arg = ARGOMENTI[Math.floor(Math.random() * ARGOMENTI.length)], ang = ANGOLI[Math.floor(Math.random() * ANGOLI.length)];
  const p = "Scrivi 10 coppie domanda-risposta in italiano su: " + arg + " (" + ang + "). Le domande sono quelle che farebbe un giocatore a un'assistente curiosa di nome Aehtra. Le risposte sono corrette, semplici, di 1-3 frasi complete. Rispondi SOLO con un array JSON: [{\"q\":\"...\",\"a\":\"...\"}]. Niente altro testo.";
  if (quale === "gemini") {
    if (!env.GEMINI_API_KEY) return "gemini: chiave mancante";
    try {
      const g = await fetch(gUrl(env, env.GEMINI_MODEL || "gemini-2.5-flash"), { method: "POST", headers: { "x-goog-api-key": env.GEMINI_API_KEY, "content-type": "application/json" }, body: JSON.stringify({ contents: [{ role: "user", parts: [{ text: p }] }], generationConfig: { maxOutputTokens: 3000, temperature: 0.9, responseMimeType: "application/json" } }) });
      if (!g.ok) return "gemini " + g.status + ": " + (await g.text()).slice(0, 160);
      const d = await g.json(); const parts = (((d.candidates || [])[0] || {}).content || {}).parts || [];
      const arr = estraiJson(parts.map(x => x.text || "").join(""));
      return arr ? ((await salvaLezioni(env, arr, arg)) || "gemini: nessuna coppia valida") : "gemini: risposta non JSON";
    } catch (e) { return "gemini: " + String((e && e.message) || e).slice(0, 120); }
  }
  if (!env.AI) return "qwen: AI non collegata";
  const er = [];
  for (const m of MODELLI_CF) {
    try {
      const o = await env.AI.run(m, { messages: [{ role: "user", content: p }], max_tokens: 3000 });
      const arr = estraiJson(testoDi(o));
      if (arr && await salvaLezioni(env, arr, arg)) return true;
      er.push(m.split("/").pop() + ": risposta non JSON");
    } catch (e) { er.push(m.split("/").pop() + ": " + String((e && e.message) || e).slice(0, 100)); }
  }
  return "qwen: " + er.join(" | ");
}
export default {
  async scheduled(ev, env, ctx) {
    const min = new Date(ev.scheduledTime || Date.now()).getUTCMinutes();
    ctx.waitUntil((async () => { await generaLezioni(env, "gemini"); await generaLezioni(env, "gemini"); if (min % 5 === 0) await generaLezioni(env, "qwen"); })());
  },
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname === "/api/enigmi") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
        return stub.fetch(new Request("https://x/api/enigmi-add", { method: "POST", body: await req.text() }));
      }
      return stub.fetch(req);
    }
    if (u.pathname === "/api/fb/eventi") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        if (+(req.headers.get("content-length") || 0) > 400000) return new Response("grande", { status: 413 });
        return stub.fetch(req);
      }
      if (req.method === "GET" && u.searchParams.get("k") === TOKEN) return stub.fetch(req);
      return new Response("no", { status: 403 });
    }
    if (u.pathname === "/api/aehtra/pod") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
        return stub.fetch(new Request("https://x/api/aehtra/pod", { method: "POST", body: await req.text() }));
      }
      return stub.fetch(req);
    }
    if (u.pathname === "/api/aehtra/addestramento") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
        return stub.fetch(new Request("https://x/api/riaddestramento", { method: "POST", body: await req.text() }));
      }
      return stub.fetch(new Request("https://x/api/riaddestramento"));
    }
    if (u.pathname === "/api/aehtra/pod-stato-macchina") {
      if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
      try {
        const pod = await trovaPod();
        return J({ stato: pod.status || "sconosciuto", nome: pod.name || null, id: pod.id });
      } catch (e) {
        return J({ errore: "Non riesco a contattare RunPod: " + e }, 502);
      }
    }
    if (u.pathname === "/api/aehtra/pod-accendi" || u.pathname === "/api/aehtra/pod-spegni") {
      if (req.method !== "POST" || u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
      const azione = u.pathname === "/api/aehtra/pod-accendi" ? "start" : "stop";
      try {
        const pod = await trovaPod();
        const r = await fetch(`https://api.runpod.io/v2/pods/${pod.id}/action`, {
          method: "POST",
          headers: { authorization: `Bearer ${RUNPOD_API_KEY}`, "content-type": "application/json" },
          body: JSON.stringify({ action: azione }),
          signal: AbortSignal.timeout(15000),
        });
        if (!r.ok && r.status !== 204) return J({ errore: "RunPod ha risposto " + r.status + ": " + (await r.text()).slice(0, 300) }, 502);
        return J({ ok: true, id: pod.id, nome: pod.name || null });
      } catch (e) {
        return J({ errore: "Non riesco a contattare RunPod: " + e }, 502);
      }
    }
    // ---------------- Beach Clash: Aehtra nel gioco ----------------
    if (u.pathname.startsWith("/api/bc/")) {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (u.pathname === "/api/bc/partita" && req.method === "POST") {
        if (+(req.headers.get("content-length") || 0) > 30000) return new Response("grande", { status: 413 });
        return stub.fetch(new Request("https://x/api/bc/partita", { method: "POST", body: await req.text() }));
      }
      if (u.pathname === "/api/bc/partite") {
        if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
        return stub.fetch(new Request("https://x/api/bc/partite?da=" + (u.searchParams.get("da") || 0)));
      }
      if (u.pathname === "/api/bc/stato") {
        // la prima volta insegna ad Aehtra le carte e le regole di Beach Clash (lezioni che usa al prossimo addestramento)
        try {
          const f = await (await stub.fetch(new Request("https://x/api/bc/lezioni-flag"))).json();
          if (!f.fatto && env.ASSETS) {
            const r = await env.ASSETS.fetch(new Request("https://x/contenuti/beachclash_lezioni.json"));
            if (r.ok) {
              const voci = await r.json();
              await stub.fetch(new Request("https://x/api/lezioni-add-insegnato", { method: "POST", body: JSON.stringify(voci) }));
              await stub.fetch(new Request("https://x/api/bc/lezioni-flag", { method: "POST" }));
            }
          }
        } catch (e) {}
        const info = await (await stub.fetch(new Request("https://x/api/aehtra/pod"))).json();
        if (!info.url) return J({ aehtra: false });
        try {
          const r = await fetch(info.url + "/salute", { signal: AbortSignal.timeout(5000) });
          const j = await r.json();
          return J({ aehtra: !!j.pronto });
        } catch (e) { return J({ aehtra: false }); }
      }
      if (u.pathname === "/api/bc/aehtra" && req.method === "POST") {
        if (+(req.headers.get("content-length") || 0) > 30000) return new Response("grande", { status: 413 });
        let b; try { b = await req.json(); } catch (e) { return J({ errore: "json" }, 400); }
        const info = await (await stub.fetch(new Request("https://x/api/aehtra/pod"))).json();
        if (!info.url) return J({ offline: true }, 503);
        const dati = JSON.stringify(b.dati || {}).slice(0, 12000);
        const COMPITI = {
          coach: "Sei il coach di Andrei. Analizza questa partita appena finita e dai 3 consigli pratici, brevi (massimo 22 parole ciascuno), specifici per le carte usate. Rispondi SOLO con JSON: {\"consigli\":[\"...\",\"...\",\"...\"]}",
          mazzo: "Costruisci un mazzo di esattamente 8 carte diverse, scelte SOLO tra gli id nella lista carteDisponibili, pensato per battere il mazzo del giocatore (contrasta le sue carte, includi una truppa resistente, una difesa aerea e un incantesimo, costo medio tra 3 e 4,5). Rispondi SOLO con JSON: {\"mazzo\":[\"id1\",...8 id],\"nome\":\"nome breve del mazzo\",\"strategia\":\"una frase su come lo giocherai\"}",
          bilancia: "Sei la bilanciatrice delle carte. Guarda le statistiche (giocate, percentuale di vittorie, danni per ghiacciolo, moltiplicatore attuale) e indica al massimo 3 carte da correggere, solo se c'è un motivo chiaro. cambio è un numero intero tra -5 e 5 (percentuale su danni e vita). Rispondi SOLO con JSON: {\"modifiche\":[{\"id\":\"...\",\"cambio\":-5,\"motivo\":\"frase breve\"}]}",
          profilo: "Studia lo stile di gioco di Andrei dai dati e prepara il comportamento del bot avversario per metterlo in difficoltà in modo leale. corsia_da_attaccare è sinistra o destra (di solito quella dove lui difende meno), aggressivita è un numero da 0 a 1, carte_counter sono fino a 4 id dalla lista carteDisponibili che contrastano le sue carte preferite, frase è un breve avviso per Andrei. Rispondi SOLO con JSON: {\"corsia_da_attaccare\":\"sinistra\",\"aggressivita\":0.6,\"carte_counter\":[\"id\"],\"frase\":\"...\"}",
          battute: "Scrivi per ogni carta 2 battute brevissime (massimo 5 parole ciascuna), simpatiche e adatte a tutti, che il personaggio dice quando entra in campo, coerenti con la sua descrizione. Usa come chiave l'id della carta. Rispondi SOLO con JSON: {\"battute\":{\"id\":[\"...\",\"...\"]}}",
          voto_mazzo: "Valuta il mazzo da 1 a 10 (equilibrio dei costi, difesa aerea, truppa resistente, incantesimo, carte per attaccare le torri) e proponi UNO scambio: togli è l'id di una carta del mazzo, metti è l'id di una carta di carteDisponibili. Rispondi SOLO con JSON: {\"voto\":7.5,\"commento\":\"una o due frasi\",\"togli\":\"id\",\"metti\":\"id\",\"motivo\":\"una frase\"}",
          gazzetta: "Scrivi l'edizione di oggi della Gazzetta del Lido, il giornalino comico del gioco: 3 articoli brevi in stile giornale di spiaggia basati sui dati (risultati, serie di vittorie, carte preferite, modifiche al bilanciamento). Titoli massimo 7 parole, testi massimo 40 parole. Rispondi SOLO con JSON: {\"articoli\":[{\"titolo\":\"...\",\"testo\":\"...\"}]}",
          rapporto: "Sei la consulente di Andrei, il creatore del gioco. Dai dati di utilizzo scrivi una sintesi di massimo 2 frasi e 3 priorità concrete per migliorare il gioco (carte da ritoccare o rendere più interessanti, problemi di stile o difficoltà). Rispondi SOLO con JSON: {\"sintesi\":\"...\",\"priorita\":[\"...\",\"...\",\"...\"]}",
          missioni: "Scrivi 3 missioni giornaliere per Andrei in base a come gioca (carte che usa poco, punti deboli). tipo deve essere uno tra win, towers, deploy, spells, card; per tipo card indica l'id della carta in carta. obiettivo è un numero tra 1 e 30, premio tra 50 e 120. Rispondi SOLO con JSON: {\"missioni\":[{\"testo\":\"...\",\"tipo\":\"...\",\"carta\":\"\",\"obiettivo\":3,\"premio\":80}]}"
        };
        const compito = COMPITI[b.compito];
        if (!compito) return J({ errore: "compito sconosciuto" }, 400);
        const messaggi = [
          { role: "system", content: "Sei Aehtra, l'intelligenza artificiale creata da Andrei. Adesso lavori dentro Beach Clash, il suo gioco per iPhone in stile Clash Royale ambientato in spiaggia: si giocano carte pagando ghiaccioli per abbattere le torrette da bagnino e il bar avversario. Rispondi sempre in italiano e, quando ti chiedono un JSON, restituisci solo il JSON valido, senza altro testo." },
          { role: "user", content: compito + "\n\nDati:\n" + dati }
        ];
        try {
          const r = await fetch(info.url + "/v1/chat/completions", {
            method: "POST", headers: { "content-type": "application/json" },
            body: JSON.stringify({ messages: messaggi, max_tokens: 700, temperature: 0.6 }),
            signal: AbortSignal.timeout(45000),
          });
          if (!r.ok) return J({ offline: true, errore: "pod " + r.status }, 503);
          const o = await r.json();
          let t = String(testoDi(o) || "").replace(/<think>[\s\S]*?<\/think>/g, "");
          const i = t.indexOf("{"), k = t.lastIndexOf("}");
          let json = null;
          if (i >= 0 && k > i) { try { json = JSON.parse(t.slice(i, k + 1)); } catch (e) { json = null; } }
          return J({ ok: true, json, testo: t.slice(0, 2000) });
        } catch (e) {
          return J({ offline: true, errore: String((e && e.message) || e).slice(0, 140) }, 503);
        }
      }
      return J({ errore: "non trovato" }, 404);
    }

    if (u.pathname === "/api/aehtra/salute") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      const info = await (await stub.fetch(new Request("https://x/api/aehtra/pod"))).json();
      if (!info.url) return J({ pronto: false, acceso: false, errore: "Pod spento." });
      try {
        const r = await fetch(info.url + "/salute", { signal: AbortSignal.timeout(8000) });
        return J({ acceso: true, aggiornato: info.aggiornato, ...(await r.json()) });
      } catch (e) {
        return J({ pronto: false, acceso: false, errore: "Il pod non risponde." });
      }
    }
    if (u.pathname === "/api/aehtra/stato") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      return stub.fetch(new Request("https://x/api/stato"));
    }
    if (u.pathname === "/api/aehtra/chat" && req.method === "POST") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      const info = await (await stub.fetch(new Request("https://x/api/aehtra/pod"))).json();
      if (!info.url) return J({ errore: "Nessun modello collegato al momento (pod spento)." }, 503);
      const len = +(req.headers.get("content-length") || 0);
      if (len > 20000) return new Response("grande", { status: 413 });
      try {
        let corpo;
        try { corpo = await req.json(); } catch (e) { corpo = null; }
        if (corpo && Array.isArray(corpo.messages)) {
          const stato = await (await stub.fetch(new Request("https://x/api/stato"))).json();
          corpo.messages = [{ role: "system", content: testoStato(stato) }, ...corpo.messages];
        }
        const r = await fetch(info.url + "/v1/chat/completions", {
          method: "POST", headers: { "content-type": "application/json" },
          body: corpo ? JSON.stringify(corpo) : await req.text(),
          signal: AbortSignal.timeout(30000),
        });
        const t = await r.text();
        return new Response(t, { status: r.status, headers: { "content-type": "application/json" } });
      } catch (e) {
        return J({ errore: "Il pod non risponde: " + String((e && e.message) || e).slice(0, 140) }, 502);
      }
    }
    if (u.pathname === "/api/aehtra/insegna") {
      let b = {};
      if (req.method === "POST") { try { b = await req.json(); } catch (e) { b = {}; } }
      const k = String(b.k ?? u.searchParams.get("k") ?? "");
      const d = String(b.d ?? u.searchParams.get("d") ?? "").trim();
      const r = String(b.r ?? u.searchParams.get("r") ?? "").trim();
      if (k !== PAROLA_MAESTRO) return J({ errore: "Parola d'ordine sbagliata." }, 403);
      if (d.length < 3 || r.length < 3) return J({ errore: "Scrivi sia la domanda sia la risposta." }, 400);
      if (d.length > 200 || r.length > 500) return J({ errore: "Troppo lungo." }, 400);
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      await stub.fetch(new Request("https://x/api/lezioni-add-insegnato", {
        method: "POST",
        body: JSON.stringify([{ q: d, a: r, arg: "insegnato da Andrei" }]),
      }));
      return J({ ok: true });
    }
    if (u.pathname === "/api/aehtra/insegna-blocco") {
      // Import in blocco di lezioni (uso interno/admin): array di {q,a,arg}, protetto dal TOKEN admin.
      let b = {};
      try { b = await req.json(); } catch (e) { b = {}; }
      if (String(b.k || "") !== TOKEN) return J({ errore: "Token sbagliato." }, 403);
      const arr = Array.isArray(b.voci) ? b.voci : [];
      const puliti = arr
        .map((x) => ({ q: String(x.q || "").trim(), a: String(x.a || "").trim(), arg: String(x.arg || "informatica").trim().slice(0, 80) }))
        .filter((x) => x.q.length >= 3 && x.q.length <= 300 && x.a.length >= 3 && x.a.length <= 800)
        .slice(0, 500);
      if (!puliti.length) return J({ errore: "Nessuna voce valida." }, 400);
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      const r = await stub.fetch(new Request("https://x/api/lezioni-add-insegnato", { method: "POST", body: JSON.stringify(puliti) }));
      const j = await r.json();
      return J({ ok: true, ricevute: puliti.length, ...j });
    }
    if (u.pathname === "/api/fb") {
      const stub = env.RACCOLTA.get(env.RACCOLTA.idFromName("principale"));
      if (req.method === "POST") {
        const len = +(req.headers.get("content-length") || 0);
        if (len > 1500000) return new Response("grande", { status: 413 });
        return stub.fetch(req);
      }
      if (req.method === "GET" && u.searchParams.get("k") === TOKEN) return stub.fetch(req);
      return new Response("no", { status: 403 });
    }
    if (u.pathname === "/api/maestro" && req.method === "POST") {
      if (!env.ANTHROPIC_API_KEY && !env.GEMINI_API_KEY && !env.GROQ_API_KEY && !env.CEREBRAS_API_KEY && !env.MISTRAL_API_KEY && !env.OPENROUTER_API_KEY && !env.NVIDIA_API_KEY && !env.AI) return J({ off: true });
      const len = +(req.headers.get("content-length") || 0);
      if (len > 6000) return new Response("grande", { status: 413 });
      const day = new Date().toISOString().slice(0, 10);
      if (globalThis.__mk !== day) { globalThis.__mk = day; globalThis.__mn = 0; }
      if (++globalThis.__mn > (+env.MAESTRO_MAX || 300)) return J({ limite: true });
      let b; try { b = await req.json(); } catch (e) { return new Response("no", { status: 400 }); }
      const q = String(b.q || "").slice(0, 600); if (!q) return new Response("no", { status: 400 });
      const sys = "Sei il Maestro di Aehtra, una piccola rete neurale italiana dentro un gioco di associazioni di parole (AFFINITY). Rispondi SEMPRE in italiano, con frasi semplici, corte e complete (massimo 3 frasi), in modo che Aehtra possa imparare dal tuo testo. Per domande di informatica spiega in modo chiaro e corretto. Niente elenchi, niente markdown.";
      if (!env.ANTHROPIC_API_KEY && env.GEMINI_API_KEY) {
        try {
          const g = await fetch(gUrl(env, env.GEMINI_MODEL || "gemini-2.5-flash"), { method: "POST", headers: { "x-goog-api-key": env.GEMINI_API_KEY, "content-type": "application/json" }, body: JSON.stringify({ systemInstruction: { parts: [{ text: sys }] }, contents: [{ role: "user", parts: [{ text: q }] }], generationConfig: { maxOutputTokens: 400 } }) });
          if (g.ok) { const d = await g.json(); const a = (((d.candidates || [])[0] || {}).content || {}).parts; const t = a ? a.map(x => x.text || "").join("").trim() : ""; if (t) return J({ a: t }); }
        } catch (e) {}
        if (!env.AI) return J({ errore: "gemini" });
      }
      if (!env.ANTHROPIC_API_KEY) {
        const PROV = [["GROQ_API_KEY", "https://api.groq.com/openai/v1", "openai/gpt-oss-120b"], ["CEREBRAS_API_KEY", "https://api.cerebras.ai/v1", "gpt-oss-120b"], ["MISTRAL_API_KEY", "https://api.mistral.ai/v1", "mistral-small-latest"], ["OPENROUTER_API_KEY", "https://openrouter.ai/api/v1", "openai/gpt-oss-120b:free"], ["NVIDIA_API_KEY", "https://integrate.api.nvidia.com/v1", "meta/llama-3.3-70b-instruct"]];
        for (const [k, base, mod] of PROV) {
          if (!env[k]) continue;
          try {
            const r = await fetch(base + "/chat/completions", { method: "POST", headers: { authorization: "Bearer " + env[k], "content-type": "application/json" }, body: JSON.stringify({ model: env[k.replace("_API_KEY", "_MODEL")] || mod, max_tokens: 400, messages: [{ role: "system", content: sys }, { role: "user", content: q }] }) });
            if (!r.ok) continue;
            const d = await r.json(); const a = String((((d.choices || [])[0] || {}).message || {}).content || "").replace(/<think>[\s\S]*?<\/think>/g, "").trim();
            if (a) return J({ a, m: k });
          } catch (e) {}
        }
      }
      if (!env.ANTHROPIC_API_KEY && env.AI) {
        const modelli = env.MAESTRO_CF ? [env.MAESTRO_CF] : MODELLI_CF;
        const er = [];
        for (const m of modelli) {
          try {
            const o = await env.AI.run(m, { messages: [{ role: "system", content: sys }, { role: "user", content: q }], max_tokens: 1500 });
            let a = testoDi(o);
            a = String(a || "").replace(/<think>[\s\S]*?<\/think>/g, "").replace(/<think>[\s\S]*$/, "").trim();
            if (a) return J({ a, m });
            er.push(m.split("/").pop() + ": vuoto");
          } catch (e) { er.push(m.split("/").pop() + ": " + String((e && e.message) || e).slice(0, 140)); }
        }
        return J({ errore: "ai", det: er.join(" | ") });
      }
      try {
        const r = await fetch("https://api.anthropic.com/v1/messages", { method: "POST", headers: { "x-api-key": env.ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01", "content-type": "application/json" }, body: JSON.stringify({ model: env.MAESTRO_MODEL || "claude-haiku-5-5", max_tokens: 300, system: sys, messages: [{ role: "user", content: q }] }) });
        if (!r.ok) return J({ errore: r.status });
        const d = await r.json(); const a = ((d.content || []).find(x => x.type === "text") || {}).text || "";
        return J({ a: a.trim() });
      } catch (e) { return J({ errore: "rete" }); }
    }
    if (u.pathname === "/api/lezioni" && req.method === "GET" && u.searchParams.get("prova") === "1") {
      if (Date.now() - (globalThis.__pv || 0) < 45000) return J({ attendi: true });
      globalThis.__pv = Date.now();
      const r1 = await generaLezioni(env, "gemini"), r2 = await generaLezioni(env, "qwen");
      return J({ gemini: r1, qwen: r2, chiaveGemini: env.GEMINI_API_KEY ? String(env.GEMINI_API_KEY).slice(0, 3) + "…" : null, tipoChiave: String(env.GEMINI_API_KEY || "").startsWith("AQ.") ? "vertex" : "studio" });
    }
    if (u.pathname === "/api/lezioni" && req.method === "GET") {
      if (u.searchParams.get("genera") === TOKEN) { const r1 = await generaLezioni(env, "gemini"), r2 = await generaLezioni(env, "qwen"); return J({ gemini: r1, qwen: r2 }); }
      return env.RACCOLTA.get(env.RACCOLTA.idFromName("principale")).fetch(req);
    }
    if (u.pathname === "/api/admin") {
      if (u.searchParams.get("k") !== TOKEN) return new Response("no", { status: 403 });
      const r = await env.UTENTI.get(env.UTENTI.idFromName("utenti")).fetch(new Request("https://x/api/acc/admin-elenco", { method: "POST", body: "{}", headers: { "x-admin": TOKEN } }));
      const d = await r.json(); const e = (s) => String(s == null ? "" : s).replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
      const righe = d.utenti.map(x => "<tr><td>" + e(x.nick) + "</td><td>" + e(x.nome) + "</td><td>" + e(x.codice) + "</td><td>" + e(x.email) + "</td><td>" + e(x.provider) + "</td><td>" + e(String(x.creato).slice(0, 16).replace("T", " ")) + "</td><td>" + e(String(x.salvataggio).slice(0, 16).replace("T", " ")) + "</td><td>" + (x.app ? "Liv. " + e(x.app.livello) + " · " + e(x.app.punti) + " punti · " + e(x.app.monete) + " monete · " + e(x.app.parole) + " parole" : "—") + "</td></tr>").join("");
      return new Response("<!doctype html><meta name=viewport content='width=device-width,initial-scale=1'><meta name=robots content=noindex><style>body{font:14px system-ui;background:#0b0a1c;color:#eee;padding:12px}table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid #333;padding:6px;text-align:left}th{color:#e9cf93}</style><h2>Account AFFINITY: " + d.totale + "</h2><table><tr><th>Nick</th><th>Nome</th><th>Codice</th><th>Email</th><th>Via</th><th>Iscritto</th><th>Salvataggio</th><th>App iPhone/Android</th></tr>" + righe + "</table>", { headers: { "content-type": "text/html;charset=utf-8", "cache-control": "no-store" } });
    }
    if (u.pathname === "/api/acc/config") return J({ google: GOOGLE_CLIENT_ID || null });
    if (u.pathname.startsWith("/api/acc/")) {
      const len = +(req.headers.get("content-length") || 0);
      if (len > 1600000) return J({ errore: "grande" }, 413);
      return env.UTENTI.get(env.UTENTI.idFromName("utenti")).fetch(req);
    }
    return env.ASSETS.fetch(req);
  },
};
