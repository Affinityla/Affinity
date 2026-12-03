/* AFFINITY · Rete neurale integrata nel gioco (pannello, proposte, valutatore, mappa).
 * Modulo classico eseguito dal caricatore del gioco dopo tutti gli altri. Carica a richiesta i file in ./neural/.
 * Nessun cambiamento a punteggi, monete o salvataggi del gioco: la rete impara solo dalle risposte >= 85 e dalle tue conferme. */
(()=>{'use strict';
const BASE='neural/', VER=(window.__AFFINITY_NEURAL_VER||'1'), KEY_MAP='affinity-neural-map-v1';
const ST=()=>window.AffinityStorage;
let net=null,bridge=null,netLoading=null,puz=null,puzLoading=null,overlay=null,mapFrame=null;
const loadScript=src=>new Promise((ok,ko)=>{const s=document.createElement('script');s.src=BASE+src+'?v='+VER;s.onload=ok;s.onerror=()=>ko(Error('Impossibile caricare '+src));document.head.appendChild(s)});
function ensureNet(){
  if(net)return Promise.resolve(net);
  if(!netLoading)netLoading=(async()=>{
    await loadScript('affinity-neural.js');await loadScript('affinity-neural-bridge.js');
    bridge=await window.AffinityNeuralBridge.autostart(BASE);
    net=window.AffinityNeuralNet;if(!net)throw Error('Rete non disponibile');return net;
  })().catch(e=>{netLoading=null;throw e});
  return netLoading;
}
function ensurePuz(){
  if(puz)return Promise.resolve(puz);
  if(!puzLoading)puzLoading=(async()=>{await loadScript('affinity-neural-puzzles.js');puz=await window.AffinityPuzzles.load({url:BASE});return puz})().catch(e=>{puzLoading=null;throw e});
  return puzLoading;
}
let ap=null,apLoading=null,apError=null,dir=null,asker=null;
function ensureAP(){
  if(ap)return Promise.resolve(ap);
  if(apError)return Promise.reject(apError);
  if(!apLoading)apLoading=(async()=>{
    const r=await fetch('diz/index.json',{method:'HEAD'}).catch(()=>null);
    if(!r||!r.ok)throw Error('dizionario non installato');
    const n=await ensureNet(),P=await ensurePuz();
    window.__affPuz=P;complexityBot(P);
    await loadScript('affinity-clueforge.js');await loadScript('affinity-autopilot.js');
    const CF=window.AffinityClueForge,ex=new Set(gamePuzzles().map(p=>String(p[2]).toLowerCase()));
    try{const wj=await fetch(BASE+'affinity-wordnet-it.json?v='+VER).then(r=>r.json());CF.setWordnet(wj)}catch(e){}
    const T=await ensureTeach().catch(()=>null);
    const PX0=await ensureProg(n);
    ap=window.AffinityAutopilot.create({autore:PX0.autore,net:n,puzzles:P,forge:CF.forge,CF,storage:ST(),base:'diz/',existingTargets:ex,examples:T?(w=>T.examples(w)):null});
    await loadScript('affinity-math.js');await loadScript('affinity-director.js');
    const rep=ap.report;ap.report=(id,out)=>{const p=ap.state.queue.find(q=>q.id===id);const r=rep(id,out);try{dir&&dir.onReport(p,out)}catch(e){}return r};
    const PX=await ensureProg(n);await ensureNlm(T);dir=window.AffinityDirector.create({ap,net:n,teach:T,catalog:gamePuzzles,math:window.AffinityMath,CF,codice:PX.codice,progettista:PX.progettista,sapere:PX.sapere,autore:PX.autore,lingua:PX.lingua,grammar:await ensureGram(),costruttore:await ensureCost(),storage:ST()});
    dir.start({everyMs:15000,firstMs:6000});
    window.__affAp=ap;window.__affTeach=T;window.__affDir=dir;window.__affNetItems=()=>{try{return ap.state.queue.filter(q=>q&&Array.isArray(q.p)&&q.p.length===6&&Array.isArray(q.p[4])&&q.p[4].length>=3).map((q,i)=>({status:'approved',p:q.p,createdAt:q.madeAt||0,sequence:i+1,source:'rete neurale',evidence:(q.used||[]).map(u=>({type:u&&u.type})).filter(e=>e.type)}))}catch(e){return[]}};
    return ap;
  })().catch(e=>{apError=e;apLoading=null;throw e});
  return apLoading;
}
const KEY_G='affinity-growth-v1';
function growthLoad(){try{return JSON.parse(ST().getItem(KEY_G)||'[]')}catch(e){return[]}}
function growthRecord(){try{
  if(!net)return;const ns=net.stats(),ts=teach?teach.stats():null,as=ap?ap.stats():null,g=growthLoad(),day=new Date().toISOString().slice(0,10);
  const row={d:day,l:ns.learnedNodes,o:Math.round(ns.positiveObservations),s:ts?ts.sentences:0,m:as?as.made:0,p:as?as.played:0};
  if(g.length&&g[g.length-1].d===day)g[g.length-1]=row;else g.push(row);
  ST().setItem(KEY_G,JSON.stringify(g.slice(-120)));
}catch(e){}}
setInterval(growthRecord,60000);
function ensureDirector(){return ensureAP().then(()=>dir)}
/* la chat funziona anche senza dizionario: in quel caso il «direttore» è solo il risponditore */
async function ensureAsker(){
  if(dir)return dir;if(asker)return asker;
  try{await ensureAP();if(dir)return dir}catch(e){}
  const n=await ensureNet(),T=await ensureTeach().catch(()=>null);await loadScript('affinity-math.js');await loadScript('affinity-director.js');
  const PX=await ensureProg(n);await ensureNlm(T);asker=window.AffinityDirector.create({ap:null,net:n,teach:T,math:window.AffinityMath,codice:PX.codice,progettista:PX.progettista,sapere:PX.sapere,autore:PX.autore,lingua:PX.lingua,grammar:await ensureGram(),costruttore:await ensureCost(),storage:{getItem:()=>null,setItem:()=>{}}});return asker;
}
let linguaP=null;
let gramP=null;function ensureGram(){if(gramP)return gramP;gramP=(async()=>{try{await loadScript('affinity-grammatica.js');const d=await fetch(BASE+'affinity-grammatica.json?v='+VER).then(r=>r.json());return window.AffinityGrammar.create({data:d,isVerb:async l=>{try{const ap=window.__affAp;if(!ap||!ap.entries)return false;const e=await ap.entries(l);return !!(e&&e.length)}catch(x){return false}}})}catch(e){return null}})();return gramP}
let nlmP=null;async function ensureNlm(T){if(!nlmP)nlmP=(async()=>{try{await loadScript('affinity-nlm.js');const m=await window.AffinityNLM.create(BASE);window.__affNlm=m;return m}catch(e){return null}})();const m=await nlmP;if(m&&T&&!T.__nlm){const old=T.speak;T.speak=(s,o)=>{let r=null;try{r=m.speak(s,o)}catch(e){}return r||old(s,o)};T.__nlm=1}return m}
let costP=null;function ensureCost(){if(costP)return costP;costP=fetch(BASE+'affinity-costruttore.json?v='+VER).then(r=>r.json()).catch(()=>null);return costP}
function ownerOk(){const d=window.__affDir;if(d&&d.ownerSet&&d.ownerSet()&&!d.isOwner()){alert('Solo il mio creatore può farlo: autenticati in chat con «sono Andrei, parola segreta …».');return false}return true}
function ensureLingua(){if(linguaP)return linguaP;linguaP=(async()=>{try{await loadScript('affinity-lingua.js');return await window.AffinityLingua.load({url:BASE})}catch(e){return null}})();return linguaP}
let progExtra=null;
async function ensureProg(n){
  if(progExtra)return progExtra;await loadScript('affinity-progetta.js');const P=window.AffinityProgetta;let cod=null;
  try{const r=await fetch(BASE+'affinity-codice.json?v='+VER);if(r.ok)cod=P.codice(await r.json())}catch(e){}
  let sap=null;try{const r=await fetch(BASE+'affinity-sapere.json?v='+VER);if(r.ok)sap=await r.json()}catch(e){}
  let aut=null;try{await loadScript('affinity-autore.js');const LG=await ensureLingua();aut=window.AffinityAutore.create({net:n,lingua:LG,storage:ST()});const r=await fetch(BASE+'affinity-autore-base.json?v='+VER);if(r.ok)aut.init(await r.json())}catch(e){}
  const pg=P.progettista({net:n,storage:ST()});progExtra={codice:cod,progettista:pg,sapere:sap,autore:aut,lingua:await ensureLingua()};
  try{const k='affinity-progetta-last',L=+(ST().getItem(k)||0);if(Date.now()-L>864e5){ST().setItem(k,String(Date.now()));setTimeout(()=>{try{pg.riprogetta(8);window.AffinityNeuralHost.saveNet()}catch(e){}},30000)}}catch(e){}
  return progExtra;
}
let fonti=null;
async function ensureFonti(){
  if(fonti)return fonti;const n=await ensureNet(),T=await ensureTeach();await loadScript('affinity-fonti.js');
  fonti=window.AffinityFonti.create({teach:T,net:n,storage:ST()});
  try{const r=await fetch(BASE+'fonti.json?v='+VER);if(r.ok)fonti.seed(await r.json())}catch(e){}
  return fonti;
}
setTimeout(()=>{ensureFonti().then(f=>f.auto({everyH:24,max:4,save:()=>window.AffinityNeuralHost.saveNet()})).catch(()=>{})},20000);
let teach=null,teachLoading=null;
function ensureTeach(){
  if(teach)return Promise.resolve(teach);
  if(!teachLoading)teachLoading=(async()=>{const n=await ensureNet();await loadScript('affinity-teach.js');teach=window.AffinityTeach.create({net:n,storage:ST()});await teach.loadBase(BASE+'affinity-base-teach.json?v='+VER);window.__affTeach=teach;setTimeout(()=>{try{teach.learnTatoeba(BASE+'affinity-tatoeba.json?v='+VER).then(r=>{if(r&&r.done&&window.AffinityNeuralHost)try{window.AffinityNeuralHost.saveNet()}catch(e){}})}catch(e){}},4000);return teach})().catch(e=>{teachLoading=null;throw e});
  return teachLoading;
}
/* API per la mappa (iframe stessa origine): stessa rete, stesso archivio del gioco */
window.AffinityNeuralHost={get net(){return net},startWord(){try{const r=ap&&ap.state.recent;if(r&&r.length)return r[r.length-1];const d=gamePuzzles();if(d.length)return String(d[Math.floor(Math.random()*d.length)][2]).toLowerCase()}catch(e){}return 'gatto'},getItem:k=>ST().getItem(k),setItem:(k,v)=>ST().setItem(k,v),saveNet(){try{bridge&&bridge.save&&bridge.save()}catch(e){}}};
/* ---- elenco confermate/rifiutate (stesso formato della mappa) ---- */
const pk=(a,b)=>a<b?a+'|'+b:b+'|'+a;
function userLists(){let u={confirmed:[],rejected:[]};try{const x=JSON.parse(ST().getItem(KEY_MAP)||'null');if(x&&x.confirmed&&x.rejected)u=x}catch(e){}return u}
function saveLists(u){try{ST().setItem(KEY_MAP,JSON.stringify(u))}catch(e){}window.AffinityNeuralHost.saveNet()}
/* ---- stile ---- */
const css=document.createElement('style');css.textContent=`
#affNeu{--bg:#0b0a1c;--card:#16132e;--card2:#1d1940;--line:#2d2752;--tx:#f3efff;--mut:#a39dc6;--gold:#e9c88d;--vio:#a28bff;--ok:#5fe0a0;--bad:#ff7a8e;position:fixed;inset:0;z-index:2147483000;display:none;flex-direction:column;background:radial-gradient(1200px 500px at 50% -120px,#2a1f5c 0%,var(--bg) 60%);color:var(--tx);font:15px/1.45 system-ui,-apple-system,sans-serif}
#affNeu.on{display:flex}
#affNeu header{display:flex;align-items:center;gap:10px;padding:calc(10px + env(safe-area-inset-top)) 14px 10px}
#affNeu header .t{flex:1;min-width:0}#affNeu header b{display:block;color:var(--gold);font-size:17px;letter-spacing:.3px}
#affNeu header small{display:block;color:var(--mut);font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#affNeu .led{width:10px;height:10px;border-radius:50%;background:#6c6890;box-shadow:0 0 0 3px #6c689022}
#affNeu .led.on{background:var(--ok);box-shadow:0 0 10px 2px #5fe0a066}
#affNeu .led.rest{background:var(--gold);box-shadow:0 0 8px 1px #e9c88d55}
#affNeu button{font:inherit;color:inherit;background:var(--card2);border:1px solid var(--line);border-radius:12px;padding:9px 13px;-webkit-tap-highlight-color:transparent}
#affNeu button:active{transform:scale(.97)}
#affNeu button.pri{background:linear-gradient(135deg,#f0d49d,#e0b46a);color:#1a1530;border-color:transparent;font-weight:650}
#affNeu button:disabled{opacity:.5}
#affNeu .body{flex:1;overflow:auto;padding:4px 14px 18px;-webkit-overflow-scrolling:touch}
#affNeu nav{display:flex;border-top:1px solid var(--line);background:#0e0c24ee;padding:6px 6px calc(6px + env(safe-area-inset-bottom));gap:2px}
#affNeu nav button{flex:1;background:none;border:0;border-radius:12px;padding:6px 2px;color:var(--mut);font-size:11px;display:flex;flex-direction:column;align-items:center;gap:2px}
#affNeu nav button i{font-style:normal;font-size:20px;line-height:1}
#affNeu nav button.on{color:var(--tx);background:#2a2360}
#affNeu .card{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:12px 14px;margin:10px 0}
#affNeu .card h3{margin:0 0 6px;font-size:13px;letter-spacing:.8px;text-transform:uppercase;color:var(--mut);font-weight:600}
#affNeu .kpis{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:10px 0}
#affNeu .kpi{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:10px 6px;text-align:center}
#affNeu .kpi b{display:block;font-size:20px;color:var(--gold)}#affNeu .kpi small{color:var(--mut);font-size:11px}
#affNeu .row{display:flex;align-items:center;gap:8px;padding:9px 0;border-bottom:1px solid var(--line)}
#affNeu .row:last-child{border-bottom:0}
#affNeu .row .w{flex:1;min-width:0}
#affNeu .row small,#affNeu small{color:var(--mut)}
#affNeu input,#affNeu textarea{font:inherit;color:inherit;background:#100d26;border:1px solid var(--line);border-radius:12px;padding:10px 12px;width:100%;box-sizing:border-box}
#affNeu .chip{display:inline-block;padding:2px 9px;border-radius:99px;font-size:12px;font-weight:600;white-space:nowrap}
#affNeu .ok{background:#18523a;color:#c4f7dd}#affNeu .mid{background:#5e4f17;color:#ffeaa8}#affNeu .bad{background:#5f1f2d;color:#ffc9d2}
#affNeu .k-piano{background:#2d2a6e;color:#cfc8ff}#affNeu .k-scelta{background:#18523a;color:#c4f7dd}#affNeu .k-scarto{background:#4a3a1a;color:#ffe2a1}#affNeu .k-diagnosi{background:#5f1f2d;color:#ffc9d2}#affNeu .k-indizi,#affNeu .k-feedback{background:#1d3f5e;color:#bfe3ff}#affNeu .k-riposo,#affNeu .k-stallo,#affNeu .k-esito,#affNeu .k-errore{background:#3a3558;color:#d8d3f2}
#affNeu iframe{flex:1;border:0;width:100%;background:#000}
#affNeu p.note{color:var(--mut);font-size:13px;margin:8px 0}
#affNeu .done{opacity:.45}
#affNeu .bar{height:8px;border-radius:99px;background:#241f4a;overflow:hidden;margin-top:4px}#affNeu .bar i{display:block;height:100%;background:linear-gradient(90deg,var(--vio),var(--gold))}
#affNeu .th{padding:8px 0;border-bottom:1px solid var(--line);font-size:13.5px}#affNeu .th:last-child{border:0}#affNeu .th time{color:var(--mut);font-size:11px;margin-left:6px}
#affNeu .chat{display:flex;flex-direction:column;gap:8px;padding:6px 0 12px}
#affNeu .msg{max-width:88%;padding:9px 12px;border-radius:16px;white-space:pre-wrap;word-wrap:break-word}
#affNeu .msg.me{align-self:flex-end;background:#3b2f86;border-bottom-right-radius:5px}
#affNeu .msg.ai{align-self:flex-start;background:var(--card);border:1px solid var(--line);border-bottom-left-radius:5px}
#affNeu .msg details{margin-top:6px;color:var(--mut);font-size:12px}
#affNeu .sug{display:flex;gap:6px;flex-wrap:wrap;margin:6px 0}#affNeu .sug button{padding:6px 10px;font-size:13px;border-radius:99px}
#affNeu .msg{font-size:14.5px;line-height:1.4}
#affNeu .msg.typing{opacity:.6;font-style:italic}
#affNeu .msg .vote{margin-top:8px;display:flex;gap:8px;align-items:center;font-size:12.5px;color:var(--mut)}#affNeu .msg .vote button{background:none;border:1px solid var(--line);border-radius:10px;padding:3px 12px;color:inherit;font-size:15px}
#affNeu .sug button{padding:9px 14px;font-size:14px;background:var(--card);border:1px solid var(--vio);color:#f1ecff}
#affNeu .cwrap{position:fixed;left:0;right:0;top:74px;bottom:calc(60px + env(safe-area-inset-bottom));display:flex;flex-direction:column;z-index:4}
#affNeu .cscroll{flex:1;overflow-y:auto;padding:10px 14px;-webkit-overflow-scrolling:touch}
#affNeu .cbar{display:flex;gap:8px;padding:10px 14px;background:rgba(14,10,32,.95);border-top:1px solid var(--line)}
#affNeu .cbar input{flex:1;min-width:0;font-size:16px;padding:11px 14px;border-radius:99px;border:1px solid var(--line);background:#1a1540;color:inherit}
#affNeu .cbar button{width:46px;border-radius:50%;font-size:18px}
#affNeu .msg .vote .mq{font-size:13px;border-color:var(--vio)}
#affNeu .tag{font-size:11.5px;color:var(--gold);margin-bottom:4px}
#affNeu .sug .mst{flex-basis:100%;font-size:12.5px;opacity:.85;border-style:dashed}
#affNeu .seg{display:flex;gap:5px;margin:8px 0;flex-wrap:wrap}#affNeu .seg button{flex:1 1 auto;min-width:0;padding:8px 10px;font-size:13px;white-space:nowrap}#affNeu .seg button.on{background:var(--vio);color:#10091f;border-color:var(--vio);font-weight:650}
`;document.head.appendChild(css);
const el=(t,p,...k)=>{const e=document.createElement(t);if(p)for(const[a,v]of Object.entries(p)){if(a==='class')e.className=v;else if(a.startsWith('on'))e.addEventListener(a.slice(2),v);else e.setAttribute(a,v)}for(const c of k)e.append(c.nodeType?c:document.createTextNode(c));return e};
const pct=x=>Math.round(x*100)+'%';
/* ---- schede ---- */
const tabs={

 cervello:{label:'Cervello',icon:'🧠',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   b.replaceChildren(el('p',{class:'note'},'Sveglio il cervello…'));
   let D=null,err=null;try{D=await ensureDirector()}catch(e){err=e}
   const n=await ensureNet().catch(()=>null),T=await ensureTeach().catch(()=>null);
   const box=el('div');b.replaceChildren(box);
   const ago=t=>{const s=Math.max(0,(Date.now()-t)/1000|0);return s<60?s+'s fa':s<3600?(s/60|0)+' min fa':(s/3600|0)+' h fa'};
   const draw=()=>{
     growthRecord();
     const ns=n?n.stats():null,ts=T?T.stats():null,as=ap?ap.stats():null;
     const kp=[['Parole',ns?ns.vocab.toLocaleString('it'):'–'],['Frasi lette',ts?ts.sentences.toLocaleString('it'):'–'],['Enigmi pronti',as?String(as.queue):'–']];
     const parts=[el('div',{class:'kpis'},...kp.map(([l,v])=>el('div',{class:'kpi'},el('b',null,v),el('small',null,l))))];
     if(!D){parts.push(el('div',{class:'card'},el('h3',null,'Direttore non attivo'),el('p',{class:'note',style:'margin:0'},'Il Direttore guida i bot e ha bisogno del dizionario ('+(err?err.message:'non installato')+'). La chat «Parla» e l\'Insegna funzionano comunque. Scarica il dizionario con «sh dizionario.sh tutto».')));box.replaceChildren(...parts);return}
     const th=D.thoughts().slice(-10).reverse();
     parts.push(el('div',{class:'card'},el('h3',null,'Cosa sta pensando'),
       ...(th.length?th.map(t=>el('div',{class:'th'},el('span',{class:'chip k-'+t.kind},t.kind),el('time',null,ago(t.t)),el('div',null,t.text))):[el('p',{class:'note',style:'margin:0'},'Ancora nessun pensiero: il primo ciclo parte tra pochi secondi.')]),
       el('button',{class:'pri',style:'margin-top:10px',onclick:async ev=>{const bt=ev.target;bt.disabled=true;bt.textContent='Penso…';try{await D.cycle()}catch(e){}draw()}},'Fai pensare ora')));
     {const G=growthLoad();if(G.length){const f=G[0],l=G[G.length-1],pts=G.map(x=>x.l),mx=Math.max(1,...pts),w=300,h=54;
       const path=pts.map((v,i)=>(G.length>1?i*(w/(G.length-1)):w/2)+','+(h-4-(v/mx)*(h-10))).join(' ');
       const dd=(a,b)=>(b-a>0?'+':'')+(b-a).toLocaleString('it');
       parts.push(el('div',{class:'card'},el('h3',null,'Crescita del cervello'),
         el('div',{class:'row'},el('div',{class:'w'},'Parole su cui ha imparato',el('br'),el('small',null,'dal primo giorno registrato: '+dd(f.l,l.l))),el('b',null,l.l.toLocaleString('it'))),
         el('div',{class:'row'},el('div',{class:'w'},'Frasi lette',el('br'),el('small',null,dd(f.s,l.s)+' da allora')),el('b',null,l.s.toLocaleString('it'))),
         el('div',{class:'row'},el('div',{class:'w'},'Enigmi creati / giocati'),el('b',null,l.m+' / '+l.p)),
         (()=>{const sv=document.createElementNS('http://www.w3.org/2000/svg','svg');sv.setAttribute('viewBox','0 0 '+w+' '+h);sv.style.cssText='width:100%;height:60px;margin-top:6px';
           const pl=document.createElementNS('http://www.w3.org/2000/svg','polyline');pl.setAttribute('points',path);pl.setAttribute('fill','none');pl.setAttribute('stroke','#e9c88d');pl.setAttribute('stroke-width','2.5');sv.appendChild(pl);return sv})(),
         el('small',null,G.length>1?'Andamento delle parole imparate ('+G.length+' giorni registrati).':'Da oggi il Cervello registra ogni giorno quanto cresce.')))}}
     const arms=D.arms();parts.push(el('div',{class:'card'},el('h3',null,'Strategie che sta imparando'),el('p',{class:'note',style:'margin-top:0'},'Prova modi diversi di scegliere le parole e premia quelli che piacciono ai giocatori.'),
       ...arms.map(a=>el('div',{style:'margin:8px 0'},el('div',{style:'display:flex;justify-content:space-between'},el('b',null,a.name),el('small',null,a.n?a.n+' prove · resa '+Math.round(Math.max(0,a.mean)*100)+'%':'non ancora provata')),el('small',null,a.desc),el('div',{class:'bar'},el('i',{style:'width:'+Math.round(Math.max(0.03,Math.min(1,a.mean==null?0.03:a.mean))*100)+'%'}))))));
     parts.push(el('div',{class:'card'},el('h3',null,'I bot guidati dal Direttore'),...D.bots().map(x=>el('div',{class:'row'},el('div',{class:'w'},el('b',null,x.name),el('br'),el('small',null,x.role)),el('span',{class:'chip ok'},x.ok+' ✓'),el('span',{class:'chip '+(x.no?'bad':'mid')},x.no+' ✗')))));
     const ob=D.observe();parts.push(el('div',{class:'card'},el('h3',null,'Come va'),
       el('div',{class:'row'},el('div',{class:'w'},'Enigmi creati / bocciati'),el('b',null,ob.st.made+' / '+ob.st.rejected)),
       el('div',{class:'row'},el('div',{class:'w'},'Giocati / risolti'),el('b',null,ob.st.played+' / '+ob.st.solved)),
       el('div',{class:'row'},el('div',{class:'w'},'Giudizi dei giocatori (ultimi '+ob.fb+')',el('br'),el('small',null,'bello '+Math.round(ob.bello*100)+'% · vago '+Math.round(ob.vago*100)+'% · sbagliato '+Math.round(ob.sbagliato*100)+'%')),el('b',null,'')),
       el('div',{class:'row'},el('div',{class:'w'},'Soglia di rischio accettato',el('br'),el('small',null,'si corregge da sola in base ai giudizi')),el('b',null,Math.round(ap.getMaxRisk()*100)+'%'))));
     parts.push(el('p',{class:'note'},'Il Direttore non è un modello di linguaggio: è un decisore che usa la rete neurale come bussola (distanze tra parole, valutatore di rischio), prova più candidati, sceglie il migliore e impara dai tuoi giudizi. Ogni decisione è scritta qui sopra.'));
     box.replaceChildren(...parts);
   };
   draw();const iv=setInterval(()=>{if(!overlay||!overlay.classList.contains('on')||!box.isConnected){clearInterval(iv);return}draw()},4000);
 }},
 parla:{label:'Parla',icon:'💬',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   b.replaceChildren(el('p',{class:'note'},'Apro la memoria…'));
   let D;try{D=await ensureAsker()}catch(e){b.replaceChildren(el('p',{class:'note'},'Non riesco ad aprire la rete: '+e.message));return}
   const log=el('div',{class:'chat'}),inp=el('input',{placeholder:'Scrivi a Surrexi…',autocapitalize:'none',autocomplete:'off',enterkeyhint:'send'});
   const down=()=>{const sc=log.parentElement;requestAnimationFrame(()=>{try{sc.scrollTop=sc.scrollHeight}catch(e){}})};
   const add=(cls,t,why)=>{const m=el('div',{class:'msg '+cls},t);if(why&&why.length)m.append(el('details',null,el('summary',null,'Come ci sono arrivata'),...why.map(w=>el('div',null,'• '+w))));log.append(m);down();return m};
   const sug=el('div',{class:'sug'});
   const chips=['A che punto sei?','Come funziona il gioco?','Che personaggi ci sono?','Cosa hai imparato?','Dammi un consiglio'];
   const send=async q=>{q=(typeof q==='string'?q:inp.value).trim();if(!q)return;inp.value='';sug.style.display='none';add('me',q);const t=add('ai typing','Surrexi sta pensando…');try{const MA=window.__affMaestro;const rc0=MA&&MA.recall(q);let r=rc0?{text:rc0.a,kind:'vuota'}:await D.ask(q);let from='';
 if(MA){if(r.kind==='vuota'||r.kind==='ignoto'){const rc=rc0;if(rc){r={text:rc.a,kind:'maestro',why:['L\'ho imparata dal Maestro e adesso la so io: non lo disturbo più.']};MA.bump('mem')}else if(MA.isOn()){const x=await MA.ask(q);if(x.a){r={text:x.a,kind:'maestro',why:['Non lo sapevo: l\'ho chiesto al Maestro e adesso la imparo. La prossima volta rispondo io.']};MA.bump('maestro');try{const T=await ensureTeach();T&&T.teach&&T.teach(x.a,{manual:true,minNew:1,minPair:1})}catch(e){}}else if(x.limite)r.text='Oggi il Maestro è stanco (limite giornaliero). Riprova domani.';else if(x.off)r.text=r.text||'Non so ancora rispondere a questo.'}}else MA.bump('auto')}
 t.remove();const m=add('ai',r.text,r.why);if(r.kind==='maestro'&&!rc0)m.prepend(el('div',{class:'tag'},'🎓 appena imparato — la prossima volta rispondo io'));if(r.kind!=='vuota'){const vb=el('div',{class:'vote'},el('span',null,'Risposta giusta?'));const mk=(x,g)=>el('button',{onclick:()=>{try{D.rate(g)}catch(e){}vb.replaceChildren(el('span',null,g?'Grazie, la tengo.':'Segnato: imparo da come me la riformuli.'))}},x);vb.append(mk('👍',true),mk('👎',false));const MM=window.__affMaestro;if(MM&&r.kind!=='maestro')vb.append(el('button',{class:'mq',onclick:async()=>{vb.replaceChildren(el('span',null,'Chiedo al Maestro…'));const rc=MM.recall(q),x=rc?{a:rc.a}:await MM.ask(q);if(x.a){MM.bump(rc?'mem':'maestro');try{const T=await ensureTeach();T&&T.teach&&T.teach(x.a,{manual:true,minNew:1,minPair:1})}catch(e){}const n=add('ai',x.a,['Il Maestro me l\'ha insegnata: adesso la ricordo.']);n.prepend(el('div',{class:'tag'},'🎓 dal Maestro'));vb.remove()}else vb.replaceChildren(el('span',null,x.off?'Il Maestro non è ancora collegato.':x.limite?'Maestro stanco per oggi.':'Il Maestro non risponde. '+(x.det||'')))}},'🎓 Chiedi al Maestro'));m.append(vb)}}catch(er){t.remove();add('ai','Errore: '+er.message)}down()};
   inp.addEventListener('keydown',e=>{if(e.key==='Enter')send()});
   inp.addEventListener('focus',()=>setTimeout(down,300));
   try{const MP=window.__affMaestro;if(MP){const pe=MP.pending().slice(0,25);if(pe.length){ensureTeach().then(T=>{if(T&&T.teach){for(const x of pe)try{T.teach(x,{manual:true,minNew:1,minPair:1})}catch(e){}MP.clearPending(pe.length)}}).catch(()=>{})}}}catch(e){}
   add('ai','Ciao, sono Surrexi 👋\nSono la rete che impara giocando con te. Puoi chiedermi:\n• come sto andando e cosa ho imparato\n• come funziona il gioco\n• chi sono i miei personaggi\n• un consiglio per giocare meglio\n\nScrivi qui sotto oppure tocca un suggerimento.');
   const MA0=window.__affMaestro;if(MA0){const st=el('button',{class:'mst'},'');const up=()=>{st.textContent=(MA0.isOn()?'🎓 Maestro attivo':'🎓 Maestro spento')+' · Surrexi autonoma '+MA0.pct()+'%'};up();st.onclick=()=>{MA0.set(!MA0.isOn());up()};sug.append(st)}
   chips.forEach(c=>sug.append(el('button',{onclick:()=>send(c)},c)));
   const sc=el('div',{class:'cscroll'},log,sug);b.replaceChildren(el('div',{class:'cwrap'},sc,el('div',{class:'cbar'},inp,el('button',{class:'pri',onclick:()=>send()},'➤'))));
 }},
 altro:{label:'Altro',icon:'⚙️',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   const sub=el('div'),seg=el('div',{class:'seg'});
   const go=k=>{for(const x of seg.children)x.classList.toggle('on',x.dataset.k===k);sub.replaceChildren();tabs[k].render(sub)};
   for(const k of ['proposte','enigmi','info'])seg.append(el('button',{'data-k':k,onclick:()=>go(k)},tabs[k].label));
   b.replaceChildren(seg,sub);go('proposte');
 }},
 gioca:{label:'Gioca',icon:'🎮',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   b.replaceChildren(el('p',{class:'note'},'Preparo gli enigmi della rete…'));
   let A;try{A=await ensureAP()}catch(e){b.replaceChildren(el('p',{class:'note'},'Gli enigmi della rete usano il dizionario italiano, che non è ancora installato ('+e.message+'). Scaricalo con «sh dizionario.sh tutto» e mandami i file: preparo io la cartella diz/ da copiare accanto a index.html.'));return}
   const view=el('div');b.replaceChildren(view);
   let shown=1,t0=Date.now(),cur=null,finished=false;
   const status=()=>{const s=A.stats();return el('p',{class:'note'},'In coda: '+s.queue+' · generati oggi: '+s.today+' · risolti: '+s.solved+(s.medianClues?' · indizi mediani: '+s.medianClues:''))};
   const feedbackRow=(solved,usedClues)=>{const row=el('div',{style:'display:flex;gap:6px;flex-wrap:wrap;margin:10px 0'});
     for(const[r,l]of[['bello','👍 Bello'],['vago','😕 Troppo vago'],['sbagliato','⚠ Sbagliato']])row.append(el('button',{onclick:()=>{const out=A.report(cur.id,{solved,cluesUsed:usedClues,ms:Date.now()-t0,rating:r});refreshStats();view.replaceChildren(el('p',null,out&&out.learned?'Grazie! La rete ha imparato '+out.learned+' legami.':'Grazie, segnato.'),el('button',{class:'pri',onclick:draw},'Prossimo enigma'))}},l));return row};
   const how=p=>{const d=el('details',{style:'margin-top:10px'},el('summary',null,'Come è nato questo enigma'));
     d.append(el('p',{class:'note'},'Indizi da: '+p.used.map(u=>u.type+' ('+u.src+')').join(' · ')+'. Fonte: Wikizionario italiano.'));
     for(const c of p.checks)d.append(el('div',{class:'row'},el('span',{class:'chip '+(c.ok?'ok':'bad')},c.bot),el('div',{class:'w'},el('small',null,c.note))));return d};
   const draw=()=>{
     cur=A.peek();shown=1;t0=Date.now();finished=false;
     if(!cur){const btn=el('button',{class:'pri',onclick:async()=>{btn.disabled=true;btn.textContent='Genero…';let n=0;for(let i=0;i<12&&!A.peek();i++){try{const r=await A.step();if(r.made)n++}catch(e){break}}draw()}},'Genera un enigma adesso');
       view.replaceChildren(status(),el('p',null,'Nessun enigma pronto. La rete ne prepara uno ogni pochi secondi mentre il gioco è aperto.'),btn);return}
     const list=el('div'),inp=el('input',{placeholder:'La tua risposta',autocapitalize:'none',autocomplete:'off'}),msg=el('p',{class:'note'},'');
     const paint=()=>{list.replaceChildren(...cur.p[4].slice(0,shown).map((c,i)=>{const rt=(cur._rt=cur._rt||{})[i];
       const side=rt?el('small',{class:'note'},rt):el('span',{style:'display:flex;gap:4px;flex:none'},
         el('button',{class:'rb',title:'Indizio buono',style:'padding:4px 8px',onclick:async()=>{try{await A.rateClue(cur.id,i,'good')}catch(e){}cur._rt[i]='👍';paint()}},'👍'),
         el('button',{class:'rb',title:'Indizio sbagliato o brutto: la rete ne cerca un altro',style:'padding:4px 8px',onclick:async(ev)=>{const b=ev.currentTarget;b.disabled=true;b.textContent='…';let r={};try{r=await A.rateClue(cur.id,i,'bad')}catch(e){r={ok:false,reason:e.message}}
           if(r.replaced){delete cur._rt[i];msg.textContent='Ho sostituito l\'indizio '+(i+1)+' con un altro. Valuta anche il nuovo.'}else{cur._rt[i]='👎 segnato';msg.textContent='Segnato: non lo userò più. '+(r.reason||'')}
           paint();refreshStats()}},'👎'));
       return el('div',{class:'row'},el('span',{class:'chip mid'},String(i+1)),el('div',{class:'w'},c),side)}))};
     const end=(solved)=>{finished=true;inp.disabled=true;shown=5;paint();msg.replaceChildren(el('b',null,solved?'Esatto! ':'La risposta era: '),el('b',{style:'color:#e9c88d'},cur.target),el('p',{class:'note'},'Che te ne pare dell\'enigma?'),feedbackRow(solved,solved?used():5),how(cur));btns.remove()};
     const used=()=>shown;
     const go=()=>{if(finished)return;const g=inp.value.trim();if(!g)return;if(A.matches(cur,g)){end(true)}else{msg.textContent='Non è «'+g+'». Riprova o chiedi un altro indizio.';inp.value=''}};
     const next=el('button',{onclick:()=>{if(shown<5){shown++;paint()}else end(false)}},'Prossimo indizio'),send=el('button',{class:'pri',onclick:go},'Invia'),skip=el('button',{onclick:()=>end(false)},'Mi arrendo');
     const btns=el('div',{style:'display:flex;gap:6px;flex-wrap:wrap;margin:8px 0'},send,next,skip);
     inp.addEventListener('keydown',e=>{if(e.key==='Enter')go()});
     paint();view.replaceChildren(status(),list,el('div',{style:'margin:8px 0'},inp),btns,msg);
   };
   draw();
 }},
 mappa:{label:'Mappa',icon:'🗺️',async render(b){
   b.style.padding='0';b.style.display='flex';b.style.flexDirection='column';b.style.overflow='hidden';
   const seg=el('div',{class:'seg',style:'padding:6px 12px;margin:0;flex:none'}),area=el('div',{style:'flex:1;position:relative;min-height:0;display:flex'});
   b.replaceChildren(seg,area);let atlas=null;
   const go=async k=>{
     for(const x of seg.children)x.classList.toggle('on',x.dataset.k===k);
     if(atlas){try{atlas.destroy()}catch(e){}atlas=null}
     area.replaceChildren(el('p',{class:'note',style:'padding:12px'},'Carico la rete…'));
     try{await ensureNet()}catch(e){area.replaceChildren(el('p',{class:'note',style:'padding:12px'},'Errore: '+e.message));return}
     if(k==='rete'){if(!mapFrame){mapFrame=el('iframe',{src:BASE+'mappa-neurale.html?v='+VER,title:'Mappa neurale'})}area.replaceChildren(mapFrame);return}
     if(k==='novita'){const nf=el('iframe',{src:BASE+'mappa-neurale.html?v='+VER+'&novita=1&t='+Date.now(),title:'Novità della rete'});area.replaceChildren(nf);return}
     try{
       await loadScript('affinity-atlas.js');
       const data=await (await fetch(BASE+'affinity-atlas.json?v='+VER)).json();
       const host=el('div',{style:'flex:1;position:relative;min-height:0'});area.replaceChildren(host);
       atlas=window.AffinityAtlas.mount(host,{data,net,entries:ap?(w=>ap.entries(w)):null});
       window.__affAtlas=atlas;
     }catch(e){area.replaceChildren(el('p',{class:'note',style:'padding:12px'},'Atlante non disponibile: '+e.message))}
   };
   seg.append(el('button',{'data-k':'atlante',onclick:()=>go('atlante')},'Atlante'),el('button',{'data-k':'rete',onclick:()=>go('rete')},'Rete di una parola'),el('button',{'data-k':'novita',onclick:()=>go('novita')},'✨ Novità'));
   go('atlante');
 }},
 insegna:{label:'Insegna',icon:'📚',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   b.replaceChildren(el('p',{class:'note'},'Apro la memoria della rete…'));
   let T;try{T=await ensureTeach()}catch(e){b.replaceChildren(el('p',{class:'note'},'Non riesco ad aprire la rete: '+e.message));return}
   const out=el('div'),stat=el('p',{class:'note'}),log=el('p',{class:'note'}),prog=el('p',{class:'note'});
   function fontiBox(){const box=el('div'),msg=el('p',{class:'note'}),list=el('div'),url=el('input',{placeholder:'Indirizzo https di un file .txt, .md o .py',autocapitalize:'none'});let F=null;
     const draw=()=>{if(!F)return;const st=F.stats();msg.textContent=st.fonti+' fonti · '+st.lette+' già lette · parole nuove imparate da loro: '+st.paroleNuove+(st.ultima?' · ultimo controllo: '+new Date(st.ultima).toLocaleString('it'):'');
       list.replaceChildren(...F.list().map(x=>el('div',{class:'note'},(x.letta?'✓ ':'• ')+x.nome+' ',el('a',{href:'#',onclick:e=>{e.preventDefault();F.remove(x.url);draw()}},'togli'))))};
     ensureFonti().then(f=>{F=f;draw()}).catch(e=>{msg.textContent='Fonti non disponibili: '+e.message});
     box.append(msg,list,url,el('button',{class:'pri',style:'margin:8px 6px 0 0',onclick:async()=>{if(!F)return;const u=url.value.trim();if(u){if(!F.add(u)){msg.textContent='Indirizzo non valido (serve https) o già presente.';return}url.value=''}
       msg.textContent='Controllo le fonti…';const r=await F.update({max:6,save:()=>window.AffinityNeuralHost.saveNet()});
       msg.textContent=r.read.length?('Imparato da '+r.read.length+' fonti: '+r.read.map(x=>x.sentences+' frasi, '+x.newWords+' parole nuove').join(' · ')):(r.errors.length?'Non riesco a leggere: '+r.errors[0].errore+' (sei online?)':'Niente di nuovo da leggere.');draw();refreshStats()}},'Aggiorna ora'));return box}

   const redraw=()=>{const s=T.stats();stat.textContent='La rete ha letto '+s.sentences.toLocaleString('it')+' frasi'+(s.base?' (di cui la conoscenza di base di Allusive)':'')+', testi caricati da te: '+s.texts+' · frasi pronte per '+s.words.toLocaleString('it')+' parole · associazioni imparate: '+s.observed+' · giudizi sulle frasi: '+s.feedback};
   async function readFiles(files){
     const list=[...files],parts=list.filter(f=>/\.part$/i.test(f.name)).sort((a,c)=>a.name.localeCompare(c.name)),rest=list.filter(f=>!/\.part$/i.test(f.name));
     const jobs=[];
     if(parts.length)jobs.push({name:parts.length+' parti .part',blob:new Blob(parts),gz:true});
     for(const f of rest)jobs.push({name:f.name,blob:f,gz:/\.gz$/i.test(f.name)});
     for(const j of jobs){
       try{
         prog.textContent='Leggo '+j.name+'…';let text;
         if(j.gz){if(!window.DecompressionStream)throw Error('questo browser non sa aprire i file compressi');text=await new Response(j.blob.stream().pipeThrough(new DecompressionStream('gzip'))).text()}
         else text=await j.blob.text();
         if(!ownerOk())return;const r=await T.teachAny(text,{onProgress:x=>{prog.textContent='Imparo da '+j.name+': '+Math.round(x*100)+'%'}});
         log.textContent=j.name+': '+r.sentences.toLocaleString('it')+' frasi imparate, '+r.observed+' associazioni nuove'+(r.topPairs.length?' (es. '+r.topPairs.slice(0,4).join(', ')+')':'')+'.';
         window.AffinityNeuralHost.saveNet();
       }catch(e){log.textContent='Non riesco a leggere '+j.name+': '+e.message}
     }
     prog.textContent='';redraw();refreshStats();
   }
   const file=el('input',{type:'file',multiple:'',accept:'.txt,.json,.jsonl,.part,.gz,text/plain'});
   file.addEventListener('change',()=>{if(file.files.length)readFiles(file.files);file.value=''});
   const ta=el('textarea',{rows:'5',placeholder:'Incolla qui un testo (un capitolo, un articolo…)',style:'width:100%;box-sizing:border-box;font:inherit;color:inherit;background:#120f26;border:1px solid #4b4170;border-radius:10px;padding:9px 10px'});
   const seed=el('input',{placeholder:'Una parola (es. mare)'});const res=el('p',{style:'margin:10px 0;font-size:16px'}),fb=el('div');
   async function say(){const L=await ensureLingua(),sw=seed.value.trim()||null;let r=null;if(L&&(!sw||L.hasWord(sw))){const g=L.generate(sw,{tries:8});if(g)r={text:g.text.replace(/\.$/,'')}}if(!r)r=T.speak(sw);fb.replaceChildren();
     if(!r){res.textContent='Con ciò che ha letto finora la rete non sa ancora comporre una frase con questa parola. Insegnale altri testi.';return}
     res.textContent='«'+r.text+'»';
     fb.append(el('button',{onclick:()=>{T.feedback(r.text,true);fb.replaceChildren(el('small',null,'Grazie, la rete rafforza questa frase.'));redraw()}},'👍 Ha senso'),' ',el('button',{onclick:()=>{T.feedback(r.text,false);fb.replaceChildren(el('small',null,'Grazie, la rete la evita.'));redraw()}},'👎 Non ha senso'))}
   out.append(
     el('p',{class:'note'},'Qui insegni alla rete: carica testi dal telefono (libri in .txt, i file .part di libri.sh o del dizionario) oppure incollane uno. La rete tiene le frasi vere per le parole del gioco (le userà come indizi), impara quali parole stanno vicine e costruisce un suo piccolo modello per comporre frasi. Tutto resta sul tuo telefono.'),
     el('div',{class:'row'},el('div',{class:'w'},el('b',null,'Carica file'),el('br'),file)),
     el('p',{class:'note'},'oppure incolla un testo:'),ta,
     el('button',{class:'pri',style:'margin:8px 0',onclick:async()=>{if(!ownerOk())return;const t=ta.value.trim();if(t.length<3){log.textContent='Scrivi almeno una parola.';return}const r=await T.teach(t,{manual:true,minNew:1,minPair:1});ta.value='';window.AffinityNeuralHost.saveNet();log.textContent=r.sentences+' frasi imparate, '+r.observed+' associazioni nuove.';redraw();refreshStats()}},'Insegna questo testo'),
     prog,log,stat,
     el('hr',{style:'border:0;border-top:1px solid #2a2445;margin:14px 0'}),
     el('b',null,'Fonti online (si aggiorna da sola)'),
     el('p',{class:'note'},'Quando il telefono è online la rete legge da sola le fonti nuove o cambiate (al massimo una volta al giorno) e aggiunge parole e associazioni a ciò che sa già: non riparte da zero. Serve internet e il sito deve permettere la lettura dal browser (GitHub raw sì).'),
     fontiBox(),
     el('hr',{style:'border:0;border-top:1px solid #2a2445;margin:14px 0'}),
     el('b',null,'Metti alla prova la rete'),el('p',{class:'note'},'Esperimento: con poco testo le frasi escono ancora imprecise. I tuoi giudizi 👍 e 👎 la correggono.'),
     seed,el('button',{class:'pri',style:'margin:8px 0',onclick:say},'Fammi una frase'),res,fb,
     el('button',{style:'margin-top:14px',onclick:()=>{if(!ownerOk())return;if(confirm('Cancellare tutto ciò che la rete ha letto? (Le associazioni già imparate nella rete restano.)')){T.reset();redraw()}}},'Cancella i testi letti'));
   b.replaceChildren(out);redraw();
 }},
 proposte:{label:'Proposte',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   const inp=el('input',{placeholder:'Scrivi una parola (es. mare, castello, vulcano)',autocapitalize:'none',autocomplete:'off'});
   const out=el('div');const info=el('p',{class:'note'},'La rete propone parole che potrebbero essere collegate. Conferma o rifiuta: impara solo da te, sul tuo telefono.');
   const go=async w=>{
     w=String(w||'').trim().toLowerCase();if(!w)return;out.replaceChildren(el('p',{class:'note'},'Cerco…'));
     let n;try{n=await ensureNet()}catch(e){out.replaceChildren(el('p',{class:'note'},'Errore: '+e.message));return}
     const list=n.propose(w,12,{minScore:0.3}).map(x=>({word:x.b||x.word,score:x.score}));
     if(!list.length){out.replaceChildren(el('p',{class:'note'},'Nessuna proposta per «'+w+'». La parola potrebbe non essere nel vocabolario della rete: prova una forma base (singolare, infinito).'));return}
     const u=userLists(),conf=new Set(u.confirmed),rej=new Set(u.rejected);
     out.replaceChildren(...list.map(x=>{
       const key=pk(w,x.word);const row=el('div',{class:'row'});
       const yes=el('button',{class:'pri','aria-label':'Conferma'},'✓'),no=el('button',{'aria-label':'Rifiuta'},'✗');
       const mark=()=>row.classList.add('done');
       const vote=(ok)=>{const U=userLists();U.confirmed=U.confirmed.filter(k=>k!==key);U.rejected=U.rejected.filter(k=>k!==key);(ok?U.confirmed:U.rejected).push(key);
         try{n.observe(w,x.word,ok?1:0,0.9)}catch(e){}saveLists(U);mark();yes.disabled=no.disabled=true;refreshStats()};
       yes.onclick=()=>vote(true);no.onclick=()=>vote(false);
       if(conf.has(key)||rej.has(key)){mark();yes.disabled=no.disabled=true}
       row.append(el('div',{class:'w'},el('b',null,x.word),el('br'),el('small',null,'affinità '+pct(x.score)+(conf.has(key)?' · già confermata':rej.has(key)?' · già rifiutata':''))),yes,no);return row}));
   };
   const btn=el('button',{class:'pri',onclick:()=>go(inp.value)},'Suggerisci');
   inp.addEventListener('keydown',e=>{if(e.key==='Enter')go(inp.value)});
   const rnd=el('button',{onclick:()=>{const d=gamePuzzles();if(!d.length)return;const p=d[Math.floor(Math.random()*d.length)];inp.value=String(p[2]).toLowerCase();go(inp.value)}},'Parola a caso dagli enigmi');
   b.replaceChildren(el('div',{style:'display:grid;gap:8px;margin:8px 0'},inp,el('div',{style:'display:flex;gap:8px'},btn,rnd)),info,out);
 }},
 enigmi:{label:'Enigmi',async render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   b.replaceChildren(el('p',{class:'note'},'Carico il valutatore…'));
   let P;try{P=await ensurePuz()}catch(e){b.replaceChildren(el('p',{class:'note'},'Errore: '+e.message));return}
   const seeds=botSeeds();
   const tgt=el('input',{placeholder:'Parola obiettivo',autocapitalize:'none'}),cl=[0,1,2,3,4].map(i=>el('input',{placeholder:'Indizio '+(i+1)+(i===0?' (il più difficile)':''),autocapitalize:'none'}));
   const res=el('div');
   const show=(r,into)=>{into.replaceChildren(el('div',{class:'row'},el('span',{class:'chip '+(r.verdict==='ok'?'ok':r.verdict==='incerto'?'mid':'bad')},r.verdict),el('div',{class:'w'},'Rischio di non essere risolvibile: ',el('b',null,pct(r.risk)),el('br'),el('small',null,'posizione della risposta: '+(r.rank!=null?'#'+r.rank:'n.d.')))));
     if(r.ranks)into.append(el('p',{class:'note'},'Posizione dell\'obiettivo indizio dopo indizio: '+r.ranks.map(x=>'#'+x).join(' → ')))};
   const run=el('button',{class:'pri',onclick:()=>{const t=tgt.value.trim(),c=cl.map(x=>x.value.trim()).filter(Boolean);if(!t||c.length<2){res.replaceChildren(el('p',{class:'note'},'Scrivi l\'obiettivo e almeno due indizi.'));return}
     try{show(P.assess(t,c),res)}catch(e){res.replaceChildren(el('p',{class:'note'},'Errore: '+e.message))}}},'Valuta');
   const list=el('div');
   const scan=el('button',{onclick:()=>{list.replaceChildren(el('p',{class:'note'},'Valuto '+seeds.length+' enigmi…'));
     setTimeout(()=>{const rows=[];for(const q of seeds){try{const r=P.assess(q.p[2],q.p[4]);rows.push({q,r})}catch(e){}}
       rows.sort((a,b)=>b.r.risk-a.r.risk);const cnt={ok:0,incerto:0,rischioso:0};rows.forEach(x=>cnt[x.r.verdict]++);
       list.replaceChildren(el('p',{class:'note'},'Su '+rows.length+': '+cnt.ok+' ok · '+cnt.incerto+' incerti · '+cnt.rischioso+' rischiosi. Dal più rischioso:'),...rows.slice(0,40).map(({q,r})=>el('div',{class:'row'},el('span',{class:'chip '+(r.verdict==='ok'?'ok':r.verdict==='incerto'?'mid':'bad')},pct(r.risk)),el('div',{class:'w'},el('b',null,q.p[2]),el('br'),el('small',null,q.p[4].join(' · '))))))},30)}},'Controlla gli enigmi dei bot ('+seeds.length+')');
   b.replaceChildren(el('p',{class:'note'},'Stima quanto un enigma rischia di essere troppo difficile o ambiguo. Validato su 342 enigmi reali (AUC 0,85): è una stima, non una garanzia.'),
     el('div',{style:'display:grid;gap:6px'},tgt,...cl,run),res,el('hr',{style:'border-color:#2a2445;margin:14px 0'}),scan,list);
 }},
 info:{label:'Info',render(b){
   b.style.padding='';b.style.display='';b.style.overflow='';
   const box=el('div');b.replaceChildren(box);
   const draw=async()=>{let n=null;try{n=await ensureNet()}catch(e){box.replaceChildren(el('p',{class:'note'},'Errore: '+e.message));return}
     const s=n.stats(),u=userLists();
     box.replaceChildren(
       el('div',{class:'row'},el('div',{class:'w'},'Parole nel vocabolario',el('br'),el('small',null,'collegamenti noti nel grafo: '+s.knownEdges.toLocaleString('it')+' (WordNet + geografia)')),el('b',null,s.vocab.toLocaleString('it'))),
       el('div',{class:'row'},el('div',{class:'w'},'Parole su cui ha imparato da te'),el('b',null,String(s.learnedNodes))),
       el('div',{class:'row'},el('div',{class:'w'},'Conferme / rifiuti tuoi'),el('b',null,u.confirmed.length+' / '+u.rejected.length)),
       el('div',{class:'row'},el('div',{class:'w'},'Osservazioni dalle partite (punteggio ≥ 85)'),el('b',null,String(bridge&&bridge.observed?bridge.observed():0))),
       ...(ap?[el('div',{class:'row'},el('div',{class:'w'},'Enigmi della rete',el('br'),el('small',null,'creati '+ap.stats().made+' · bocciati dai bot '+ap.stats().rejected+' · giocati '+ap.stats().played)),el('b',null,String(ap.stats().queue)+' in coda'))]:[]),
       el('p',{class:'note'},'Come funziona: un encoder addestrato su WordNet e geografia porta le parole in uno spazio dove le parole collegate stanno vicine; ogni parola può poi imparare un piccolo vettore dalle tue partite e dalle tue conferme. I dati di gioco (statistiche, enigmi, giudizi, chat) vengono inviati al tuo server per migliorare la IA; nessun dato personale, e puoi spegnere l\'invio qui sotto. Non è un modello linguistico e non “capisce”: stima somiglianze. Nei test su collegamenti nascosti trova la parola giusta tra le prime 10 nel 47% dei casi per parole viste, 21% per parole mai viste.'),
       ...(window.__affSync?[el('div',{class:'row'},el('div',{class:'w'},'Invio automatico dei dati a Claude',el('br'),el('small',null,window.__affSync.text())),el('b',null,window.__affSync.isOn()?'attivo':'spento')),el('button',{style:'margin:10px 8px 0 0',onclick:()=>{window.__affSync.set(!window.__affSync.isOn());draw()}},window.__affSync.isOn()?'Spegni invio automatico':'Accendi invio automatico'),el('button',{style:'margin:10px 8px 0 0',onclick:()=>{window.__affSync.now(true).then(draw)}},'Invia adesso')]:[]),
       el('button',{class:'pri',style:'margin:10px 8px 0 0',onclick:()=>exportData(false)},'Esporta dati per Claude, leggero (n. '+(()=>{try{return (parseInt(ST().getItem('affinity-feedback-num')||'4',10)||4)+1}catch(e){return 5}})()+')'),
       el('button',{style:'margin:10px 8px 0 0',onclick:()=>exportData(true)},'Backup completo della rete'),
       el('button',{onclick:()=>{if(!ownerOk())return;if(confirm('Cancellare tutto ciò che la rete ha imparato da te? (Il modello di base resta.)')){n.reset();saveLists({confirmed:[],rejected:[]});draw()}}},'Azzera apprendimento personale'));};
   draw();window.__affNeuRefresh=draw;
 }}
};
async function exportData(full){
  try{
    const n=await ensureNet();
    const NK='affinity-feedback-num';let num=4;try{num=parseInt(ST().getItem(NK)||'4',10)||4}catch(e){}if(!full)num++;const rd=(k)=>{try{return JSON.parse(ST().getItem(k)||'[]')}catch(e){return[]}};
     const data={app:'AFFINITY-neural-export',formato:1,numero:num,versione:'0.88',data:new Date().toISOString(),statistiche:n.stats(),liste:userLists(),osservazioni:bridge&&bridge.observed?bridge.observed():0,enigmi_rete:ap?ap.exportState():null,riesami:rd('affinity-riesami-v1'),indizi_gioco:rd('affinity-indizi-v1'),chat:(()=>{try{const d=window.__affDir;return d&&d.chatReport?d.chatReport():null}catch(e){return null}})()};
     if(full){data.stato=n.exportState()}else{try{const es=n.exportState();data.stato={leggero:true,savedAt:es&&es.savedAt,v:es&&es.v}}catch(e){}}
     const done=()=>{try{if(!full)ST().setItem(NK,String(num))}catch(e){}try{refreshStats()}catch(e){}};
    const file=new File([JSON.stringify(data)],full?'affinity-backup-rete-completo.json':'affinity-feedback-rete-'+String(num).padStart(3,'0')+'.json',{type:'application/json'});
    if(navigator.canShare&&navigator.canShare({files:[file]})){try{await navigator.share({files:[file]});done();return}catch(e){if(e&&e.name==='AbortError')return}}
    const a=document.createElement('a');a.href=URL.createObjectURL(file);a.download=file.name;document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(a.href),4000);done();
  }catch(e){alert('Esportazione non riuscita: '+e.message)}
}
async function buildSyncData(){
  const n=await ensureNet();const rd=(k)=>{try{return JSON.parse(ST().getItem(k)||'[]')}catch(e){return[]}};
  let num=4;try{num=parseInt(ST().getItem('affinity-feedback-num')||'4',10)||4}catch(e){}
  const data={maestro_qa:(()=>{try{return JSON.parse(window.AffinityStorage.getItem('affinity-maestro-qa')||'[]').slice(-200)}catch(e){return[]}})(),app:'AFFINITY-neural-sync',formato:1,numero:num,versione:window.__affVer||'1.41',data:new Date().toISOString(),statistiche:n.stats(),liste:userLists(),osservazioni:bridge&&bridge.observed?bridge.observed():0,enigmi_rete:ap?ap.exportState():null,riesami:rd('affinity-riesami-v1'),indizi_gioco:rd('affinity-indizi-v1'),chat:(()=>{try{const d=window.__affDir;return d&&d.chatReport?d.chatReport():null}catch(e){return null}})()};
  try{const es=n.exportState();data.stato={leggero:true,savedAt:es&&es.savedAt,v:es&&es.v}}catch(e){}
  return data;
}
window.__affBuildExport=buildSyncData;
function refreshStats(){try{window.__affNeuRefresh&&window.__affNeuRefresh()}catch(e){}}
function gamePuzzles(){try{const d=JSON.parse(document.getElementById('data').textContent);return Array.isArray(d.p)?d.p:[]}catch(e){return[]}}
function botSeeds(){try{return JSON.parse(document.getElementById('affinityBotRiddleSeeds-v29')?.textContent||'[]').filter(q=>q.status==='approved'&&Array.isArray(q.p)&&q.p.length===6&&Array.isArray(q.p[4])&&q.p[4].length===5)}catch(e){return[]}}
/* ---- overlay ---- */
const MAIN=['cervello','gioca','parla','insegna','mappa','altro'];
function led(){const L=overlay&&overlay.querySelector('.led'),sub=overlay&&overlay.querySelector('header small');if(!L)return;
  const on=!!dir,q=ap?ap.stats().queue:0;L.className='led '+(on?'on':'');
  if(sub)sub.textContent=on?('Direttore attivo · '+q+' enigmi pronti'):'Rete pronta · Direttore in attesa del dizionario'}
