// Identità simulate stabili, senza credenziali di accesso.
import * as L from './ledger.js';
import {nuovoRating, RATING_INIZIALE} from './config.js';
import lessico from "./lessico_rivali.json" with {type:"json"};
import legami from '../apps/gioco/assets/dati/relazioni.json' with {type:'json'};
import {enigmi, percorsi, rispostaEsatta} from './percorsi.js';
import {percentualeTorneo} from './affinita.js';

const definizioni = [
  ['nora','nora-di-carta','Nora','Libraia di Orione. Segue il filo degli indizi.',14,2,75,18],
  ['milo','milo-blu','Milo','Musicista delle Pleiadi. Prova spesso la prima intuizione.',8,4,50,65],
  ['bea','bea-luce','Beatrice','Illustratrice della Lira. Cerca immagini e associazioni.',12,3,68,48],
  ['teo','teo-rame','Teo','Cartografo di Perseo. Confronta più piste prima di scegliere.',16,2,82,28],
  ['lia','lia-menta','Lia','Botanica di Cassiopea. Esplora volentieri parole insolite.',11,3,63,70],
  ['nico','nico-polare','Nico','Orologiaio del Cigno. Cerca il dettaglio decisivo.',13,2,86,12],
  ["ada", "ada-prisma", "Ada", "Scompone ogni indizio in forme e colori.", 17, 2, 84, 24],
  ["elia", "elia-vento", "Elia", "Cambia rotta quando una pista si raffredda.", 9, 4, 58, 77],
  ["iris", "iris-seta", "Iris", "Raccoglie dettagli piccoli come punti di ricamo.", 15, 2, 79, 20],
  ["leo", "leo-onda", "Leo", "Cerca un ritmo comune tra le parole.", 7, 4, 53, 60],
  ["gine", "gine-salvia", "Ginevra", "Le prime ipotesi nascono dalle cose che crescono.", 18, 2, 81, 35],
  ["ario", "ario-lente", "Ario", "Torna su un indizio prima di chiedere il prossimo.", 20, 5, 85, 14],
  ["maia", "maia-ambra", "Maia", "Si lascia guidare dalle immagini più insolite.", 12, 3, 65, 84],
  ["remo", "remo-faro", "Remo", "Prova una direzione alla volta con pazienza.", 19, 3, 80, 22],
  ["clea", "clea-corda", "Clea", "Segue le associazioni come accordi di una melodia.", 10, 4, 61, 57],
  ["enzo", "enzo-pietra", "Enzo", "Misura con calma la distanza tra due significati.", 21, 2, 89, 13],
  ["zita", "zita-neve", "Zita", "Fa tentativi rapidi e cambia spesso prospettiva.", 8, 3, 57, 79],
  ["aldo", "aldo-sestante", "Aldo", "Cerca riferimenti precisi prima di esporsi.", 16, 3, 83, 27],
  ["ines", "ines-marea", "Ines", "Alterna intuizioni veloci e piste laterali.", 10, 3, 69, 55],
  ["noe", "noe-argilla", "Noè", "Dà forma alle ipotesi un dettaglio alla volta.", 14, 4, 72, 37],
  ["dina", "dina-fiamma", "Dina", "Apre con una parola istintiva e corregge il tiro.", 7, 3, 60, 67],
  ["ivan", "ivan-selce", "Ivan", "Stringe il campo seguendo gli indizi più concreti.", 15, 2, 87, 16],
  ["vera", "vera-foglia", "Vera", "Cerca parentela tra parole apparentemente lontane.", 13, 4, 74, 63],
  ["ugo", "ugo-eco", "Ugo", "Ascolta le somiglianze prima di cambiare pista.", 17, 3, 76, 45],
];
const limiti = {ritmo:[4,30], pazienza:[1,5], precisione:[0,100], curiosita:[0,100]};
const schede = definizioni.map(([id,nick,nome,bio,ritmo,pazienza,precisione,curiosita]) =>
  ({id,nick,nome,bio,ritmo,pazienza,precisione,curiosita}));
const profilo = (p) => ({id:p.id,nick:p.nick,nome:p.nome,bio:p.bio,simulato:true});
export function profiloRivale(uid, schedeAttuali) {
  const p = schedeAttuali.find(p => 'bot:'+p.id === uid);
  return p && profilo(p);
}

// Anche il giocatore inizia con 120 monete. Una sola dotazione per identità.
export async function portafoglioRivale(tx, uid, ora) {
  if (!await esisteRivale(tx,uid)) throw Error('Rivale sconosciuto');
  await L.muoviTxn(tx, uid, {chiave:'inizio-rivale:'+uid, tipo:'dotazione-iniziale', monete:120}, ora);
  return L.leggi(tx,uid);
}

