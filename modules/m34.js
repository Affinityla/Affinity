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
.affAv .frm{position:absolute;left:-18%;top:-18%;width:136%;height:136%;object-fit:contain;pointer-events:none;filter:drop-shadow(0 0 6px #8a6cff88)}.affEmb{width:58px;height:58px;object-fit:contain;flex:none;filter:drop-shadow(0 0 8px #e8c67d88)}.affB{background:none!important;border:0!important}.affB .bg{position:absolute;inset:-3px;width:calc(100% + 6px);height:calc(100% + 6px);object-fit:contain}.affB .em{position:relative;font-size:17px;margin-top:-1px;text-shadow:0 0 6px #000}.affRow .ic img{width:44px;height:44px;object-fit:contain;filter:drop-shadow(0 0 6px #8a6cff66)}.affRow .ic.off img{filter:grayscale(1) brightness(.7);opacity:.5}.affRank{font-size:1.2rem;font-weight:800;color:#e8c67d}.affSub{opacity:.75;font-size:.85rem}
.affBadges{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0}.affB{width:52px;height:52px;border-radius:14px;background:#201c40;border:1px solid #3d3868;display:flex;align-items:center;justify-content:center;font-size:24px;position:relative}
.affB.off{filter:grayscale(1);opacity:.35}.affSec{margin:16px 0 8px;font-weight:800;color:#e8c67d;letter-spacing:.04em;font-size:.82rem;text-transform:uppercase}
.affGrid{display:grid;grid-template-columns:1fr 1fr;gap:8px}.affCard{padding:12px;border-radius:14px;background:#1a1731;border:1px solid #3d3868}
.affCard strong{display:block;font-size:1.35rem}.affCard small{opacity:.75}
.affBar{height:8px;border-radius:5px;background:#2a2550;overflow:hidden;margin:6px 0}.affBar>i{display:block;height:100%;background:linear-gradient(90deg,#8a6cff,#e8c67d)}
.affRow{display:flex;gap:10px;align-items:center;padding:11px 12px;border-radius:14px;background:#1a1731;border:1px solid #3d3868;margin-bottom:8px}
.affRow .ic{font-size:26px;width:46px;text-align:center;flex:none}.affRow .tx{flex:1;min-width:0}.affRow b{display:block}.affRow small{opacity:.75}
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
const UI=n=>'neural/ui/'+n+'.webp?v='+(window.__AFFINITY_NEURAL_VER||'1');
const uimg=(n,cls,hue)=>{const i=new Image();i.src=UI(n);i.className=cls;i.alt='';i.draggable=false;if(hue)i.style.filter='hue-rotate('+hue+'deg)';return i};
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
function frameNode(size){const d=E('div',null,'affAv fr'+P.fr);if(size){d.style.width=d.style.height=size+'px';d.style.fontSize=Math.round(size/2)+'px'}const s=E('span',P.av);if(P.fr===7)d.append(s);else d.textContent=P.av;if(P.fr>=3){d.style.overflow='visible';d.append(uimg(P.fr>=6?'cornice2':'cornice1','frm',P.fr===5?60:P.fr===3?150:0))}return d}
function paintProfile(){
  const hero=document.querySelector('#profile .profilehero');if(!hero)return;
  const r=rank();hero.replaceChildren();hero.className='profilehero affHero';
  hero.append(frameNode());hero.append(uimg(r.idx>=7?'ricon2':'ricon1','affEmb',r.idx>=7?0:[0,40,80,120,160,200,250][Math.min(r.idx,6)]));const t=E('div');t.append(E('div',r.cur[2]+' '+r.cur[1],'affRank'),E('div',(P.title?P.title+' · ':'')+'Livello '+r.l,'affSub'));
  const nx=r.next;if(nx){t.append(E('div','Prossimo grado: '+nx[1]+' al livello '+nx[0],'affSub'))}else t.append(E('div','Grado massimo raggiunto','affSub'));hero.append(t);
  let bw=$('affBadgeBox');if(!bw){bw=E('div');bw.id='affBadgeBox';const ov=$('uxOverview');if(ov)ov.prepend(bw);else hero.after(bw)}
  bw.replaceChildren();const got=BADGES.filter(b=>b[3]()).length;
  bw.append(E('div','Badge · '+got+'/'+BADGES.length,'affSec'));const row=E('div',null,'affBadges');
  let bi=0;for(const b of BADGES){const x=E('div',null,'affB'+(b[3]()?'':' off'));x.append(uimg(bi%2?'badge2':'badge1','bg',[0,60,120,180,240,300][bi%6]),E('span',b[0],'em'));bi++;x.title=b[1]+' — '+b[2];x.onclick=()=>toast2(b[1]+': '+b[2]);row.append(x)}bw.append(row);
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
  let ti=0;for(const [ic,n,d,f,tg] of TROPHIES){const v=Math.min(f(),tg),ok=f()>=tg;const r=E('div',null,'affRow');const icb=E('div',null,'ic'+(ok?'':' off'));icb.append(uimg(['coppa1','trofeo1','coppa2','trofeo2'][ti%4],'',[0,0,0,0][ti%4]||0));ti++;r.append(icb);const t=E('div',null,'tx');t.append(E('b',(ok?'✓ ':'')+n),E('small',d+' · '+fmt(v)+'/'+fmt(tg)));const bar=E('div',null,'affBar');const i=E('i');i.style.width=(v/tg*100)+'%';bar.append(i);t.append(bar);r.append(t);w.append(r)}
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
function pickFixed(sit,seen){
  const D=rd(),w=D.w||{};let best=null,bs=-1e9;
  for(const n of NAMES)CH[n].t[sit].forEach((p,i)=>{const k=n+'|'+sit+'|'+i,bonus=(aff[sit]||NAMES).indexOf(n)===0?.6:0;const s=(w[k]||0)+bonus+Math.random()*.7-(seen.has(k)?3:0);if(s>bs){bs=s;best={n,sit,i,k,t:p}}});
  return best;
}
/* ---------- frasi che crescono: generatore + apprendimento dai 👍 ---------- */
const GC={
 NOVA:{
  core:{
   inizio:['Respira, scegli una parola e fidati dell’istinto.','Ogni parola è una porta: scegli la tua.','«{w}»? Parti con calma, il cammino è lungo ma bello.','Comincia da ciò che ti viene in mente per primo.'],
   freddo:['«{w}» è lontana, ma ora sai dove non cercare.','Qui l’eco è debole: cambia direzione.','Nessun legame con «{w}». Allarga lo sguardo.','Un passo falso insegna più di mille certezze.'],
   tiepido:['«{w}» tocca appena il tema: stringi il campo.','C’è un filo, sottile ma vero.','Senti un tepore? Seguilo.','Non sei lontano, ma neppure vicino.'],
   caldo:['«{w}» brilla! Il filo è quello giusto.','Lo senti? Qui c’è qualcosa di vero.','Stai girando intorno alla risposta.','Il tepore diventa calore: continua così.'],
   bollente:['«{w}» è quasi lei! Ancora un passo.','Il calore è fortissimo: la risposta è qui accanto.','Chiudi gli occhi e dì la parola che ti sfiora.','Sei sulla soglia: aprila.'],
   progresso:['«{w}» ti ha fatto salire: bella intuizione.','Vedi? Il filo si stringe.','Un salto vero in avanti, brava la tua mente.','La mappa si illumina davanti a te.'],
   fermo:['Stai girando a vuoto: cambia punto di vista.','Quando il passo si ferma, serve un'+'’idea diversa.','Prova una parola lontana da «{w}».','Anche le stelle cambiano rotta, sai?'],
   risolto:['Il filo era tuo fin dall’inizio.','Bellissimo. La parola ti ha riconosciuto.','Hai ascoltato l’indizio giusto.','Un altro legame nasce tra noi.'],
   perso:['Non temere: la parola ti aspetta alla prossima.','Anche il buio fa parte del cammino.','Hai cercato bene. Torneremo.','La risposta resta, il coraggio pure.']},
  op:{pos:['Oh,','Meraviglioso:','Che bello,','Senti…'],neg:['Piano,','Tranquillo:','Ascolta,','Mmh,']},
  co:['Fidati.','Io ci credo.','Respira.','Sono con te.']},
 ATLAS:{
  core:{
   inizio:['Analisi avviata. Primo dato richiesto.','Partiamo dai fondamentali: scegli un termine.','Registro il tentativo «{w}». Procedi.','Protocollo pronto. Inserisci la prima ipotesi.'],
   freddo:['«{w}»: correlazione trascurabile.','Dato scartato. Esplora un altro cluster.','Distanza semantica elevata da «{w}».','Esito negativo. Cambia categoria.'],
   tiepido:['«{w}»: segnale debole ma presente.','Correlazione parziale rilevata.','Margine di miglioramento significativo.','Vicinanza moderata. Restringi.'],
   caldo:['«{w}»: correlazione alta. Persisti.','La traiettoria è corretta.','Dati incoraggianti: sei nel cluster giusto.','Segnale forte, ma manca la precisione.'],
   bollente:['«{w}»: quasi coincidente col bersaglio.','Probabilità di successo molto alta.','Un solo scarto semantico ti separa.','Convergenza quasi completa.'],
   progresso:['«{w}» migliora il tuo punteggio. Ottima mossa.','Trend in crescita: continua.','Hai guadagnato terreno in modo netto.','Il modello conferma il progresso.'],
   fermo:['Stallo rilevato: tre tentativi senza guadagno.','Serve una variabile nuova, non una variante di «{w}».','Cambio di strategia consigliato.','Rendimento nullo: ripensa l’approccio.'],
   risolto:['Obiettivo raggiunto. Efficienza accettabile.','Risolto. Aggiorno le statistiche.','Esito positivo: la procedura ha funzionato.','Conferma: risposta esatta.'],
   perso:['Esito negativo. Registro l’errore per la prossima.','Obiettivo mancato: analizzo cosa è andato storto.','Sessione chiusa senza soluzione.','Dato acquisito: la prossima volta andrà meglio.']},
  op:{pos:['Rilevo:','Interessante:','Ottimo.','Confermo:'],neg:['Nota:','Attenzione:','Rilevo:','Dato:']},
  co:['Procedi.','Fine analisi.','Continua.','Vediamo il prossimo dato.']},
 LOKI:{
  core:{
   inizio:['Scommetti che non indovini subito? Io sì.','Forza, stupiscimi. O almeno provaci.','«{w}»? Audace. Sbagliata, ma audace.','Si apre il sipario: fai il tuo numero.'],
   freddo:['«{w}»? Sei in Antartide, sappilo.','Neanche col binocolo ti avvicini.','Gelida come la mia pazienza.','Ahah, no. Ma continua, mi diverto.'],
   tiepido:['«{w}» è tiepida come il tè dimenticato.','Quasi, ma quasi non basta.','Né freddo né caldo: noia pura.','Uhm, un briciolo di senso. Un briciolo.'],
   caldo:['«{w}» scotta! Ma non fare il gradasso.','Oh, hai annusato qualcosa!','Caldo, caldo… ora non rovinare tutto.','Ci sei vicino, furbetto.'],
   bollente:['«{w}» è bollente! Ti sto per perdonare.','Dai che ce l’hai sulla punta della lingua!','Brucia! Dillo, dillo, dillo!','Un altro sforzo e mi tocca fare i complimenti.'],
   progresso:['Wow, «{w}» è un’idea! Chi ti ha aiutato?','Colpo di genio o di fortuna?','Salita notevole, devo ammetterlo.','Okay, okay, stai migliorando.'],
   fermo:['Ancora lì? Mi stai facendo sbadigliare.','Stessa zona, stessa faccia: cambia qualcosa!','«{w}» e basta? Che fantasia.','Il mistero ti sta prendendo in giro.'],
   risolto:['Va bene, bravo. Solo per stavolta.','Ce l’hai fatta. Non montarti la testa.','Hmpf, risolto. Ero quasi convinto di no.','Bel colpo. Lo dirò una volta sola.'],
   perso:['Il mistero vince ancora, ahah.','Persa! La rivincita ti aspetta.','Non fare quella faccia: la prossima è tua. Forse.','Che peccato… no, mi diverto troppo.']},
  op:{pos:['Ehi,','Guarda guarda:','Ooh,','Ah!'],neg:['Ahah,','Mmm,','Ehm,','Dai,']},
  co:['Ahah.','Prego.','Su, su.','Non dire che non ti avevo avvisato.']}
};
const POSG={inizio:1,caldo:1,bollente:1,progresso:1,risolto:1};
const H=t=>{let h=5381;for(let i=0;i<t.length;i++)h=((h<<5)+h+t.charCodeAt(i))|0;return (h>>>0).toString(36)};
function compose(n,sit,w){
  const g=GC[n];let cores=g.core[sit]||[];if(!w)cores=cores.filter(c=>c.indexOf('{w}')<0);if(!cores.length)return null;
  let t=cores[Math.floor(Math.random()*cores.length)];const r=Math.random();
  const ops=g.op[POSG[sit]?'pos':'neg'];
  if(r<.4)t=ops[Math.floor(Math.random()*ops.length)]+' '+t.charAt(0).toLowerCase()+t.slice(1);
  else if(r<.62)t=t+' '+g.co[Math.floor(Math.random()*g.co.length)];
  if(w)t=t.replace(/\{w\}/g,w);else t=t.replace(/\{w\}/g,'');
  return {n,sit,t,k:'g|'+n+'|'+sit+'|'+H(t)};
}
function learned(D,sit){return (D.L||[]).filter(x=>x.sit===sit&&!(D.bad||[]).includes(x.k))}

function pick(sit,seen){
  const D=rd(),rc=D.rc||[],bad=D.bad||[];const w=last&&last.w;
  const pg=Math.min(.78,.4+(D.n||0)*.02);
  if(Math.random()<pg){
    const L=learned(D,sit).filter(x=>!rc.includes(x.k));
    if(L.length&&Math.random()<.35){const x=L[Math.floor(Math.random()*L.length)];return {n:x.n,sit,t:x.t,k:x.k}}
    const order=(aff[sit]||NAMES).slice();if(Math.random()<.45)order.sort(()=>Math.random()-.5);
    for(let i=0;i<10;i++){const c=compose(order[i%3],sit,w);if(c&&!rc.includes(c.k)&&!bad.includes(c.k))return c}
  }
  const f=pickFixed(sit,seen);return f}
/* 1.37 — SUREKSI è la regista: i personaggi le PROPONGONO frasi, lei sceglie chi parla e cosa dice, e riceve i voti */
async function viaAehtra(sit,seen){
  const base=pick(sit,seen),d=window.__affDir;
  if(!d||!d.commenta)return base;
  try{
    const D=rd(),w=last&&last.w,rc=D.rc||[],bad=D.bad||[],W=D.w||{},cands=[],ks=new Set();
    const add=c=>{if(!c||!c.t||ks.has(c.k)||bad.includes(c.k))return;ks.add(c.k);cands.push(Object.assign({},c,{wt:W[c.k]||0,bonus:(c.bonus||0)+((aff[sit]||NAMES).indexOf(c.n)===0?.4:0)}))};
    add(base);
    for(let i=0;i<3;i++){const f=pickFixed(sit,seen);if(f)add(f)}
    for(let i=0;i<6;i++){const c=compose(NAMES[i%NAMES.length],sit,w);if(c&&!rc.includes(c.k))add(c)}
    const L=learned(D,sit);if(L.length){const x=L[Math.floor(Math.random()*L.length)];add({n:x.n,sit,t:x.t,k:x.k})}
    if(d.inventa){try{const sc=last&&last.fs;const inv=await Promise.race([d.inventa(sit,{w,s:sc}),new Promise(res=>setTimeout(()=>res([]),900))]);for(const c of (inv||[]))add(Object.assign({},c,{bonus:c.src==='conoscenza'?.5:0}));const im=d.imparate?d.imparate(sit):[];for(let i=0;i<2&&im.length;i++){const x=im[Math.floor(Math.random()*im.length)];add({n:x.n,sit,t:x.t,k:x.k,bonus:.3})}}catch(e){}}
    const r=await Promise.race([d.commenta(sit,w,cands),new Promise(res=>setTimeout(()=>res(null),1500))]);
    if(r){const c=cands.find(x=>x.k===r.k);return {n:r.n,sit:r.sit,t:r.t,k:r.k,via:'SUREKSI'}}
  }catch(e){}
  return base;
}
async function say(sit){const p=await viaAehtra(sit,last.seen);if(p)show(p)}
let box=null,cur=null,seenW=new Set(),last={id:null,best:0,n:0,flat:0,seen:new Set(),lastShown:-9,ended:null};
function vote(k,v,p){try{const d=window.__affDir;if(d&&d.votaPersonaggio)d.votaPersonaggio(k,v,p)}catch(e){}const D=rd();D.w=D.w||{};D.w[k]=Math.max(-4,Math.min(6,(D.w[k]||0)+v));D.n=(D.n||0)+1;
  if(p&&k.startsWith('g|')){D.L=D.L||[];D.bad=D.bad||[];
    if(v>0&&!D.L.some(x=>x.k===k)){D.L.push({k,n:p.n,sit:p.sit,t:p.t});D.L=D.L.slice(-90)}
    if(v<0){D.bad.push(k);D.bad=D.bad.slice(-200);D.L=D.L.filter(x=>x.k!==k)}}
  wr(D)}
const AVP={
 NOVA:{inizio:'A',tiepido:'A',risolto:'A',freddo:'C',fermo:'C',perso:'C',caldo:'B',bollente:'B',progresso:'B'},
 ATLAS:{inizio:'A',fermo:'A',risolto:'A',freddo:'C',perso:'C',tiepido:'B',caldo:'B',bollente:'B',progresso:'B'},
 LOKI:{inizio:'A',tiepido:'A',fermo:'A',freddo:'C',perso:'C',caldo:'B',bollente:'B',progresso:'B',risolto:'B'}
};
const SK={NOVA:['#f3e0cf','#c9a58c'],ATLAS:['#d6b390','#9c7a5e'],LOKI:['#e2c8b7','#b99a8b']};
const BD={NOVA:'#2b1f5c',ATLAS:'#12264a',LOKI:'#2a0b26'};
function hand(x,y,sk,sd,rot,kind){
  let o='<g transform="rotate('+(rot||0)+' '+x+' '+y+')">';
  if(kind==='fist'){
    o+='<ellipse cx="'+x+'" cy="'+y+'" rx="6.6" ry="6" fill="'+sk+'"/><path d="M'+(x-4)+' '+(y-4)+' v4 M'+x+' '+(y-5)+' v5 M'+(x+4)+' '+(y-4)+' v4" stroke="'+sd+'" stroke-width=".8" opacity=".7"/><path d="M'+(x-6)+' '+(y+1)+' q-3 -3 -1 -6" stroke="'+sk+'" stroke-width="3.2" stroke-linecap="round" fill="none"/>';
  }else if(kind==='point'){
    o+='<ellipse cx="'+x+'" cy="'+(y+2)+'" rx="6" ry="5.6" fill="'+sk+'"/><path d="M'+(x+1)+' '+(y-1)+' l0 -13" stroke="'+sk+'" stroke-width="3.3" stroke-linecap="round"/><circle cx="'+(x-3.5)+'" cy="'+(y-1)+'" r="2.3" fill="'+sk+'"/><circle cx="'+(x+4.5)+'" cy="'+(y-.5)+'" r="2.2" fill="'+sk+'"/><path d="M'+(x-6)+' '+(y+3)+' q-4 -2 -3 -6" stroke="'+sk+'" stroke-width="3" stroke-linecap="round" fill="none"/>';
  }else{
    o+='<ellipse cx="'+x+'" cy="'+y+'" rx="6.6" ry="7.4" fill="'+sk+'"/>';
    const fx=[[-5,-5.5,-1.4,-8.5],[-1.7,-7.4,-.4,-10.5],[1.8,-7.4,.5,-10],[5,-5,1.8,-7.5]];
    for(const a of fx)o+='<path d="M'+(x+a[0])+' '+(y+a[1])+' l'+a[2]+' '+a[3]+'" stroke="'+sk+'" stroke-width="3" stroke-linecap="round"/>';
    o+='<path d="M'+(x-6)+' '+(y+2)+' q-4 -4 -3 -8" stroke="'+sk+'" stroke-width="3.2" stroke-linecap="round" fill="none"/><path d="M'+(x-3)+' '+(y+4)+' q3 3 6 0" stroke="'+sd+'" stroke-width=".8" fill="none" opacity=".6"/>';
  }
  return o+'</g>';
}
const ARM={ // [gomito x,y, mano x,y, rotazione, tipo, classe animata]   (braccio destro; il sinistro è lo specchio)
  down:[112,128,110,146,0,'open',''],
  wave:[112,124,105,92,0,'open','fa'],
  card:[112,124,105,94,0,'open',''],
  point:[110,110,128,98,78,'point','fp'],
  chin:[100,130,73,94,-48,'open',''],
  chest:[102,130,68,114,-72,'open',''],
  fist:[112,122,106,84,0,'fist','fa'],
  cross:[98,130,52,116,-80,'open','']
};
function arm(type,sk,sd,B,c,left){
  const A=ARM[type]||ARM.down,ex=A[0],ey=A[1],hx=A[2],hy=A[3],hr=A[4],hk=A[5],cl=A[6];
  const px=ex+(hx-ex)*.9,py=ey+(hy-ey)*.9,c1x=ex+(hx-ex)*.6,c1y=ey+(hy-ey)*.6,c2x=ex+(hx-ex)*.78,c2y=ey+(hy-ey)*.78;
  const g='<path d="M94 106 L'+ex+' '+ey+'" stroke="'+B+'" stroke-width="13" stroke-linecap="round"/>'+
   '<g'+(cl?' class="'+cl+'" style="transform-origin:'+ex+'px '+ey+'px"':'')+'><path d="M'+ex+' '+ey+' L'+px+' '+py+'" stroke="'+B+'" stroke-width="12" stroke-linecap="round"/>'+
   '<path d="M'+c1x+' '+c1y+' L'+c2x+' '+c2y+'" stroke="'+c+'" stroke-width="13.4" opacity=".9"/>'+hand(hx,hy,sk,sd,hr,hk)+
   (type==='card'?'<g transform="rotate(16 '+hx+' '+(hy-12)+')"><rect x="'+(hx-7.5)+'" y="'+(hy-33)+'" width="15" height="21" rx="2.2" fill="#f4ecf6" stroke="'+c+'" stroke-width="1.1"/><path d="M'+hx+' '+(hy-27)+' l3.4 5 -3.4 5 -3.4 -5z" fill="'+c+'"/></g>':'')+'</g>';
  return left?'<g transform="translate(120 0) scale(-1 1)">'+g+'</g>':g;
}
const POSE={
 NOVA:{inizio:['down','wave'],freddo:['chest','down'],tiepido:['down','wave'],caldo:['down','point'],bollente:['fist','down'],progresso:['down','fist'],fermo:['chin','down'],risolto:['down','fist'],perso:['chest','down']},
 ATLAS:{inizio:['cross','cross'],freddo:['chin','down'],tiepido:['down','point'],caldo:['point','down'],bollente:['down','point'],progresso:['down','point'],fermo:['cross','cross'],risolto:['down','chest'],perso:['cross','cross']},
 LOKI:{inizio:['card','wave'],freddo:['card','chin'],tiepido:['card','down'],caldo:['card','point'],bollente:['card','fist'],progresso:['card','point'],fermo:['card','chin'],risolto:['card','fist'],perso:['card','chest']}
};
function eye(x,ir){return '<g class="ey"><ellipse cx="'+x+'" cy="56" rx="5" ry="2.9" fill="#f6f1ea"/><circle cx="'+x+'" cy="56" r="2.4" fill="'+ir+'"/><circle cx="'+x+'" cy="56" r="1.1" fill="#0b0820"/><circle cx="'+(x+.8)+'" cy="55.2" r=".6" fill="#fff"/><path d="M'+(x-5.4)+' 56.2 Q'+x+' 51.6 '+(x+5.4)+' 56.2" stroke="#1a1236" stroke-width="1.15" fill="none" stroke-linecap="round"/></g>'}
function fig(n,sit){
  const sk=SK[n][0],sd=SK[n][1],bd=BD[n],c='var(--c)';
  const defs='<defs><radialGradient id="fc'+n+'" cx=".38" cy=".32" r=".85"><stop offset="0" stop-color="'+sk+'"/><stop offset="1" stop-color="'+sd+'"/></radialGradient><linearGradient id="bd'+n+'" x1="0" y1="0" x2=".3" y2="1"><stop offset="0" stop-color="'+bd+'"/><stop offset="1" stop-color="#0b0820"/></linearGradient><linearGradient id="rm'+n+'" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="'+c+'" stop-opacity=".55"/><stop offset=".25" stop-color="'+c+'" stop-opacity="0"/></linearGradient></defs>';
  const S='url(#fc'+n+')',B='url(#bd'+n+')';
  const HEAD='M40 52 Q40 35 60 33 Q80 35 80 52 L79 62 Q77 77 60 83 Q43 77 41 62Z';
  let back='',front='',chest='',eyes='',brows='',mouthCol='#8a3a4c',orb='',extra='',ears='',hairF='';
  if(n==='NOVA'){
    orb='<path d="M60 4 l2 5 5 2 -5 2 -2 5 -2 -5 -5 -2 5 -2z M118 62 l1.5 4 4 1.5 -4 1.5 -1.5 4 -1.5 -4 -4 -1.5 4 -1.5z M2 62 l1.5 4 4 1.5 -4 1.5 -1.5 4 -1.5 -4 -4 -1.5 4 -1.5z" fill="'+c+'" opacity=".9"/>';
    back='<ellipse cx="60" cy="22" rx="28" ry="7.5" fill="none" stroke="'+c+'" stroke-width="2.2"/><ellipse cx="60" cy="22" rx="28" ry="7.5" fill="none" stroke="#fff" stroke-width=".7" stroke-dasharray="2 5" opacity=".8"/>'+
      '<path d="M36 58 Q26 30 60 24 Q94 30 84 58 Q92 96 86 124 L72 106 L60 110 L48 106 L34 124 Q28 96 36 58Z" fill="#1a1236"/><path d="M46 36 Q38 70 42 108 M54 30 Q48 70 50 108 M74 30 Q78 70 76 108 M82 40 Q86 70 80 108" stroke="'+c+'" stroke-width=".7" fill="none" opacity=".55"/>';
    hairF='<path d="M38 64 Q31 92 35 122 Q45 112 48 94 Q46 78 43 66Z" fill="#1a1236" stroke="'+c+'" stroke-width=".7"/><path d="M82 64 Q89 92 85 122 Q75 112 72 94 Q74 78 77 66Z" fill="#1a1236" stroke="'+c+'" stroke-width=".7"/>';
    front='<path d="M39 56 Q41 33 60 31 Q80 33 81 56 Q76 44 66 41 Q60 49 52 43 Q44 46 39 56Z" fill="#1a1236" stroke="'+c+'" stroke-width=".8"/><path d="M52 34 Q58 42 53 46 M68 34 Q62 42 67 46" stroke="'+c+'" stroke-width=".6" fill="none" opacity=".7"/>';
    brows='<path d="M45 49 Q51 46 56 48.5" stroke="#1a1236" stroke-width="1.8" fill="none" stroke-linecap="round"/><path d="M64 48.5 Q69 46 75 49" stroke="#1a1236" stroke-width="1.8" fill="none" stroke-linecap="round"/>';
    eyes=eye(51,c)+eye(69,c);
    ears='<path d="M39 62 l-3 5 3 -1z M81 62 l3 5 -3 -1z" fill="'+c+'"/>';
    chest='<path d="M42 90 Q60 106 78 90 L74 87 Q60 98 46 87Z" fill="#14103a" stroke="'+c+'" stroke-width="1.2"/><path d="M28 112 Q34 128 31 150 M92 112 Q86 128 89 150" stroke="#000" stroke-width="2" opacity=".28" fill="none"/><path d="M60 102 V150" stroke="'+c+'" stroke-width="1" opacity=".7"/><path d="M60 108 L63 117 L72 120 L63 123 L60 132 L57 123 L48 120 L57 117Z" fill="'+c+'"/><g fill="'+c+'" opacity=".8"><circle cx="40" cy="104" r="1.2"/><circle cx="34" cy="112" r="1.2"/><circle cx="80" cy="104" r="1.2"/><circle cx="86" cy="112" r="1.2"/></g>';
  }else if(n==='ATLAS'){
    orb='<polygon points="60,3 65,6 65,12 60,15 55,12 55,6" fill="none" stroke="'+c+'" stroke-width="1.2"/><polygon points="116,66 120,69 120,74 116,77 112,74 112,69" fill="'+c+'" opacity=".8"/><polygon points="4,66 8,69 8,74 4,77 0,74 0,69" fill="'+c+'" opacity=".8"/>';
    back='<path d="M37 58 Q36 30 60 28 Q84 30 83 58 L81 66 L39 66Z" fill="#101c36"/>';
    hairF='<polygon points="10,100 22,90 36,96 34,110 18,112" fill="#0b1a35" stroke="'+c+'" stroke-width="1.4"/><polygon points="110,100 98,90 84,96 86,110 102,112" fill="#0b1a35" stroke="'+c+'" stroke-width="1.4"/><circle cx="22" cy="100" r="1.6" fill="'+c+'"/><circle cx="98" cy="100" r="1.6" fill="'+c+'"/>';
    front='<path d="M39 53 Q40 32 60 30 Q80 32 81 53 Q74 44 62 43 L56 40 Q46 43 39 53Z" fill="#101c36" stroke="'+c+'" stroke-width=".7"/><path d="M50 33 L58 40 M62 32 L68 40" stroke="'+c+'" stroke-width=".6" opacity=".6"/><rect x="38" y="51" width="44" height="10" rx="5" fill="#06122a" stroke="'+c+'" stroke-width="1.2"/><rect x="41" y="53.5" width="38" height="5" rx="2.5" fill="'+c+'" opacity=".85"/><rect class="sc" x="42" y="53" width="5" height="6" rx="2" fill="#fff" opacity=".8"/><path d="M38 56 H34 L32 48" stroke="'+c+'" stroke-width="1.4" fill="none"/><circle cx="32" cy="47" r="1.8" fill="'+c+'"/>';
    brows='';
    ears='<ellipse cx="39.5" cy="63" rx="2.6" ry="4.4" fill="'+sd+'"/><ellipse cx="80.5" cy="63" rx="2.6" ry="4.4" fill="'+sd+'"/>';
    chest='<path d="M40 90 L60 104 L80 90 L76 87 L60 96 L44 87Z" fill="#0a1830" stroke="'+c+'" stroke-width="1.2"/><rect x="44" y="104" width="32" height="30" rx="4" fill="#0a1830" stroke="'+c+'" stroke-width="1.1"/><circle cx="60" cy="118" r="9.5" fill="none" stroke="'+c+'" stroke-width="1.5"/><path d="M60 109 L63 118 L60 127 L57 118Z M50.5 118 H69.5" fill="'+c+'" stroke="'+c+'" stroke-width="1"/><path d="M48 108 H54 M66 108 H72 M48 130 H54 M66 130 H72" stroke="'+c+'" stroke-width="1" opacity=".8"/>';
    extra='<g class="ho"><circle cx="104" cy="66" r="11" fill="none" stroke="'+c+'" stroke-width="1.2" stroke-dasharray="3 3"/><circle cx="104" cy="55" r="1.8" fill="'+c+'"/></g><circle cx="104" cy="66" r="6" fill="'+c+'" opacity=".22"/>';
    mouthCol='#7a4a40';
  }else{
    orb='<path d="M60 3 l4 6 -4 6 -4 -6z M118 62 l3 5 -3 5 -3 -5z M2 62 l3 5 -3 5 -3 -5z" fill="'+c+'" opacity=".9"/>';
    back='<path d="M30 72 Q26 18 60 14 Q94 18 90 72 L104 104 L16 104Z" fill="#3b0f33" stroke="'+c+'" stroke-width="1"/><path d="M34 70 Q36 40 46 28 M86 70 Q84 40 74 28 M24 96 Q40 84 46 70 M96 96 Q80 84 74 70" stroke="'+c+'" stroke-width=".7" fill="none" opacity=".5"/>';
    front='<path d="M60 36 Q43 36 41 58 Q42 72 55 80 L60 80Z" fill="#f4ecf6" stroke="'+c+'" stroke-width="1.2"/><path d="M60 36 Q50 40 46 50 M43 62 Q50 70 56 76" stroke="'+c+'" stroke-width=".8" fill="none" opacity=".9"/><path d="M52 44 L48 58 M49 64 L56 70" stroke="#b9a0c4" stroke-width=".7" fill="none"/><path d="M46 55 Q51 53 56 56" stroke="#2a0b26" stroke-width="2.4" fill="none" stroke-linecap="round"/><path d="M32 66 Q30 22 60 20 Q90 22 88 66" fill="none" stroke="'+c+'" stroke-width="1.8"/><path d="M38 46 Q46 30 60 28 Q74 30 80 44 Q70 36 60 38 Q48 38 38 46Z" fill="#3b0f33"/>';
    brows='<path d="M64 48 Q70 44 76 48" stroke="#2a0b26" stroke-width="1.8" fill="none" stroke-linecap="round"/>';
    eyes=eye(69,c);
    chest='<path d="M26 100 L60 134 M94 100 L60 134" stroke="'+c+'" stroke-width="1.6" fill="none"/><path d="M60 100 V150" stroke="'+c+'" stroke-width="1" opacity=".6"/><path d="M60 110 l7 9 -7 9 -7 -9z" fill="'+c+'" opacity=".9"/><path d="M52 98 Q60 108 68 98" stroke="'+c+'" stroke-width="1.2" fill="none"/><path d="M30 122 Q40 128 38 150 M90 122 Q80 128 82 150" stroke="#000" stroke-width="2" opacity=".3" fill="none"/>';
    extra='';
    mouthCol='#7a2750';
  }
  const mouth='<g class="mo"><ellipse cx="60" cy="72.5" rx="4.6" ry="1.2" fill="#2e0e1a"/></g><path d="M54.4 71.8 Q57 70.2 60 71.2 Q63 70.2 65.6 71.8" stroke="'+mouthCol+'" stroke-width="1.5" fill="none" stroke-linecap="round"/><path class="ml" d="M55.6 73.2 Q60 75.8 64.4 73.2" stroke="'+mouthCol+'" stroke-width="1.8" fill="none" stroke-linecap="round"/>'+(n==='LOKI'?'<path d="M65.5 71.6 q2.6 -.2 3.6 -2.4" stroke="'+mouthCol+'" stroke-width="1.3" fill="none" stroke-linecap="round"/>':'');
  const nose='<path d="M60 58 L58.2 67 Q60 69 61.8 67" stroke="'+sd+'" stroke-width="1.1" fill="none" stroke-linecap="round" opacity=".85"/><ellipse cx="53" cy="64" rx="4" ry="2.4" fill="#fff" opacity=".12"/><ellipse cx="67" cy="64" rx="4" ry="2.4" fill="#fff" opacity=".12"/>';
  const body='<path d="M6 150 L13 114 Q19 95 44 90 L76 90 Q101 95 107 114 L114 150Z" fill="'+B+'" stroke="'+c+'" stroke-width="1"/><path d="M6 150 L13 114 Q19 95 44 90 L50 90 Q30 100 26 150Z" fill="url(#rm'+n+')"/>';
  const ps=(POSE[n]&&POSE[n][sit])||POSE[n].inizio;
  const arms=arm(ps[0],S,sd,B,c,true)+arm(ps[1],S,sd,B,c,false);
  const head='<rect x="52" y="76" width="16" height="20" rx="5" fill="'+S+'"/><ellipse cx="60" cy="88" rx="9" ry="4" fill="#000" opacity=".22"/>'+ears+'<path d="'+HEAD+'" fill="'+S+'"/><path d="M41 62 Q44 76 60 83 Q76 76 79 62 Q70 80 60 80 Q50 80 41 62Z" fill="#000" opacity=".08"/>';
  return '<svg viewBox="-14 -2 148 154">'+defs+'<g class="orb">'+orb+'</g><g class="bob">'+back+body+chest+hairF+arms+head+nose+brows+eyes+mouth+front+extra+'</g></svg>';
}
let hideT=null,typeT=null;
(function(){const st=document.createElement('style');st.textContent=`
#affChat{position:fixed;top:calc(env(safe-area-inset-top,0px) + 62px);z-index:9998;display:flex;align-items:flex-start;gap:0;max-width:92vw;pointer-events:none;transition:opacity .35s;--d:-1}#affChat.R{--d:1}
#affChat.L{left:0;flex-direction:row}
#affChat.R{right:0;flex-direction:row-reverse}
#affChat .fg{transform:translateX(calc(var(--d)*100%))}
#affChat.in .fg{animation:affpull 1.05s cubic-bezier(.3,.9,.3,1) forwards}
#affChat .hd{position:absolute;top:var(--y);width:24px;height:20px;opacity:0;z-index:2;color:var(--c)}
#affChat.L .hd{left:-3px}#affChat.R .hd{right:-3px;transform:scaleX(-1)}
#affChat .hd svg{width:100%;height:100%;display:block;filter:drop-shadow(0 0 4px var(--c))}
#affChat.in .hd{animation:afftug 1.05s ease-out forwards}
#affChat.in .hd.h2{animation-delay:.12s}
#affChat .tt{opacity:0;transition:opacity .4s .75s}#affChat.in .tt{opacity:1}
@keyframes affpull{0%{transform:translateX(calc(var(--d)*100%))}22%{transform:translateX(calc(var(--d)*100%))}40%{transform:translateX(calc(var(--d)*72%)) rotate(calc(var(--d)*-5deg))}52%{transform:translateX(calc(var(--d)*80%)) rotate(0)}72%{transform:translateX(calc(var(--d)*38%)) rotate(calc(var(--d)*-3deg))}100%{transform:translateX(calc(var(--d)*20%)) rotate(0)}}
@keyframes afftug{0%{opacity:0;transform:translateX(calc(var(--d)*-12px))}18%,70%{opacity:1;transform:translateX(0)}100%{opacity:0;transform:translateX(calc(var(--d)*-10px))}}
#affChat.R .hd{--s:-1}
#affChat.out{opacity:0}
#affChat .fg{flex:none;width:130px;height:84px;overflow:hidden;filter:drop-shadow(0 0 10px var(--c));-webkit-mask-image:radial-gradient(ellipse 52% 68% at 50% 26%,#000 55%,transparent 100%);mask-image:radial-gradient(ellipse 52% 68% at 50% 26%,#000 55%,transparent 100%)}
#affChat .fg img{display:block;width:100%;height:auto;margin-top:-4px}
#affChat.talk .fg img{animation:affpu .7s ease-in-out infinite alternate}
@keyframes affpu{from{transform:scale(1)}to{transform:scale(1.02)}}
#affChat.R .fg svg{transform:scaleX(-1)}
#affChat .fg svg{width:100%;height:100%;display:block;overflow:visible}
#affChat .bob{animation:affbob 2.6s ease-in-out infinite}
@keyframes affbob{50%{transform:translateY(2.5px)}}
@keyframes affrot{to{transform:rotate(360deg)}}
#affChat.talk .fp{animation:affpt .5s ease-in-out infinite alternate}
@keyframes affpt{from{transform:rotate(-4deg)}to{transform:rotate(5deg)}}
#affChat .orb{transform-origin:60px 60px;animation:affrot 16s linear infinite}
#affChat .ho{transform-origin:104px 66px;animation:affrot 5s linear infinite}
#affChat .sc{animation:affsc 2.4s ease-in-out infinite alternate}
@keyframes affsc{to{transform:translateX(30px)}}
#affChat.talk .ml{animation:affml .24s ease-in-out infinite alternate}
@keyframes affml{to{transform:translateY(2.6px)}}
#affChat .fa{transform-origin:112px 124px}
#affChat.talk .fa{animation:affwave .55s ease-in-out infinite alternate}
@keyframes affwave{from{transform:rotate(-10deg)}to{transform:rotate(14deg)}}
#affChat .mo{transform-origin:60px 73px;transform-box:view-box}
#affChat.talk .mo{animation:affmo .24s ease-in-out infinite alternate}
@keyframes affmo{from{transform:scaleY(1)}to{transform:scaleY(3.4)}}
#affChat .ey{transform-origin:60px 56px;animation:affbl 4.5s infinite}
@keyframes affbl{0%,94%,100%{transform:scaleY(1)}97%{transform:scaleY(.1)}}
#affChat .tt{position:relative;margin-top:10px;margin-left:-14px;margin-right:-14px;padding:2px 6px;max-width:190px;font-size:1rem;line-height:1.4;color:#fff;text-shadow:0 1px 6px #000,0 0 12px #000,0 0 3px var(--c)}
#affChat.R .tt{text-align:right}
#affChat .tt::before{content:'';position:absolute;inset:-16px -22px;z-index:-1;background:radial-gradient(closest-side,rgba(8,6,26,.7),rgba(8,6,26,0))}
#affChat .nm{display:block;font:700 9px/1 system-ui;letter-spacing:.16em;color:var(--c);margin-bottom:3px}
#affChat .v{display:none;margin-top:2px;pointer-events:auto}
#affChat.done .v{display:block}
#affChat .v button{background:none;border:0;font-size:.95rem;opacity:.65;padding:2px 7px;cursor:pointer}
#affChat .cur{display:inline-block;width:5px;height:.95em;vertical-align:-2px;background:var(--c);margin-left:2px;animation:affc .5s infinite alternate}
#affChat.done .cur{display:none}
@keyframes affc{to{opacity:0}}
`;document.head.appendChild(st)})();
function show(p){
  clearTimeout(hideT);clearInterval(typeT);if(box){box.remove();box=null}
  const c=CH[p.n],side=Math.random()<.5?'L':'R';
  box=document.createElement('div');box.id='affChat';box.className=side;box.style.setProperty('--c',c.c);
  const fg=document.createElement('div');fg.className='fg';const pz=(AVP[p.n]||AVP.NOVA)[p.sit]||'A',im=new Image();im.alt=p.n;im.decoding='async';im.src='neural/av-'+p.n+'-'+pz+'.webp?v='+(window.__AFFINITY_NEURAL_VER||'1');im.onerror=()=>{fg.innerHTML=fig(p.n,p.sit)};fg.appendChild(im);
  const tt=document.createElement('div');tt.className='tt';
  const nm=document.createElement('span');nm.className='nm';nm.textContent=p.n;
  const tx=document.createElement('span'),cur=document.createElement('i');cur.className='cur';
  const v=document.createElement('div');v.className='v';
  const mk=(t,val)=>{const b=document.createElement('button');b.type='button';b.textContent=t;b.onclick=()=>{vote(p.k,val,p);v.innerHTML='<span style="font-size:.75rem;opacity:.6">grazie</span>';hideT=setTimeout(close,1200)};return b};
  v.append(mk('👍',1),mk('👎',-2));tt.append(nm,tx,cur,v);const hand=y=>{const h=document.createElement('span');h.className='hd'+(y>50?' h2':'');h.style.setProperty('--y',y+'px');h.innerHTML='<svg viewBox="0 0 24 20"><path d="M1 7c0-2 2-3 4-3h4c1-2 4-2 5 0 1-1 4-1 5 1 2-1 4 0 4 2v4c0 4-3 7-7 7H8c-4 0-7-3-7-7z" fill="#1b1740" stroke="currentColor" stroke-width="1.6"/><path d="M9 5v5M14 5v5M19 7v4" stroke="currentColor" stroke-width="1.1" stroke-linecap="round"/></svg>';return h};box.append(hand(46),hand(66),fg,tt);document.body.appendChild(box);
  const close=()=>{if(!box)return;box.classList.add('out');const b=box;setTimeout(()=>{if(b.parentNode)b.remove();if(box===b)box=null},360)};
  const me=box;void me.offsetWidth;me.classList.add('in','talk');
  let n=0;const full=p.t;
  setTimeout(()=>{typeT=setInterval(()=>{if(box!==me){clearInterval(typeT);return}n++;tx.textContent=full.slice(0,n);if(n>=full.length){clearInterval(typeT);me.classList.remove('talk');me.classList.add('done');hideT=setTimeout(close,Math.max(6000,full.length*90))}},32)},1250);
  try{const d=window.__affDir;if(d&&d.detto)d.detto(p,p.sit)}catch(e){}last.seen.add(p.k);try{const D=rd();D.rc=(D.rc||[]).concat(p.k).slice(-60);wr(D)}catch(e){}
}
function scoreOf(row){const sp=row.querySelector('span');return parseFloat(String(sp&&sp.textContent||'').replace(',','.'))||0}
function tick(){
  try{
    if(typeof R==='undefined'||!R||!R.id)return;
    if(last.id!==R.id){last={id:R.id,best:0,n:0,flat:0,seen:new Set(),lastShown:-9,ended:null,words:new Set()};if(box){box.remove();box=null}}
    const g=document.getElementById('guesses');if(!g)return;
    const rows=[...g.querySelectorAll('.guess')];
    if(R.end&&last.ended!==R.end){last.ended=R.end;say(R.end==='solved'?'risolto':'perso');return}
    if(R.end)return;
    let fresh=null,mx=last.best;
    for(const r of rows){const w=((r.firstElementChild&&r.firstElementChild.textContent)||'').trim().toLowerCase();if(!w||last.words.has(w))continue;last.words.add(w);fresh={w,s:scoreOf(r)}}
    if(!fresh)return;
    last.n++;last.w=fresh.w;last.fs=fresh.s;const s=fresh.s,prev=last.best;let sit=s>=70?'bollente':s>=40?'caldo':s>=15?'tiepido':'freddo';
    if(s>prev+12&&prev>0)sit='progresso';
    if(s>last.best){last.best=s;last.flat=0}else last.flat++;
    if(last.flat>=3){sit='fermo';last.flat=0}
    if(last.n===1&&sit==='freddo')sit='inizio';
    if(sit==='tiepido'||sit==='freddo'){if(last.n-last.lastShown<2)return}
    last.lastShown=last.n;say(sit);
  }catch(e){}
}
const g0=()=>document.getElementById('guesses');
let t=0;const iv=setInterval(()=>{const g=g0();if(g){clearInterval(iv);new MutationObserver(()=>setTimeout(tick,30)).observe(g,{childList:true,subtree:true});const rs=document.getElementById('result');if(rs)new MutationObserver(()=>setTimeout(tick,30)).observe(rs,{childList:true,attributes:true})}else if(++t>200)clearInterval(iv)},150);
window.AffinityChars={say:s=>{say(s)},names:()=>NAMES.slice(),learned:()=>(rd().L||[]).length,weights:()=>rd().w||{}};
}catch(e){console.error('chars',e)}})();