function open(tab){
  if(!overlay){
    overlay=el('div',{id:'affNeu',role:'dialog','aria-label':'Rete neurale'});
    const head=el('header',null,el('span',{class:'led'}),el('div',{class:'t'},el('b',null,'Surrexi · Cervello'),el('small',null,'')),el('button',{'aria-label':'Chiudi',onclick:()=>overlay.classList.remove('on')},'✕'));
    const nav=el('nav'),body=el('div',{class:'body'});overlay.append(head,body,nav);overlay._nav=nav;overlay._body=body;
    for(const k of MAIN)nav.append(el('button',{'data-tab':k,onclick:()=>show(k)},el('i',null,tabs[k].icon),tabs[k].label));
    document.body.appendChild(overlay);setInterval(led,3000);
  }
  overlay.classList.add('on');show(tab||'cervello');led();
}
function show(k){
  for(const b of overlay._nav.children)b.classList.toggle('on',b.dataset.tab===k);
  const body=overlay._body;body.scrollTop=0;
  /* ogni scheda scrive solo finché è quella aperta: una scheda lenta non può più coprire la successiva */
  const tok=overlay._tok=(overlay._tok||0)+1,live=()=>overlay._tok===tok;
  body.style.padding='';body.style.display='';body.style.overflow='';
  const b=new Proxy(body,{get(t,p){if(p==='replaceChildren')return(...a)=>{if(live())t.replaceChildren(...a)};if(p==='style')return live()?t.style:{};const v=t[p];return typeof v==='function'?v.bind(t):v},set(t,p,v){if(live())t[p]=v;return true}});
  Promise.resolve(tabs[k].render(b)).catch(e=>b.replaceChildren(el('p',{class:'note'},'Errore: '+e.message)));
}
/* ---- bot della complessità: misura ogni enigma e sceglie a caso, ma tra quelli adatti all'abilità del giocatore ---- */
const CXK='affinity-cx-v1';
function cxLoad(){try{return JSON.parse(ST().getItem(CXK)||'{}')||{}}catch(e){return{}}}
function cxSave(m){try{ST().setItem(CXK,JSON.stringify(m))}catch(e){}}
const DLAB={easy:.15,normal:.4,hard:.6,expert:.8,legendary:.9,mythic:.95,impossible:1};
function abilityNow(){ // 0 (principiante) … 1 (esperto), dalle ultime partite e dal livello adattivo
  let tier=1;try{const x=JSON.parse(ST().getItem('affinity-adaptive-v15')||'{}');if(Number.isInteger(x.tier))tier=x.tier}catch(e){}
  let r=.5;try{const h=JSON.parse(ST().getItem('affinity-hint-history')||'[]').filter(x=>x&&x.outcome).slice(-10);if(h.length>=3)r=h.reduce((s,x)=>s+(x.outcome==='solved'?((x.hintsShown||1)<=2&&(x.attempts||9)<=4?1:.5):0),0)/h.length}catch(e){}
  return Math.max(0,Math.min(1,.6*[.25,.5,.75][tier]+.4*r));
}
window.affinityAbility=abilityNow;
window.affinityAdaptiveRank=function(cands){
  try{const cx=cxLoad(),a=abilityNow();
    // ordine casuale PESATO: la vicinanza alla difficoltà adatta aumenta la probabilità, ma ogni enigma può uscire
    return cands.map(p=>{const c=cx[p[0]]?cx[p[0]][0]:(DLAB[p[3]]??.4),w=Math.exp(-Math.pow((c-a)/.25,2))+.08;return{p,k:Math.pow(Math.random(),1/w)}}).sort((x,y)=>y.k-x.k).map(x=>x.p);
  }catch(e){return cands}
};
function complexityBot(P){
  if(window.__affCxRun)return;window.__affCxRun=true;
  const tick=()=>{try{
    const m=cxLoad(),todo=gamePuzzles().filter(q=>!m[q[0]]||m[q[0]][1]!==1);
    if(!todo.length){window.__affCxDone=Object.keys(m).length;return}
    for(const q of todo.slice(0,25)){let c=DLAB[q[3]]??.4;
      try{const r=P.assess(q[2],q[4]);const risk=Math.min(1,(r.risk||0)/.55),rk=Math.min(1,Math.log10((r.rank||1)+1)/3.5),len=Math.min(1,(q[4][0]||'').length/130);c=Math.max(0,Math.min(1,.5*risk+.35*rk+.15*(1-len)))}catch(e){}
      m[q[0]]=[+c.toFixed(3),1]}
    cxSave(m);setTimeout(tick,1500);
  }catch(e){}};
  setTimeout(tick,3000);
}
window.AffinityNeuralUI={open,ensureNet,ensurePuz,tabs};
/* ---- ingresso nella home ---- */
function addCard(){
  if(document.getElementById('affinityNeuralOpen'))return;
  const home=document.getElementById('homeview');if(!home)return;
  const btn=el('button',{id:'affinityNeuralOpen',type:'button',class:'modecard','data-art':'classic',style:'width:100%;margin:14px 0',onclick:()=>open('cervello')},el('strong',null,'🧠 SURREXI · RETE NEURALE'),el('span',null,'Enigmi della rete · proposte · mappa a gesture'));
  const anchor=document.getElementById('affinityBotOpen')||home.querySelector('.hero');
  if(anchor)anchor.insertAdjacentElement('afterend',btn);else home.prepend(btn);
}
const start=()=>{addCard();setTimeout(addCard,1500);setTimeout(addCard,4000);
  /* la rete parte in silenzio a gioco pronto, così impara dalle partite anche senza aprire il pannello */
  (window.requestIdleCallback||(f=>setTimeout(f,2500)))(()=>{ensureNet().then(()=>ensureAP()).catch(()=>{})})};
if(document.documentElement.dataset.affinityReady==='true')start();else window.addEventListener('affinity-ready',start,{once:true});
})();