async function classificaDuello(tx, primo, secondo, ora, rif) {
  const attiva = (await tx.get('cfg:eco'))?.scritture;
  const stato = async id => attiva ? L.assicuraTxn(tx,id,ora)
    : {rating:await tx.get('de:'+id) ?? RATING_INIZIALE, duelliClass:0};
  const a=await stato(primo), b=await stato(secondo);
  const rating=nuovoRating(a.rating,b.rating,a.duelliClass,b.duelliClass);
  for (const [id,valore] of [[primo,rating.vincitore],[secondo,rating.perdente]]) {
    if (attiva) await L.muoviTxn(tx,id,{chiave:'rt:'+id+':'+rif,tipo:'duello-classificato',ratingA:valore,rif},ora);
    await tx.put('de:'+id,valore);
  }
}
const statVuote = () => ({partite:0,vinte:0,pari:0});
const schedaKey = id => 'rivali:scheda:'+id;
export async function esisteRivale(st,uid) {
  if (typeof uid !== 'string' || !uid.startsWith('bot:')) return false;
  const id=uid.slice(4);
  return schede.some(p=>p.id===id) || !!await st.get(schedaKey(id));
}
export async function leggiRivali(st, {conArchiviati=false}={}) {
  const [precedenti, salvate] = await Promise.all([st.get('rivali:config'),st.list({prefix:'rivali:scheda:'})]);
  const profili = new Map(schede.map(p=>[p.id,{...p,...precedenti?.[p.id]}]));
  for (const p of salvate.values()) profili.set(p.id,p);
  return [...profili.values()].filter(p=>conArchiviati || p.attivo!==false);
}
export async function calibra(st,b) {
  const azione = b.azione ?? 'modifica';
  if (!['crea','modifica','archivia','riattiva'].includes(azione))
    return {errore:'Operazione sui rivali non valida.',status:400};
  return st.transaction(async tx => {
    const tutti = await leggiRivali(tx,{conArchiviati:true});
    const crea = azione==='crea';
    const corrente = crea ? {id:crypto.randomUUID(),bio:'Rivale del circuito di Allusive.'} : tutti.find(p=>p.id===b.id);
    if (!corrente) return {errore:'Rivale non trovato.',status:404};
    const revisione = corrente.revisione ?? 0;
    if (!crea && b.revisione !== revisione) return {errore:'Il profilo è cambiato. Ricarica prima di salvare.',status:409};
    const prossima = {...corrente,revisione:revisione+1};
    if (azione==='archivia' || azione==='riattiva') {
      prossima.attivo = azione==='riattiva';
    } else {
      if (!Object.entries(limiti).every(([k,[min,max]]) => Number.isInteger(b[k]) && b[k]>=min && b[k]<=max))
        return {errore:'Valori di calibrazione non validi.',status:400};
      const nome = b.nome === undefined ? corrente.nome : b.nome;
      const nick = b.nick === undefined ? corrente.nick : b.nick;
      if (typeof nome!=='string' || !nome.trim() || nome.trim().length>24 || /[<>\p{C}]/u.test(nome) ||
          typeof nick!=='string' || !/^[a-z0-9][a-z0-9_.-]{2,15}$/.test(nick.trim().toLowerCase()))
        return {errore:'Nome da 1 a 24 caratteri e nickname da 3 a 16 (lettere, numeri, punto, trattino o underscore).',status:400};
      prossima.nome=nome.trim();
      prossima.nick=nick.trim().toLowerCase();
      if (prossima.nick!==corrente.nick) {
        if (await tx.get('n:'+prossima.nick) || tutti.some(p=>p.id!==corrente.id && p.nick===prossima.nick))
          return {errore:'Nickname già in uso.',status:409};
        if (corrente.nick) await tx.delete('rivali:nick:'+corrente.nick);
        await tx.put('rivali:nick:'+prossima.nick,corrente.id);
      }
      for (const k of Object.keys(limiti)) prossima[k]=b[k];
    }
    await tx.put(schedaKey(corrente.id),prossima);
    return {ok:true};
  });
}
const scegli = a => a[Math.floor(Math.random()*a.length)];
const radici = s => (s.toLowerCase().match(/[a-zàèéìòù]{4,}/g)||[]).map(w=>w.replace(/[aeio]$/,''));
const base = [...enigmi.values()].map(e=>({parola:e.parola, termini:new Set(radici([
  e.indizi.at(-1), ...Object.keys(legami[e.id] || {}),
].join(' ')))}));
const frequenze = new Map();
for (const e of base) for (const w of e.termini) frequenze.set(w,(frequenze.get(w)||0)+1);

