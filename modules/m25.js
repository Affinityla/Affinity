/* AFFINITY · ux2 (0.88): conferma Rivela nel gioco, tendine chiudibili, profilo (gradi, badge, cornici, record,
   trofei), negozio cosmetico, missioni più chiare, impostazioni ripulite.
   Gira nello stesso ambito degli altri moduli: usa S, save, level, fmt, el, navigate, finish, renderStats. */
(function(){
'use strict';
const $=id=>document.getElementById(id);
const E=(tag,txt,cls)=>{const a=document.createElement(tag);if(txt!==undefined&&txt!==null)a.textContent=txt;if(cls)a.className=cls;return a};
const KEY='affinity-profilo-v1';
const ST=()=>{try{return AffinityStorage}catch(e){return localStorage}};
const pad=n=>String(n).padStart(2,'0');
const dayKey=(d=new Date())=>d.getFullYear()+'-'+pad(d.getMonth()+1)+'-'+pad(d.getDate());

/* ---------- stile ---------- */
const css=document.createElement('style');css.textContent=`
#affAsk{position:fixed;inset:0;z-index:99999;display:flex;align-items:center;justify-content:center;background:rgba(5,4,16,.72);padding:22px}
#affAsk .box{max-width:340px;width:100%;background:#1a1731;border:1px solid #8e765a;border-radius:18px;padding:20px;box-shadow:0 18px 60px #000a;color:#f5f7ff}
#affAsk h3{margin:0 0 8px;color:#e8c67d;font-size:1.15rem}#affAsk p{margin:0 0 16px;opacity:.88}
#affAsk .row{display:flex;gap:10px}#affAsk .row button{flex:1;padding:12px;border-radius:12px;font:inherit;font-weight:700;border:1px solid #8e765a;background:#26214a;color:#fff}
#affAsk .row button.go{background:#e8c67d;color:#241a05;border-color:#e8c67d}
.affClose{display:block;width:100%;margin:10px 0 0;padding:10px;border-radius:12px;border:1px solid #586a9b;background:#161a33;color:#c9d3f5;font:inherit}
details[open]>summary{position:sticky;top:0;z-index:3;background:#161330;padding:8px 6px;border-radius:10px}
.affHero{display:flex;gap:14px;align-items:center;margin-bottom:10px}
.affAv{width:76px;height:76px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:38px;background:#241f4d;flex:none;position:relative}
.fr0{box-shadow:0 0 0 3px #46406f}.fr1{box-shadow:0 0 0 4px #b07a45,0 0 14px #b07a4566}.fr2{box-shadow:0 0 0 4px #c6cddf,0 0 14px #c6cddf55}
.fr3{box-shadow:0 0 0 4px #f0c85a,0 0 20px #f0c85a88}.fr4{box-shadow:0 0 0 4px #5ae0ff,0 0 22px #5ae0ffaa,inset 0 0 12px #5ae0ff55}
.fr5{box-shadow:0 0 0 4px #ff7a3d,0 0 24px #ff7a3daa}.fr6{box-shadow:0 0 0 4px #b46cff,0 0 26px #5ae0ffaa}
.fr7{background:conic-gradient(#ff6ad5,#ffd36a,#5ae0ff,#8a6cff,#ff6ad5);padding:4px}.fr7>span{display:flex;width:100%;height:100%;border-radius:50%;background:#241f4d;align-items:center;justify-content:center}
.affRank{font-size:1.2rem;font-weight:800;color:#e8c67d}.affSub{opacity:.75;font-size:.85rem}
.affBadges{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0}.affB{width:48px;height:48px;border-radius:14px;background:#201c40;border:1px solid #3d3868;display:flex;align-items:center;justify-content:center;font-size:24px;position:relative}
.affB.off{filter:grayscale(1);opacity:.35}.affSec{margin:16px 0 8px;font-weight:800;color:#e8c67d;letter-spacing:.04em;font-size:.82rem;text-transform:uppercase}
.affGrid{display:grid;grid-template-columns:1fr 1fr;gap:8px}.affCard{padding:12px;border-radius:14px;background:#1a1731;border:1px solid #3d3868}
.affCard strong{display:block;font-size:1.35rem}.affCard small{opacity:.75}
.affBar{height:8px;border-radius:5px;background:#2a2550;overflow:hidden;margin:6px 0}.affBar>i{display:block;height:100%;background:linear-gradient(90deg,#8a6cff,#e8c67d)}
.affRow{display:flex;gap:10px;align-items:center;padding:11px 12px;border-radius:14px;background:#1a1731;border:1px solid #3d3868;margin-bottom:8px}
.affRow .ic{font-size:26px;width:38px;text-align:center;flex:none}.affRow .tx{flex:1;min-width:0}.affRow b{display:block}.affRow small{opacity:.75}
.affRow button{padding:8px 12px;border-radius:10px;border:1px solid #8e765a;background:#26214a;color:#fff;font:inherit;flex:none}
.affRow button.on{background:#e8c67d;color:#241a05}.affRow button:disabled{opacity:.45}
.affMis{padding:13px;border-radius:16px;background:#1a1731;border:1px solid #3d3868;margin-bottom:10px}
.affMis .top{display:flex;justify-content:space-between;gap:8px;align-items:center}.affMis .rar{font-size:.72rem;padding:2px 8px;border-radius:9px;background:#2a2550;text-transform:uppercase}
.rar-common{color:#b8c0e0}.rar-rare{color:#6ac7ff}.rar-epic{color:#c18bff}.rar-legendary{color:#ffc65a}.rar-mythic{color:#ff7a8a}
.affMis .rw{font-size:.85rem;opacity:.85}.affMis button{margin-top:8px;padding:9px 14px;border-radius:10px;border:1px solid #8e765a;background:#26214a;color:#fff;font:inherit}
`;document.head.append(css);

/* ---------- dialogo interno (niente popup del browser) ---------- */
window.affAsk=function(title,msg,okLabel,onOk,cancelLabel){
  const old=$('affAsk');if(old)old.remove();
  const w=E('div');w.id='affAsk';const b=E('div',null,'box');w.append(b);
  b.append(E('h3',title),E('p',msg||''));const r=E('div',null,'row');
  const no=E('button',cancelLabel||'Annulla');no.type='button';const ok=E('button',okLabel||'Conferma','go');ok.type='button';
  no.onclick=()=>w.remove();ok.onclick=()=>{w.remove();try{onOk&&onOk()}catch(e){console.error(e)}};
  w.addEventListener('pointerdown',e=>{if(e.target===w)w.remove()});
  r.append(no,ok);b.append(r);document.body.append(w);ok.focus();
};
const reveal=$('reveal');
if(reveal)reveal.onclick=()=>{
  if(R.end)return;
  window.affAsk('Sei sicuro di volerlo rivelare?','Se riveli la soluzione non riceverai premi per questo enigma.','Rivela',()=>{Adaptive.observe(R,mode,'revealed');R.end='revealed';R.h=5;store();render()},'Annulla');
};

/* ---------- tendine chiudibili ---------- */
function decorate(d){
  if(d.dataset.affX||d.closest('#affNeu'))return;d.dataset.affX='1';
  const b=E('button','▲ Chiudi','affClose');b.type='button';b.onclick=()=>{d.open=false;d.scrollIntoView({block:'nearest',behavior:'smooth'})};
  d.append(b);
}
function sweepDetails(root){(root||document).querySelectorAll('details').forEach(decorate)}
new MutationObserver(m=>{for(const x of m)for(const n of x.addedNodes)if(n.nodeType===1){if(n.tagName==='DETAILS')decorate(n);else if(n.querySelectorAll)sweepDetails(n)}}).observe(document.body,{childList:true,subtree:true});
sweepDetails();
document.addEventListener('pointerdown',e=>{ // un tocco fuori chiude le tendine "Studio e laboratori"
  const t=$('affTools30');if(t&&t.open&&!e.target.closest('#affTools30'))t.open=false;
});
const drop=$('uxDropdown');if(drop&&!drop.querySelector('.affClose')){const c=E('button','✕ Chiudi menu','affClose');c.type='button';c.onclick=()=>{drop.hidden=true;const m=$('uxMenu');if(m)m.setAttribute('aria-expanded','false')};drop.append(c)}

/* ---------- enigmi dei bot: pulsante Aggiorna ---------- */
{const sec=$('affinityBotSection'),cl=$('affinityBotClose');
 if(sec&&cl&&!$('affinityBotRefresh')){const r=E('button','↻ Aggiorna ora');r.id='affinityBotRefresh';r.type='button';r.style.cssText='margin-left:8px;padding:9px 13px;border-radius:10px;border:1px solid #80deed;background:#203650;color:#fff;font:inherit';r.onclick=()=>{try{AffinityBotRiddleCatalog.refresh()}catch(e){}};cl.after(r)}}

/* ---------- valutazione di ogni indizio nel gioco principale ---------- */
const FKEY='affinity-indizi-v1';
const rdF=()=>{try{return JSON.parse(ST().getItem(FKEY)||'[]')}catch(e){return[]}};
function rateClueMain(i,v,text){
  const L=rdF();const p=byId[R.id];
  const k=L.findIndex(x=>x.id===R.id&&x.i===i);const row={t:Date.now(),id:R.id,target:p?p[2]:null,i,text,v,mode};
  if(k>=0)L[k]=row;else L.push(row);
  try{ST().setItem(FKEY,JSON.stringify(L.slice(-800)))}catch(e){}
}
function rateButtons(){
  const host=$('clues');if(!host)return;const L=rdF();
  host.querySelectorAll('.clue:not(.locked)').forEach((d,i)=>{
    if(d.querySelector('.affRate'))return;
    const text=d.querySelector('span')?.textContent||'';const prev=L.find(x=>x.id===R.id&&x.i===i);
    const w=E('span',null,'affRate');w.style.cssText='display:inline-flex;gap:4px;margin-left:8px;flex:none';
    const mk=(sym,v,t)=>{const b=E('button',sym);b.type='button';b.title=t;b.style.cssText='padding:2px 7px;border-radius:9px;border:1px solid #3d3868;background:'+(prev&&prev.v===v?'#3a3070':'#1a1731')+';color:#fff;font-size:13px;opacity:'+(prev&&prev.v!==v?.4:1);
      b.onclick=ev=>{ev.stopPropagation();rateClueMain(i,v,text);w.replaceChildren(E('small',v==='good'?'👍 grazie':'👎 segnato'));w.style.opacity='.8'};return b};
    if(prev)w.append(E('small',prev.v==='good'?'👍':'👎'));else w.append(mk('👍','good','Indizio buono'),mk('👎','bad','Indizio sbagliato o brutto'));
    d.append(w);
  });
}
const rr=render;render=function(){rr();try{rateButtons()}catch(e){}};

/* ---------- dati del profilo ---------- */
let P;
function loadP(){try{P=JSON.parse(ST().getItem(KEY)||'null')}catch(e){P=null}
  P=Object.assign({av:'🧭',fr:0,title:'',own:{av:['🧭'],fr:[0],title:[]},spent:0,days:{},rec:{minTries:null,noHints:0,maxDay:0,bestStreak:0},contractsDone:0},P||{});
  P.own=Object.assign({av:['🧭'],fr:[0],title:[]},P.own);P.rec=Object.assign({minTries:null,noHints:0,maxDay:0,bestStreak:0},P.rec);P.days=P.days||{};}
const saveP=()=>{try{ST().setItem(KEY,JSON.stringify(P))}catch(e){}};
loadP();

function streak(){let n=0;const d=new Date();for(;;){if(P.days[dayKey(d)]){n++;d.setDate(d.getDate()-1)}else if(n===0){d.setDate(d.getDate()-1);if(!P.days[dayKey(d)])return 0}else break}return n}
const taught=()=>{try{const s=AffinityNeuralNet.stats();return (s.observed||0)}catch(e){return 0}};
const solvedN=()=>Object.values(S.solved).filter(Boolean).length;
const contractsDone=()=>Object.values(S.contracts||{}).filter(c=>c.status==='completed').length;

const origFinish=finish;
finish=function(){
  const was=R&&R.end;origFinish();
  try{
    if(R&&R.end==='solved'&&was!=='solved'){
      const k=dayKey(),n=R.tries.length;P.days[k]=(P.days[k]||0)+1;
      P.rec.minTries=P.rec.minTries===null?n:Math.min(P.rec.minTries,n);
      if(R.h===1)P.rec.noHints++;
      P.rec.maxDay=Math.max(P.rec.maxDay,P.days[k]);P.rec.bestStreak=Math.max(P.rec.bestStreak,streak());
      const ks=Object.keys(P.days).sort();if(ks.length>400)for(const x of ks.slice(0,ks.length-400))delete P.days[x];
      saveP();
    }
  }catch(e){console.error(e)}
};

/* ---------- gradi ---------- */
const RANKS=[[1,'Recluta','🌱'],[3,'Apprendista','📘'],[6,'Esploratore','🧭'],[10,'Cercatore','🔎'],[15,'Associatore','🔗'],[21,'Stratega','♟️'],[28,'Maestro','🎓'],[36,'Gran Maestro','👑'],[46,'Mente Cosmica','🌌'],[60,'Leggenda','🏆']];
function rank(){const l=level()[0];let i=0;RANKS.forEach((r,k)=>{if(l>=r[0])i=k});const nx=RANKS[i+1];return{cur:RANKS[i],next:nx,idx:i,l}}

/* ---------- badge ---------- */
const BADGES=[
 ['🥉','Primo passo','1 enigma risolto',()=>solvedN()>=1],['🥈','Dieci','10 enigmi risolti',()=>solvedN()>=10],['🥇','Cinquanta','50 enigmi risolti',()=>solvedN()>=50],['💯','Centenario','100 enigmi risolti',()=>solvedN()>=100],
 ['⚡','Lampo','5 enigmi perfetti',()=>S.perfect>=5],['🎯','Cecchino','25 enigmi perfetti',()=>S.perfect>=25],['🔥','Serie 3','3 giorni di fila',()=>Math.max(streak(),P.rec.bestStreak)>=3],['🌋','Serie 7','7 giorni di fila',()=>Math.max(streak(),P.rec.bestStreak)>=7],
 ['🧠','Insegnante','la rete ha imparato 50 legami da te',()=>taught()>=50],['📜','Contratti','3 missioni completate',()=>contractsDone()>=3],['🗺️','Avventuriero','10 livelli Adventure',()=>Object.keys(S.stars||{}).length>=10],['⏱️','Veloce','Time Attack 1.000 punti',()=>(S.records.timeattack||0)>=1000],
 ['🛍️','Collezionista','5 oggetti nel negozio',()=>P.own.av.length+P.own.fr.length+P.own.title.length-3>=5],['💎','Livello 20','raggiungi il livello 20',()=>level()[0]>=20]];

/* ---------- trofei nuovi (obiettivi lunghi con progresso) ---------- */
const TROPHIES=[
 ['🏛️','Centurione','Risolvi 100 enigmi',()=>solvedN(),100],['🏺','Mille enigmi','Risolvi 1.000 enigmi',()=>solvedN(),1000],
 ['⚡','Mente fulminea','25 enigmi risolti senza indizi extra',()=>P.rec.noHints,25],['🎯','Un colpo solo','100 enigmi perfetti',()=>S.perfect,100],
 ['🔥','Instancabile','14 giorni di fila',()=>Math.max(streak(),P.rec.bestStreak),14],['📆','Giornata d’oro','10 enigmi risolti in un solo giorno',()=>P.rec.maxDay,10],
 ['🧠','Maestro della rete','Insegna 300 legami alla rete',()=>taught(),300],['📜','Capo missione','Completa 10 missioni',()=>contractsDone(),10],
 ['🗺️','Cartografo','Sblocca 50 livelli Adventure',()=>Object.keys(S.stars||{}).length,50],['⚡','Scintilla','Time Attack: 3.000 punti',()=>S.records.timeattack||0,3000],
 ['🛒','Grande spenditore','Spendi 10.000 monete nel negozio',()=>P.spent,10000],['👑','Gran Maestro','Raggiungi il livello 36',()=>level()[0],36]];

/* ---------- negozio ---------- */
const SHOP={
 fr:[[1,'Bronzo',800],[2,'Argento',1800],[3,'Oro',3500],[4,'Neon',5000],[5,'Fiamma',7500],[6,'Cosmo',10000],[7,'Arcobaleno',15000]],
 av:[['🦊','Volpe',500],['🐙','Polpo',500],['🦉','Gufo',700],['🐉','Drago',1500],['🔮','Sfera',1000],['🚀','Razzo',1200],['🦄','Unicorno',2000],['🤖','Robot',900]],
 title:[['Cercatore di legami',700],['Mente brillante',1500],['Re dei sinonimi',2500],['Navigatore di parole',3500],['Cuore di dizionario',5000]]};
function buy(kind,id,price){
  if(S.coins<price)return;
  window.affAsk('Acquistare?',`Spendi ${fmt(price)} monete.`,'Acquista',()=>{
    S.coins-=price;P.spent+=price;P.own[kind].push(id);saveP();save();renderStats();renderShopNew();toast2('Acquistato!');});
}
function toast2(t){try{uxToast(t)}catch(e){}}
function equipBtn(kind,id,label){
  const on=P[kind==='fr'?'fr':kind==='av'?'av':'title']===id;
  const b=E('button',on?'In uso':label||'Usa',on?'on':'');b.type='button';b.disabled=on;
  b.onclick=()=>{P[kind==='fr'?'fr':kind==='av'?'av':'title']=id;saveP();renderShopNew();paintProfile()};return b;
}
function renderShopNew(){
  const a=$('packshop');if(!a)return;a.replaceChildren();
  const sv=$('shopview');if(sv)for(const c of [...sv.children]){if(c===a||c.contains(a))break;c.hidden=true}
  a.append(E('h2','Negozio'),E('p',fmt(S.coins)+' monete · spendile in oggetti per il tuo profilo.','notice'));
  const sec=(t)=>a.append(E('div',t,'affSec'));
  sec('Cornici avatar');
  for(const [id,name,price] of SHOP.fr){const r=E('div',null,'affRow');const av=E('div',null,'affAv fr'+id);av.style.cssText='width:46px;height:46px;font-size:22px;flex:none';av.append(E('span',P.av));r.append(av);const t=E('div',null,'tx');t.append(E('b','Cornice '+name),E('small',fmt(price)+' monete'));r.append(t);
    if(P.own.fr.includes(id))r.append(equipBtn('fr',id));else{const b=E('button','Compra');b.type='button';b.disabled=S.coins<price;b.onclick=()=>buy('fr',id,price);r.append(b)}a.append(r)}
  sec('Avatar');
  for(const [id,name,price] of SHOP.av){const r=E('div',null,'affRow');r.append(E('div',id,'ic'));const t=E('div',null,'tx');t.append(E('b',name),E('small',fmt(price)+' monete'));r.append(t);
    if(P.own.av.includes(id))r.append(equipBtn('av',id));else{const b=E('button','Compra');b.type='button';b.disabled=S.coins<price;b.onclick=()=>buy('av',id,price);r.append(b)}a.append(r)}
  sec('Titoli');
  for(const [id,price] of SHOP.title){const r=E('div',null,'affRow');r.append(E('div','🏷️','ic'));const t=E('div',null,'tx');t.append(E('b',id),E('small',fmt(price)+' monete'));r.append(t);
    if(P.own.title.includes(id))r.append(equipBtn('title',id));else{const b=E('button','Compra');b.type='button';b.disabled=S.coins<price;b.onclick=()=>buy('title',id,price);r.append(b)}a.append(r)}
}

/* ---------- profilo ---------- */
function frameNode(size){const d=E('div',null,'affAv fr'+P.fr);if(size){d.style.width=d.style.height=size+'px';d.style.fontSize=Math.round(size/2)+'px'}const s=E('span',P.av);if(P.fr===7)d.append(s);else d.textContent=P.av;return d}
function paintProfile(){
  const hero=document.querySelector('#profile .profilehero');if(!hero)return;
  const r=rank();hero.replaceChildren();hero.className='profilehero affHero';
  hero.append(frameNode());const t=E('div');t.append(E('div',r.cur[2]+' '+r.cur[1],'affRank'),E('div',(P.title?P.title+' · ':'')+'Livello '+r.l,'affSub'));
  const nx=r.next;if(nx){t.append(E('div','Prossimo grado: '+nx[1]+' al livello '+nx[0],'affSub'))}else t.append(E('div','Grado massimo raggiunto','affSub'));hero.append(t);
  let bw=$('affBadgeBox');if(!bw){bw=E('div');bw.id='affBadgeBox';const ov=$('uxOverview');if(ov)ov.prepend(bw);else hero.after(bw)}
  bw.replaceChildren();const got=BADGES.filter(b=>b[3]()).length;
  bw.append(E('div','Badge · '+got+'/'+BADGES.length,'affSec'));const row=E('div',null,'affBadges');
  for(const b of BADGES){const x=E('div',b[0],'affB'+(b[3]()?'':' off'));x.title=b[1]+' — '+b[2];x.onclick=()=>toast2(b[1]+': '+b[2]);row.append(x)}bw.append(row);
  const wl=$('wallet');if(wl&&!wl.dataset.x){wl.dataset.x='1'}
}
function statsNew(){
  const box=$('stats');if(!box)return;box.className='';box.replaceChildren();
  const sec=t=>box.append(E('div',t,'affSec'));
  const grid=items=>{const g=E('div',null,'affGrid');for(const [k,v,sub] of items){const c=E('div',null,'affCard');c.append(E('strong',typeof v==='number'?fmt(v):v),E('small',k+(sub?' · '+sub:'')));g.append(c)}box.append(g)};
  const [l,x,m]=level(),rk=rank();
  sec('Percorso');grid([['Livello',l],['Grado',rk.cur[1]],['XP totali',S.xp],['Monete',S.coins]]);
  sec('Enigmi');grid([['Enigmi risolti',solvedN()],['Perfetti',S.perfect,'senza errori né indizi'],['Tentativi validi',S.attempts],['Media tentativi',solvedN()?(S.attempts/solvedN()).toFixed(1).replace('.',','):'—']]);
  sec('Costanza');grid([['Serie attuale',streak(),'giorni'],['Miglior serie',Math.max(streak(),P.rec.bestStreak),'giorni'],['Giorni giocati',Object.keys(P.days).length],['Record in un giorno',P.rec.maxDay,'enigmi']]);
  sec('Rete neurale');grid([['Legami insegnati',taught()],['Missioni completate',contractsDone()]]);
  let nxt=$('affNxt');if(!nxt){nxt=E('div');nxt.id='affNxt';}nxt.replaceChildren(E('div','Verso il livello '+(l+1),'affSec'));const bar=E('div',null,'affBar');const i=E('i');i.style.width=(x/m*100)+'%';bar.append(i);nxt.append(bar,E('small',x+' / '+m+' XP'));box.append(nxt);
}
function recordsNew(){
  const a=$('extraContent');if(!a)return;$('extraTitle').textContent='Record personali';a.replaceChildren();
  a.append(E('p','Record salvati su questo dispositivo. Le classifiche online non sono ancora disponibili.','notice'));
  const items=[['⚡','Time Attack · punti',S.records.timeattack],['🧗','Climb · livelli',S.records.challenge_climb],['💀','Hardcore · enigmi',S.records.challenge_hardcore],
   ['🏃','Marathon · enigmi',Math.max(0,...Object.entries(S.records).filter(([k])=>/^challenge_marathon/.test(k)).map(([,v])=>v))||undefined],
   ['🎯','Precision · punti',S.records.precision],['🔗','Chain Reaction · punti',S.records.chain],['↩️','Reverse · punti',S.records.reverse],['👯','Telepatia · punti',S.records.telepathy],
   ['🥇','Meno tentativi per un enigma',P.rec.minTries===null?undefined:P.rec.minTries],['⚡','Enigmi perfetti',S.perfect],['🔥','Miglior serie di giorni',Math.max(streak(),P.rec.bestStreak)],['📆','Enigmi in un giorno',P.rec.maxDay],['🧠','Legami insegnati alla rete',taught()],['📈','Livello massimo',level()[0]]];
  for(const [ic,n,v] of items){const r=E('div',null,'affRow');r.append(E('div',ic,'ic'));const t=E('div',null,'tx');t.append(E('b',n));r.append(t,E('b',v===undefined||v===0?'—':fmt(v)));a.append(r)}
}
function trophiesNew(){
  const host=$('extraContent');if(!host||$('affTrophies'))return;
  const w=E('div');w.id='affTrophies';const done=TROPHIES.filter(t=>t[3]()>=t[4]).length;
  w.append(E('div','Nuovi trofei · '+done+'/'+TROPHIES.length,'affSec'));
  for(const [ic,n,d,f,tg] of TROPHIES){const v=Math.min(f(),tg),ok=f()>=tg;const r=E('div',null,'affRow');r.append(E('div',ic,'ic'));const t=E('div',null,'tx');t.append(E('b',(ok?'✓ ':'')+n),E('small',d+' · '+fmt(v)+'/'+fmt(tg)));const bar=E('div',null,'affBar');const i=E('i');i.style.width=(v/tg*100)+'%';bar.append(i);t.append(bar);r.append(t);w.append(r)}
  host.prepend(w);
}

/* ---------- missioni ---------- */
function missionsNew(){
  const a=$('extraContent');if(!a)return;const lines=[...a.querySelectorAll('.line')];if(!lines.length||a.dataset.affM)return;
  const all=Object.values(S.contracts||{});const active=all.filter(c=>c.status==='active').length;
  a.dataset.affM='1';a.replaceChildren();
  $('extraTitle').textContent='Missioni';
  a.append(E('p',`Attive ${active}/3 · il rinnovo è settimanale e gratuito. Completale per monete e XP.`,'notice'));
  const card=(c,offer)=>{const m=E('div',null,'affMis');const top=E('div',null,'top');top.append(E('b',c.name),E('span',({common:'Comune',rare:'Rara',epic:'Epica',legendary:'Leggendaria',mythic:'Mitica'})[c.rarity]||c.rarity,'rar rar-'+c.rarity));m.append(top);
    const pr=offer?0:c.progress;const bar=E('div',null,'affBar');const i=E('i');i.style.width=Math.min(100,pr/c.target*100)+'%';bar.append(i);m.append(bar);
    m.append(E('div',(offer?'Obiettivo: '+c.target:pr+' / '+c.target)+'  ·  Premio: '+fmt(c.coins)+' monete + '+fmt(c.xp)+' XP','rw'));return m};
  const mine=all.filter(c=>c.status!=='abandoned');
  if(mine.length)a.append(E('div','Le tue missioni','affSec'));
  for(const c of mine){const m=card(c,false);if(c.status==='active'){const b=E('button','Abbandona');b.type='button';b.onclick=()=>window.affAsk('Abbandonare la missione?','Perderai i progressi di questa missione.','Abbandona',()=>{c.status='abandoned';save();a.dataset.affM='';renderExtra('contracts');missionsNew()});m.append(b)}else m.append(E('div','✓ Completata','rw'));a.append(m)}
  const offs=offers().filter(c=>!S.contracts[c.id]);
  if(offs.length)a.append(E('div','Disponibili questa settimana','affSec'));
  for(const c of offs){const m=card(c,true);const b=E('button','Accetta');b.type='button';b.disabled=active>=3;b.onclick=()=>{S.contracts[c.id]=c;save();a.dataset.affM='';renderExtra('contracts');missionsNew()};m.append(b);a.append(m)}
}

/* ---------- impostazioni ripulite ---------- */
let tidyDone=false;
function tidySettings(){
  const s=$('uxSettings');if(!s||tidyDone)return;tidyDone=true;
  const n=s.querySelector('p.notice');if(n)n.textContent='Salva i tuoi progressi e gestisci i dati di questo dispositivo.';
  const lex=$('lexPanel');if(lex){const adv=E('details');adv.className='affAdv';adv.style.cssText='margin:16px 0';adv.append(E('summary','Avanzate · dizionari esterni (facoltativo)'));lex.removeAttribute('open');lex.style.cssText='margin:10px 0;padding:10px;border:0';adv.append(lex);s.append(adv)}
  const b=s.querySelector('.backup-box');if(b)b.open=true;
}

/* ---------- navigazione ---------- */
const prevNav=navigate;
navigate=function(m,scroll=true){
  prevNav(m,scroll);
  try{
    if(m==='profile'){paintProfile()}
    else if(m==='statistics'){paintProfile();statsNew()}
    else if(m==='settings'){tidySettings()}
    else if(m==='ranking'){recordsNew()}
    else if(m==='museum'){trophiesNew()}
    else if(m==='contracts'){$('extraContent').dataset.affM='';missionsNew()}
    else if(m==='shop'){renderShopNew()}
  }catch(e){console.error('ux2',e)}
};
// il pannello trofei si ridisegna quando si cambia scheda: ri-applico
const exC=$('extraContent');if(exC)new MutationObserver(()=>{if(document.documentElement.dataset.affView==='universe'&&/Profilo/.test($('extraTitle').textContent)&&!$('affTrophies')&&document.querySelector('.ux-profile-tabs .selected')?.dataset.uxProfile==='museum')trophiesNew()}).observe(exC,{childList:true});
const oldRS=renderStats;renderStats=function(){oldRS();try{if(!$('uxStats').hidden)statsNew()}catch(e){}};
try{paintProfile()}catch(e){}
window.AffinityUX2={rank,badges:()=>BADGES.filter(b=>b[3]()).map(b=>b[1]),trophies:()=>TROPHIES.map(t=>[t[1],t[3](),t[4]]),P:()=>P};
})();

