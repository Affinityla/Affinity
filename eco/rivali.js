// I profili appartengono al circuito Classica. Nessun account, portafoglio o rating competitivo.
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
];
const limiti = {ritmo:[4,30], pazienza:[1,5], precisione:[0,100], curiosita:[0,100]};
const schede = definizioni.map(([id,nick,nome,bio,ritmo,pazienza,precisione,curiosita]) =>
  ({id,nick,nome,bio,ritmo,pazienza,precisione,curiosita}));
const profilo = (p) => ({id:p.id,nick:p.nick,nome:p.nome,bio:p.bio,simulato:true});
const statVuote = () => ({partite:0,vinte:0,pari:0});
export async function leggiRivali(st) {
  const personalizzati = await st.get('rivali:config') || {};
  return schede.map(p => ({...p,...personalizzati[p.id]}));
}
export async function calibra(st,b) {
  if (!schede.some(p=>p.id === b.id) || !Object.entries(limiti).every(([k,[min,max]]) =>
    Number.isInteger(b[k]) && b[k]>=min && b[k]<=max)) return {errore:'Valori di calibrazione non validi.',status:400};
  return st.transaction(async tx => {
    const cfg = await tx.get('rivali:config') || {};
    const rev = cfg[b.id]?.revisione || 0;
    if (b.revisione !== rev) return {errore:'Il profilo è cambiato. Ricarica prima di salvare.',status:409};
    cfg[b.id] = Object.fromEntries(Object.keys(limiti).map(k=>[k,b[k]]));
    cfg[b.id].revisione = rev+1;
    await tx.put('rivali:config',cfg);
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
export function pianoRivale(e,p) {
  const usate = new Set(), mosse=[];
  let secondi=0;
  for (let i=0;i<18;i++) {
    const indizi = Math.min(e.indizi.length,1+Math.floor(i/p.pazienza));
    const parola = ipotesi(e.indizi.slice(0,indizi),p,usate);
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
    if (!d || d.a.id!==uid || !d.casuale || !d.classica || d.b || ora-d.t<5000) return d;
    const coda=await tx.get('dqc')||[];
    if (!coda.some(x=>x.codice===codice && x.id===uid && ora-x.t<40000)) return d;
    const tutti=await leggiRivali(tx);
    const ultimo=await tx.get('rivali:ultimo:'+uid);
    const p=scegli(tutti.filter(x=>x.id!==ultimo));
    d.b={...profilo(p),id:'bot:'+p.id,rivale:p.id,bot:true,best:0,tent:0,risolta:false};
    d.passiRivale=pianoRivale(enigmi.get(d.enigma),p);
    d.via=ora;
    await tx.put('rivali:ultimo:'+uid,p.id);
    await tx.put('dqc',coda.filter(x=>x.codice!==codice));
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
  if (d.vincitore || (!b && scaduti.length===inizio && !dopoResa)) return d;
  const mosse=await valutaMosse(env,e,scaduti.slice(inizio));
  return st.transaction(async tx=>{
    const gara=await tx.get('dl:'+d.codice);
    if (!gara || gara.t!==d.t || gara.a.id!==uid || gara.b?.rivale!==d.b.rivale) return null;
    if (gara.vincitore) return gara;
    const bot=gara.b, io=gara.a;
    for (const m of mosse.slice(Math.max(0,bot.tent-inizio))) {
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
    }
    if (gara.vincitore) {
      const bilancio=await tx.get('rivali:contro-giocatori')||{};
      conta(bilancio,bot.rivale,gara.vincitore===bot.nick?1:-1);
      await tx.put('rivali:contro-giocatori',bilancio);
    }
    await tx.put('dl:'+gara.codice,gara);
    return gara;
  });
}

// Una sfida per ciascun evento cron di due ore. Un retry non crea un secondo risultato.
export async function incontroCircuito(st,env,ora) {
  const slot=Math.floor(ora/7200000);
  if ((await st.get('rivali:circuito'))?.slot>=slot) return;
  const tutti=await leggiRivali(st), a=tutti[slot%tutti.length];
  const b=scegli(tutti.filter(p=>p.id!==a.id));
  const e=enigmi.get(scegli(percorsi.classica));
  const pa=pianoRivale(e,a), pb=pianoRivale(e,b);
  const fine=Math.min(...[...pa,...pb].filter(m=>m.esatta).map(m=>m.secondi));
  const percorso=async passi=>valutaMosse(env,e,passi.filter(m=>m.secondi<=fine));
  const ma=await percorso(pa), mb=await percorso(pb);
  const best=mosse=>Math.max(0,...mosse.map(m=>m.percentuale||0));
  const diff=Math.sign(best(ma)-best(mb));
  await st.transaction(async tx=>{
    const c=await tx.get('rivali:circuito')||{stat:{},recenti:[]};
    if(c.slot>=slot)return;
    conta(c.stat,a.id,diff);conta(c.stat,b.id,-diff);
    c.slot=slot;
    c.recenti=[{ora,a:a.nick,b:b.nick,vincitore:diff>0?a.nick:diff<0?b.nick:null,
      parola:e.parola,mosseA:ma,mosseB:mb},...c.recenti].slice(0,8);
    await tx.put('rivali:circuito',c);
  });
}
export async function quadro(st,admin=false) {
  const [profili,c,bilancio]=await Promise.all([leggiRivali(st),st.get('rivali:circuito'),st.get('rivali:contro-giocatori')]);
  const rivali=profili.map(p=>{
    const s=c?.stat[p.id]||statVuote();
    return {...(admin?p:profilo(p)),...s,punti:s.vinte*3+s.pari,...(admin?{umani:bilancio?.[p.id]||statVuote()}: {})};
  }).sort((a,b)=>b.punti-a.punti||b.vinte-a.vinte||a.nick.localeCompare(b.nick));
  const recenti=(c?.recenti||[]).map(({ora,a,b,vincitore,mosseA,mosseB})=>({
    ora,a,b,vincitore,tentativiA:mosseA.length,tentativiB:mosseB.length,
  }));
  return {rivali,recenti};
}