// Definizioni dei sostantivi dal dizionario italiano del gioco. Indicizzazione
// inversa per formulare ipotesi anche sugli enigmi privati nuovi del torneo.
let indiceLessico;
function ipotesiTorneo(indizi,p,usate) {
  if (!indiceLessico) {
    indiceLessico=new Map();
    for (const [parola,definizione] of Object.entries(lessico)) {
      for (const radice of definizione.split(' ')) {
        if (!indiceLessico.has(radice)) indiceLessico.set(radice,[]);
        indiceLessico.get(radice).push(parola);
      }
    }
  }
  const pesi=new Map();
  for (const radice of new Set(radici(indizi.join(' ')))) {
    const parole=indiceLessico.get(radice);
    if (!parole) continue;
    const peso=1/Math.sqrt(parole.length);
    for (const parola of parole) if (!usate.has(parola))
      pesi.set(parola,(pesi.get(parola)||0)+peso);
  }
  const migliori=[...pesi].sort((a,b)=>b[1]-a[1]);
  const ampiezza=Math.random()*100<p.curiosita ? 10 : 1+Math.round((100-p.precisione)/15);
  return scegli(migliori.slice(0,ampiezza))?.[0] ?? ipotesi(indizi,p,usate);
}
// Il selettore riceve solo gli indizi già aperti. Il giudice conosce la soluzione.
function ipotesi(indizi,p,usate) {
  const termini = new Set(radici(indizi.join(' ')));
  const candidati = [];
  for (const e of base) {
    if (usate.has(e.parola)) continue;
    let peso=0;
    for (const t of termini) if (e.termini.has(t)) peso+=Math.log(1+base.length/frequenze.get(t));
    if (peso>0) candidati.push({parola:e.parola,peso});
  }
  candidati.sort((a,b)=>b.peso-a.peso);
  const ampiezza = Math.random()*100 < p.curiosita ? 10 : 1 + Math.round((100-p.precisione)/15);
  return scegli(candidati.slice(0,ampiezza))?.parola ?? scegli(base.filter(e=>!usate.has(e.parola)))?.parola;
}
export function pianoRivale(e,p,{torneo=false}={}) {
  const usate = new Set(), mosse=[];
  let secondi=0;
  for (let i=0;i<18;i++) {
    const indizi = Math.min(e.indizi.length,1+Math.floor(i/p.pazienza));
    const parola = (torneo ? ipotesiTorneo : ipotesi)(e.indizi.slice(0,indizi),p,usate);
    if (!parola) break;
    usate.add(parola);
    secondi+=Math.max(3,Math.round(p.ritmo*(0.7+Math.random()*0.6)));
    const esatta=rispostaEsatta([e.parola,...(e.forme||[])],parola);
    mosse.push({secondi,parola,indizi,esatta});
    if (esatta) break;
  }
  return mosse;
}
export async function valutaMosse(env,e,mosse) {
  const esiti=[];
  for (const m of mosse) esiti.push({...m,percentuale:m.esatta ? 100 :
    await percentualeTorneo(env,e.parola,m.parola,{obbligatoria:true})});
  return esiti;
}

export async function assegnaRivale(st,codice,uid,ora) {
  return st.transaction(async tx=>{
    const d=await tx.get('dl:'+codice);
    if (!d || d.a.id!==uid || !d.casuale || d.b || ora-d.t<5000) return d;
    const chiaveCoda=d.classica ? 'dqc' : 'dq';
    const coda=await tx.get(chiaveCoda)||[];
    if (!coda.some(x=>x.codice===codice && x.id===uid && ora-x.t<40000)) return d;
    const tutti=await leggiRivali(tx);
    const ultimo=await tx.get('rivali:ultimo:'+uid);
    if (!tutti.length) return d;
    let candidati=tutti.length===1 ? tutti : tutti.filter(x=>x.id!==ultimo);
    if (!d.classica) {
      const distanze=await Promise.all(candidati.map(async p=>({
        p, distanza:Math.abs((await tx.get('de:bot:'+p.id) ?? RATING_INIZIALE)-d.elo),
      })));
      const soglia=Math.min(...distanze.map(x=>x.distanza))+100;
      candidati=distanze.filter(x=>x.distanza<=soglia).map(x=>x.p);
    }
    const p=scegli(candidati);
    d.b={...profilo(p),id:'bot:'+p.id,rivale:p.id,bot:true,best:0,tent:0,risolta:false};
    d.passiRivale=pianoRivale(enigmi.get(d.enigma),p);
    d.via=ora;
    await tx.put('rivali:ultimo:'+uid,p.id);
    if (!d.classica) { d.a.visto=ora; await tx.put('rivale-attivo:'+uid,codice); }
    await tx.put(chiaveCoda,coda.filter(x=>x.codice!==codice));
    await tx.put('dl:'+codice,d);
    return d;
  });
}