/* 0.89 — niente barre di scorrimento orizzontali / nascoste su telefono */
(function(){try{const st=document.createElement('style');st.textContent='html,body{overflow-x:hidden;max-width:100%;overscroll-behavior-x:none}*{scrollbar-width:none;-webkit-tap-highlight-color:transparent}*::-webkit-scrollbar{display:none;width:0;height:0}img,svg,canvas,iframe,table{max-width:100%}';document.head.appendChild(st)}catch(e){}})();

/* 0.96 — commentatori NOVA, ATLAS, LOKI: scelti dalla IA centrale, frasi senza indizi, evolvono con 👍/👎 */
(function(){try{
const KEYC='affinity-chars-v1',ST=()=>window.AffinityStorage||window.localStorage;
const rd=()=>{try{return JSON.parse(ST().getItem(KEYC)||'{}')}catch(e){return{}}},wr=o=>{try{ST().setItem(KEYC,JSON.stringify(o))}catch(e){}};
const CH={
 NOVA:{c:'#ffd36b',i:'✦',t:{
  inizio:['Parti leggero: ogni tentativo disegna la mappa.','Un primo passo vale più di mille dubbi.'],
  freddo:['Lontano, ma ora sai dove non cercare.','Anche il buio racconta qualcosa.'],
  tiepido:['Senti un po’ di calore? È un buon segno.','Ci stai girando intorno, continua così!'],
  caldo:['Caldo! Stai seguendo il filo giusto.','Quasi la senti: non mollare.'],
  bollente:['Bollente! Un passo ancora.','Sei davvero vicinissimo!'],
  progresso:['Ecco, questa era una bella mossa.','Salto in avanti: ottimo istinto!'],
  fermo:['Un attimo di calma: cambia strada, non fretta.','Respira e guarda l’enigma da un altro lato.'],
  risolto:['Splendido! La rete ha un nuovo filo grazie a te.','Bravissimo, che bel percorso!'],
  perso:['Questa è andata, la prossima è tua.','Si impara più dai misteri che restano aperti.']}},
 ATLAS:{c:'#7fd6ff',i:'◈',t:{
  inizio:['Parti dal significato: il resto si traccia da sé.','Segna la direzione, non solo la distanza.'],
  freddo:['Zona vuota sulla mappa: sposta il punto di vista.','Troppo lontano dal nucleo. Cambia area.'],
  tiepido:['Sei sul bordo del gruppo giusto.','Il cluster è vicino, ma non ci sei dentro.'],
  caldo:['Dentro il quartiere giusto. Restringi.','Buona traiettoria: continua lungo questa linea.'],
  bollente:['Distanza minima. Resta nello stesso campo.','Ormai è questione di sfumature.'],
  progresso:['Hai guadagnato terreno: la rotta è corretta.','Miglioramento netto rispetto a prima.'],
  fermo:['Giri nello stesso punto: prova un’altra famiglia di idee.','Tre mosse simili non aggiungono informazione.'],
  risolto:['Percorso chiuso. Tracciato salvato.','Rotta completata, in ordine.'],
  perso:['Rotta persa: la mappa si aggiorna comunque.','Tracciato incompleto, ma utile.']}},
 LOKI:{c:'#ff8bd0',i:'☻',t:{
  inizio:['Scommetto che sbagli al primo colpo. Dimostrami il contrario.','Si parte! Io faccio il tifo… un po’ contro.'],
  freddo:['Gelo polare. Hai portato la giacca?','Fuori strada così non ti ci porta nemmeno il navigatore.'],
  tiepido:['Tiepido come il caffè dimenticato.','Né carne né pesce, ma ci siamo quasi.'],
  caldo:['Uuh, scotta! Ma non cantare vittoria.','Hai fiutato qualcosa, furbetto.'],
  bollente:['Mi bruci le dita! Dai, dillo!','Ormai ce l’hai sulla punta della lingua.'],
  progresso:['Guarda guarda, ha anche idee buone.','Colpo di fortuna o genio? Decidi tu.'],
  fermo:['Sempre lì? Il mistero ride di te.','Stesso posto, stessa faccia: cambia qualcosa!'],
  risolto:['E va bene, bravo. Per stavolta.','Ce l’hai fatta. Non montarti la testa.'],
  perso:['Il mistero vince ancora, ahah.','Ci sarà la rivincita, promesso.']}}
};
const NAMES=Object.keys(CH);
const aff={'freddo':['NOVA','ATLAS','LOKI'],'tiepido':['ATLAS','NOVA','LOKI'],'caldo':['NOVA','ATLAS','LOKI'],'bollente':['LOKI','NOVA','ATLAS'],'progresso':['ATLAS','NOVA','LOKI'],'fermo':['LOKI','ATLAS','NOVA'],'inizio':['NOVA','LOKI','ATLAS'],'risolto':['NOVA','LOKI','ATLAS'],'perso':['LOKI','NOVA','ATLAS']};
function pick(sit,seen){
  const D=rd(),w=D.w||{};let best=null,bs=-1e9;
  for(const n of NAMES)CH[n].t[sit].forEach((p,i)=>{const k=n+'|'+sit+'|'+i,bonus=(aff[sit]||NAMES).indexOf(n)===0?.6:0;const s=(w[k]||0)+bonus+Math.random()*.7-(seen.has(k)?3:0);if(s>bs){bs=s;best={n,sit,i,k,t:p}}});
  return best;
}
let box=null,cur=null,seenW=new Set(),last={id:null,best:0,n:0,flat:0,seen:new Set(),lastShown:-9,ended:null};
function vote(k,v){const D=rd();D.w=D.w||{};D.w[k]=Math.max(-4,Math.min(6,(D.w[k]||0)+v));D.n=(D.n||0)+1;wr(D)}
const FR='<defs><radialGradient id="g{n}" cx="50%" cy="45%" r="60%"><stop offset="0" stop-color="#2a2060"/><stop offset="1" stop-color="#0d0a24"/></radialGradient></defs>';
const EMB={
 NOVA:'<circle cx="50" cy="50" r="46" fill="url(#g{n})" stroke="var(--c)" stroke-width="1.6"/><g class="rot"><circle cx="50" cy="50" r="40" fill="none" stroke="var(--c)" stroke-width="1" stroke-dasharray="1.5 7" opacity=".8"/></g><circle class="pl" cx="50" cy="50" r="30" fill="none" stroke="var(--c)" stroke-width="1.5"/><path d="M50 18 L56 44 L82 50 L56 56 L50 82 L44 56 L18 50 L44 44 Z" fill="var(--c)"/><circle cx="50" cy="50" r="5" fill="#0d0a24"/>',
 ATLAS:'<polygon points="50,3 90,26 90,74 50,97 10,74 10,26" fill="url(#g{n})" stroke="var(--c)" stroke-width="1.6"/><g class="rot"><circle cx="50" cy="50" r="33" fill="none" stroke="var(--c)" stroke-width="1" stroke-dasharray="3 5" opacity=".7"/></g><circle class="pl" cx="50" cy="50" r="26" fill="none" stroke="var(--c)" stroke-width="1.5"/><circle cx="50" cy="50" r="24" fill="none" stroke="var(--c)" stroke-width="1.4"/><ellipse cx="50" cy="50" rx="10" ry="24" fill="none" stroke="var(--c)" stroke-width="1.2"/><path d="M26 50H74M50 26V74" stroke="var(--c)" stroke-width="1.2"/><path d="M50 36 L55 50 L50 64 L45 50Z" fill="var(--c)"/>',
 LOKI:'<polygon points="50,2 98,50 50,98 2,50" fill="url(#g{n})" stroke="var(--c)" stroke-width="1.6"/><g class="rot"><polygon points="50,12 88,50 50,88 12,50" fill="none" stroke="var(--c)" stroke-width="1" stroke-dasharray="2 6" opacity=".8"/></g><polygon class="pl" points="50,22 78,50 50,78 22,50" fill="none" stroke="var(--c)" stroke-width="1.5"/><polygon points="50,26 74,50 50,74 26,50" fill="none" stroke="var(--c)" stroke-width="1.4"/><path d="M50 30 L66 50 L50 56Z" fill="var(--c)"/><path d="M50 44 L34 50 L50 70Z" fill="var(--c)" opacity=".55"/><path d="M20 38H34M66 62H80" stroke="var(--c)" stroke-width="1.5"/>'
};
let hideT=null,typeT=null;
(function(){const st=document.createElement('style');st.textContent=`
#affChat{position:fixed;top:calc(env(safe-area-inset-top,0px) + 8px);z-index:9998;display:flex;align-items:flex-start;gap:8px;max-width:84vw;pointer-events:none;transition:transform .45s cubic-bezier(.2,1.4,.4,1),opacity .3s}
#affChat.L{left:6px;flex-direction:row;transform:translateX(-130%)}
#affChat.R{right:6px;flex-direction:row-reverse;transform:translateX(130%)}
#affChat.in{transform:translateX(0)}
#affChat.out{opacity:0}
#affChat .av{flex:none;width:58px;height:58px;position:relative;pointer-events:auto;filter:drop-shadow(0 0 10px var(--c))}
#affChat .av svg{width:100%;height:100%;display:block;overflow:visible}
#affChat .av .rot{transform-origin:50px 50px;animation:affrot 14s linear infinite}
#affChat.talk .av .rot{animation-duration:3.5s}
#affChat .av .pl{transform-origin:50px 50px;opacity:.0}
#affChat.talk .av .pl{animation:affpl .9s ease-out infinite}
@keyframes affrot{to{transform:rotate(360deg)}}
@keyframes affpl{0%{transform:scale(.5);opacity:.8}100%{transform:scale(1.25);opacity:0}}
#affChat .av .n{position:absolute;left:-6px;right:-6px;bottom:-14px;text-align:center;font:700 9px/1 system-ui;letter-spacing:.14em;color:var(--c);text-shadow:0 1px 3px #000}
#affChat .bu{position:relative;margin-top:4px;padding:9px 12px;border-radius:16px;background:rgba(24,18,56,.94);border:1px solid var(--c);color:#f4f0ff;font-size:.95rem;line-height:1.4;pointer-events:auto;min-width:80px;box-shadow:0 6px 18px rgba(0,0,0,.4)}
#affChat .bu .v{display:none;margin-top:4px;text-align:right}
#affChat.done .bu .v{display:block}
#affChat .bu .v button{background:none;border:0;font-size:1rem;opacity:.75;padding:2px 8px;cursor:pointer}
#affChat .cur{display:inline-block;width:6px;height:1em;vertical-align:-2px;background:var(--c);margin-left:2px;animation:affc .5s infinite alternate}
#affChat.done .cur{display:none}
@keyframes affc{to{opacity:0}}
`;document.head.appendChild(st)})();
function show(p){
  clearTimeout(hideT);clearInterval(typeT);if(box){box.remove();box=null}
  const c=CH[p.n],side=Math.random()<.5?'L':'R';
  box=document.createElement('div');box.id='affChat';box.className=side;box.style.setProperty('--c',c.c);
  const av=document.createElement('div');av.className='av';
  av.innerHTML='<svg viewBox="0 0 100 100">'+EMB[p.n].replace(/\{n\}/g,p.n)+'</svg><span class="n">'+p.n+'</span>';
  av.querySelector('svg').insertAdjacentHTML('afterbegin',FR.replace(/\{n\}/g,p.n));
  const bu=document.createElement('div');bu.className='bu';
  const tx=document.createElement('span'),cur=document.createElement('i');cur.className='cur';
  const v=document.createElement('div');v.className='v';
  const mk=(t,val)=>{const b=document.createElement('button');b.type='button';b.textContent=t;b.onclick=()=>{vote(p.k,val);v.innerHTML='<span style="font-size:.75rem;opacity:.6">grazie</span>';hideT=setTimeout(close,1200)};return b};
  v.append(mk('👍',1),mk('👎',-2));bu.append(tx,cur,v);box.append(av,bu);document.body.appendChild(box);
  const close=()=>{if(!box)return;box.classList.add('out');const b=box;setTimeout(()=>{if(b.parentNode)b.remove();if(box===b)box=null},320)};
  void box.offsetWidth;box.classList.add('in','talk');
  let n=0;const full=p.t;
  setTimeout(()=>{typeT=setInterval(()=>{n++;tx.textContent=full.slice(0,n);if(n>=full.length){clearInterval(typeT);box.classList.remove('talk');box.classList.add('done');hideT=setTimeout(close,Math.max(6000,full.length*90))}},32)},420);
  last.seen.add(p.k);
}
function scoreOf(row){const sp=row.querySelector('span');return parseFloat(String(sp&&sp.textContent||'').replace(',','.'))||0}
function tick(){
  try{
    if(typeof R==='undefined'||!R||!R.id)return;
    if(last.id!==R.id){last={id:R.id,best:0,n:0,flat:0,seen:new Set(),lastShown:-9,ended:null,words:new Set()};if(box){box.remove();box=null}}
    const g=document.getElementById('guesses');if(!g)return;
    const rows=[...g.querySelectorAll('.guess')];
    if(R.end&&last.ended!==R.end){last.ended=R.end;const p=pick(R.end==='solved'?'risolto':'perso',last.seen);if(p)show(p);return}
    if(R.end)return;
    let fresh=null,mx=last.best;
    for(const r of rows){const w=((r.firstElementChild&&r.firstElementChild.textContent)||'').trim().toLowerCase();if(!w||last.words.has(w))continue;last.words.add(w);fresh={w,s:scoreOf(r)}}
    if(!fresh)return;
    last.n++;const s=fresh.s,prev=last.best;let sit=s>=70?'bollente':s>=40?'caldo':s>=15?'tiepido':'freddo';
    if(s>prev+12&&prev>0)sit='progresso';
    if(s>last.best){last.best=s;last.flat=0}else last.flat++;
    if(last.flat>=3){sit='fermo';last.flat=0}
    if(last.n===1&&sit==='freddo')sit='inizio';
    if(sit==='tiepido'||sit==='freddo'){if(last.n-last.lastShown<2)return}
    last.lastShown=last.n;const p=pick(sit,last.seen);if(p)show(p);
  }catch(e){}
}
const g0=()=>document.getElementById('guesses');
let t=0;const iv=setInterval(()=>{const g=g0();if(g){clearInterval(iv);new MutationObserver(()=>setTimeout(tick,30)).observe(g,{childList:true,subtree:true});const rs=document.getElementById('result');if(rs)new MutationObserver(()=>setTimeout(tick,30)).observe(rs,{childList:true,attributes:true})}else if(++t>200)clearInterval(iv)},150);
window.AffinityChars={say:s=>{const p=pick(s,last.seen);if(p)show(p)},names:()=>NAMES.slice(),weights:()=>rd().w||{}};
}catch(e){console.error('chars',e)}})();