function conta(stats,id,esito) {
  const s=stats[id] ||= statVuote();
  s.partite++;
  if(esito===1)s.vinte++;
  if(esito===0)s.pari++;
}
export async function partitaRivale(st,env,d,uid,b,ora) {
  const e=enigmi.get(d.enigma), scaduti=d.passiRivale.filter(m=>d.via+m.secondi*1000<=ora);
  const inizio=d.b.tent;
  const dopoResa = ora >= d.via + 1000 * (d.passiRivale.at(-1).secondi + 20);
  if (d.vincitore || (d.classica && !b && scaduti.length===inizio && !dopoResa)) return d;
  const assente=!d.classica && ora-d.a.visto>45000;
  const mosse=assente ? [] : await valutaMosse(env,e,scaduti.slice(inizio));
  return st.transaction(async tx=>{
    const gara=await tx.get('dl:'+d.codice);
    if (!gara || gara.t!==d.t || gara.a.id!==uid || gara.b?.rivale!==d.b.rivale) return null;
    if (gara.vincitore) return gara;
    const bot=gara.b, io=gara.a;
    if (!gara.classica && ora-io.visto>45000) {
      io.arreso=true; gara.motivo='abbandono'; gara.vincitore=bot.nick;
    }
    io.visto=ora;
    for (const m of mosse.slice(Math.max(0,bot.tent-inizio))) {
      if (gara.vincitore) break;
      bot.tent++; bot.best=Math.max(bot.best,m.percentuale||0);
      bot.ultima=m.parola; bot.indizi=m.indizi;
      if (m.esatta) {bot.risolta=true; gara.vincitore=bot.nick;break;}
    }
    if (!gara.vincitore && b) {
      io.best=Math.max(io.best,Math.min(99.99,+b.best||0));
      io.tent=Math.max(io.tent,Math.min(200,Math.floor(+b.tentativi||0)));
      if (b.arreso===true) { io.arreso=true; gara.motivo='resa';gara.vincitore=bot.nick; }
      else if (b.risolta===true && rispostaEsatta([e.parola,...e.forme],b.parola)) {
        io.risolta=true;io.best=100;gara.vincitore=io.nick;
      }
    }
    if (!gara.vincitore && bot.tent===gara.passiRivale.length && dopoResa) {
      bot.arreso=true;gara.motivo='resa';gara.vincitore=io.nick;
      if (!gara.classica && !io.tent) gara.vincitore='-';
    }
    if (gara.vincitore) {
      if (!gara.classica) {
        if (gara.vincitore!=='-') {
          const umana=gara.vincitore===io.nick;
          const vincente=umana?io.id:bot.id, rif='duello:'+gara.codice+':'+gara.t;
          await classificaDuello(tx,vincente,umana?bot.id:io.id,ora,rif);
          if ((await tx.get('cfg:eco'))?.scritture)
            await L.muoviTxn(tx,vincente,{chiave:'premio:'+rif,tipo:'duello',monete:25,rif},ora);
        }
        if (await tx.get('rivale-attivo:'+uid)===gara.codice) await tx.delete('rivale-attivo:'+uid);
      }
      const bilancio=await tx.get('rivali:contro-giocatori')||{};
      conta(bilancio,bot.rivale,gara.vincitore===bot.nick?1:gara.vincitore===io.nick?-1:0);
      await tx.put('rivali:contro-giocatori',bilancio);
    }
    await tx.put('dl:'+gara.codice,gara);
    return gara;
  });
}

// Gli archivi precedenti indicizzavano le fasce di due ore.
const ultimoQuarto = c => c?.quarto ?? (Number.isInteger(c?.slot) ? c.slot * 8 : -1);
export async function incontroCircuito(st,env,ora) {
  const slot=Math.floor(ora/900000);
  if (ultimoQuarto(await st.get('rivali:circuito'))>=slot) return;
  const tutti=await leggiRivali(st);
  if (tutti.length<2) return;
  const a=tutti[slot%tutti.length];
  const b=scegli(tutti.filter(p=>p.id!==a.id));
  const e=enigmi.get(scegli(percorsi.classificata));
  const pa=pianoRivale(e,a), pb=pianoRivale(e,b);
  const fine=Math.min(...[...pa,...pb].filter(m=>m.esatta).map(m=>m.secondi));
  const percorso=async passi=>valutaMosse(env,e,passi.filter(m=>m.secondi<=fine));
  const ma=await percorso(pa), mb=await percorso(pb);
  const best=mosse=>Math.max(0,...mosse.map(m=>m.percentuale||0));
  const diff=Math.sign(best(ma)-best(mb));
  await st.transaction(async tx=>{
    const c=await tx.get('rivali:circuito')||{stat:{},recenti:[]};
    if(ultimoQuarto(c)>=slot)return;
    conta(c.stat,a.id,diff);conta(c.stat,b.id,-diff);
    const idA='bot:'+a.id, idB='bot:'+b.id;
    if (diff) {
      await classificaDuello(tx,diff>0?idA:idB,diff>0?idB:idA,ora,'circuito:'+slot);
      if ((await tx.get('cfg:eco'))?.scritture)
        await L.muoviTxn(tx,diff>0?idA:idB,{chiave:'vittoria-circuito:'+slot,tipo:'duello',monete:25,rif:'circuito:'+slot},ora);
    }
    c.quarto=slot;
    c.recenti=[{ora,a:a.nick,b:b.nick,vincitore:diff>0?a.nick:diff<0?b.nick:null,
      parola:e.parola,mosseA:ma,mosseB:mb},...c.recenti].slice(0,8);
    await tx.put('rivali:circuito',c);
  });
}
// Il torneo weekend storico usa cinque enigmi del proprio catalogo e la stessa
// formula a punti. I risultati maturano in ordine a partire dall'apertura.
export async function weekend(tx,tn,ora,crea=false) {
  if (crea && !tn.weekendRivali) {
    const tutti=await leggiRivali(tx);
    const primo=scegli(tutti), secondo=scegli(tutti.filter(p=>p.id!==primo?.id));
    tn.weekendRivali={};
    for (const p of [primo,secondo].filter(Boolean)) {
      let quando=ora;
      tn.weekendRivali['bot:'+p.id]=tn.enigmi.map(id=>{
        const ultima=pianoRivale(enigmi.get(id),p).at(-1);
        quando+=(ultima.secondi+1)*1000;
        const punti=ultima.esatta && ultima.secondi>=4 ? Math.max(20,100-15*(ultima.indizi-1))+(ultima.secondi<60?10:0) : 0;
        return {quando,punti};
      });
    }
  }
  for (const [id,partite] of Object.entries(tn.weekendRivali || {})) {
    const m=tn.membri[id] ||= {p:0,fatti:[]};
    for (const [i,partita] of partite.entries()) if (partita.quando<=ora && !m.fatti.includes(i)) {
      m.fatti.push(i);
      m.p+=partita.punti;
    }
  }
  return tn;
}

// Il profilo pubblico usa gli stessi identificatori della classifica, anche dopo una rinomina.
export async function profiloGioco(st, nick, id) {
  const tutti = await leggiRivali(st,{conArchiviati:true});
  const p = id ? tutti.find(p=>p.id===id) : tutti.find(p=>p.nick===nick);
  if (!p) return null;
  const [circuito, contro, rating] = await Promise.all([
    st.get('rivali:circuito'),st.get('rivali:contro-giocatori'),st.get('de:bot:'+p.id)]);
  const c=circuito?.stat[p.id] ?? statVuote(), h=contro?.[p.id] ?? statVuote();
  return {...profilo(p),duello:rating ?? RATING_INIZIALE, partite:c.partite+h.partite,
    vittorie:c.vinte+h.vinte, puntiCircuito:c.vinte*3+c.pari, partiteCircuito:c.partite,
    partiteControGiocatori:h.partite, pareggi:c.pari+h.pari};
}

export async function quadro(st,admin=false) {
  const [profili,c,bilancio]=await Promise.all([leggiRivali(st,{conArchiviati:admin}),st.get('rivali:circuito'),st.get('rivali:contro-giocatori')]);
  const rivali=profili.map(p=>{
    const s=c?.stat[p.id]||statVuote();
    return {...(admin?p:profilo(p)),...s,punti:s.vinte*3+s.pari,...(admin?{umani:bilancio?.[p.id]||statVuote()}: {})};
  }).sort((a,b)=>b.punti-a.punti||b.vinte-a.vinte||a.nick.localeCompare(b.nick));
  const recenti=(c?.recenti||[]).map(({ora,a,b,vincitore,mosseA,mosseB})=>({
    ora,a,b,vincitore,tentativiA:mosseA.length,tentativiB:mosseB.length,
  }));
  return {rivali,recenti};
}
