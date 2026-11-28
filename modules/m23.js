/* AFFINITY · game-ux: plurali = 100%, correzione automatica, spiegazione che resta, tastiera interna.
   Agganci (applicati da build.py): AffinityLingua2.inflected / autocorrect / note. */
(function(){
'use strict';
const $=id=>document.getElementById(id);
const fold=s=>String(s).normalize('NFD').replace(/\p{M}/gu,'');
const stripArt=w=>w.replace(/^(?:(?:il|lo|la|i|gli|le|un|uno|una) |l'|un')/u,'');

/* ---------- morfologia: forme valide (plurale) di una parola ---------- */
function forms(t){
  t=String(t||'').toLowerCase().trim();const o=new Set([t]);if(!t||/\s/.test(t))return o;
  const add=x=>{if(x)o.add(x)};
  if(/io$/.test(t)){add(t.slice(0,-1));if(t.length<=4)add(t.slice(0,-1)+'ii')}      // formaggio→formaggi · zio→zii
  else if(/[cg]o$/.test(t)){add(t.slice(0,-1)+'hi');add(t.slice(0,-1)+'i')}            // fungo→funghi · medico→medici
  else if(/[cg]a$/.test(t)){add(t.slice(0,-1)+'he')}                                    // formica→formiche
  else if(/ista$/.test(t)){add(t.slice(0,-1)+'i');add(t.slice(0,-1)+'e')}               // artista→artisti/artiste
  else if(/ma$/.test(t)){add(t.slice(0,-1)+'i');add(t.slice(0,-1)+'e')}                 // problema→problemi
  else if(/o$/.test(t))add(t.slice(0,-1)+'i');
  else if(/a$/.test(t))add(t.slice(0,-1)+'e');
  else if(/e$/.test(t))add(t.slice(0,-1)+'i');
  if(/[cg]ia$/.test(t)){add(t.slice(0,-2)+'e');add(t.slice(0,-1)+'e')}                  // pioggia→piogge · farmacia→farmacie
  if(/[cg]ie$/.test(t)){add(t.slice(0,-3)+'ia')}
  if(/(?:tà|tù|ì|è)$/.test(t))add(t);                                                    // invariabili
  return o;
}
function inflected(a,w){
  a=String(a||'').toLowerCase().trim();w=stripArt(String(w||'').toLowerCase().trim());
  if(!a||!w)return false;
  if(a===w)return true;
  const fa=fold(a),fw=fold(w);
  if(fa===fw)return true;                                // accento dimenticato/sbagliato
  for(const f of forms(a))if(f===w||fold(f)===fw)return true;
  return false;
}

/* ---------- correzione automatica di refusi/accenti ---------- */
let LEX=null,BY=null,KNOWN=null;
function buildLex(){
  if(LEX)return;
  const s=new Set();
  try{VI.forEach(x=>s.add(x))}catch(e){}
  try{for(const k in K.lex)s.add(k)}catch(e){}
  try{for(const c of Object.values(D.c))if(c&&c[1])s.add(String(c[1]).toLowerCase())}catch(e){}
  KNOWN=s;
  LEX=[...s].filter(x=>typeof x==='string'&&/^[a-zàèéìòùáíóú']{3,24}$/.test(x));
  BY=new Map();for(const w of LEX){const k=w.length;(BY.get(k)||BY.set(k,[]).get(k)).push(w)}
}
function dl(a,b,max){                                   // Damerau-Levenshtein con soglia
  const n=a.length,m=b.length;if(Math.abs(n-m)>max)return max+1;
  let pp=null,p=Array.from({length:m+1},(_,j)=>j);
  for(let i=1;i<=n;i++){
    const c=[i];let lo=i;
    for(let j=1;j<=m;j++){
      let v=Math.min(p[j]+1,c[j-1]+1,p[j-1]+(a[i-1]===b[j-1]?0:1));
      if(i>1&&j>1&&a[i-1]===b[j-2]&&a[i-2]===b[j-1])v=Math.min(v,pp[j-2]+1);
      c[j]=v;if(v<lo)lo=v;
    }
    if(lo>max)return max+1;pp=p;p=c;
  }
  return p[m];
}
let NOTE='';
function note(){const n=NOTE;NOTE='';return n}
function isKnown(w){buildLex();return KNOWN.has(w)}
function autocorrect(p,w){
  NOTE='';
  w=String(w||'').toLowerCase().trim();
  if(!w||/\s/.test(w)||w.length<4)return null;
  const bare=stripArt(w);
  if(bare!==w)w=bare;
  const maxd=w.length>=9?2:1;
  // 1) la parola è già valida (anche come forma della risposta): niente correzione
  if(p){for(const a of [p[2],...(p[5]||[])])if(inflected(a,w))return null}
  if(isKnown(w))return null;
  // 2) vicina alla soluzione o a una sua forma: corregge in quella
  if(p){for(const a of [p[2],...(p[5]||[])]){
    for(const f of forms(a)){if(dl(fold(w),fold(f),maxd)<=maxd&&w[0]===f[0]){NOTE=`Ho corretto «${w}» in «${f}». `;return f}}
  }}
  // 3) la parola esistente più vicina, solo se unica
  buildLex();
  let best=null,bd=maxd+1,tie=false;
  for(let L=w.length-maxd;L<=w.length+maxd;L++){
    const arr=BY.get(L);if(!arr)continue;
    for(const c of arr){
      if(c[0]!==w[0]&&fold(c)[0]!==fold(w)[0])continue;
      const d=dl(fold(w),fold(c),maxd);
      if(d>maxd)continue;
      if(d<bd){bd=d;best=c;tie=false}else if(d===bd&&c!==best){
        // a parità, preferisce chi coincide con gli accenti scritti
        if(c===w)return null;tie=true}
    }
  }
  if(best&&!tie){NOTE=`Ho corretto «${w}» in «${best}». `;return best}
  return null;
}

function mark(a,b){a=stripArt(String(a||'').toLowerCase().trim());b=String(b||'').toLowerCase().trim();
  if(a&&b&&a!==b&&!inflected(b,a)&&!inflected(a,b))NOTE=`Ho corretto «${a}» in «${b}». `}

/* ---------- sinonimi: auto = automobile ---------- */
let SIN=null;
try{fetch('neural/affinity-sinonimi.json').then(r=>r.json()).then(j=>{SIN=j}).catch(()=>{})}catch(e){}
const SYN_MODES=['classic','training','infinite','adventure'];   // nelle gare e in Hardcore restano criteri rigorosi
function lemmaCands(w){
  const o=[w];
  if(/chi$/.test(w))o.push(w.slice(0,-2)+'co');if(/ghi$/.test(w))o.push(w.slice(0,-2)+'go');
  if(/che$/.test(w))o.push(w.slice(0,-3)+'ca');if(/ghe$/.test(w))o.push(w.slice(0,-3)+'ga');
  if(/i$/.test(w))o.push(w.slice(0,-1)+'o',w.slice(0,-1)+'e',w.slice(0,-1)+'io');
  if(/e$/.test(w))o.push(w.slice(0,-1)+'a');
  return o;
}
function synLevel(a,w){
  if(!SIN)return null;a=String(a).toLowerCase().trim();w=stripArt(String(w).toLowerCase().trim());
  if(!a||!w||/\s/.test(a+w))return null;
  const as=lemmaCands(a),ws=lemmaCands(w);
  for(const x of as)for(const y of ws)if(x!==y&&SIN.A[x]&&SIN.A[x].includes(y))return 'A';
  return null;
}
function synonym(p,w){
  let m='';try{m=mode}catch(e){}
  if(!p||!SYN_MODES.includes(m))return null;
  for(const a of [p[2],...(p[5]||[])]){
    const l=synLevel(a,w);
    if(l==='A')return 'A';
  }
  return null;
}
window.AffinityLingua2={forms,inflected,autocorrect,note,isKnown,mark,synonym,synLevel};

/* ---------- interfaccia: spiegazione che resta + tastiera interna ---------- */
const css=document.createElement('style');
css.textContent=`
#result .notice{font-size:1.06rem;line-height:1.55;opacity:1}
#result strong{font-size:1.12rem}
#affAvanti{display:block;width:100%;margin-top:14px;min-height:50px;font-size:1.05rem}
#affkb{margin:10px 0 4px;padding:8px 6px 6px;border-radius:16px;background:rgba(18,14,44,.72);
  border:1px solid rgba(180,160,255,.22);-webkit-backdrop-filter:blur(8px);backdrop-filter:blur(8px);user-select:none;-webkit-user-select:none;touch-action:manipulation}
#affkb[hidden]{display:none}
#affkb .r{display:flex;gap:4px;justify-content:center;margin-bottom:5px}
#affkb button{flex:1 1 0;min-width:0;height:42px;border-radius:10px;border:1px solid rgba(190,175,255,.25);
  background:rgba(255,255,255,.09);color:#fff;font:600 1.18rem/1 system-ui,sans-serif;padding:0;cursor:pointer}
#affkb button:active{background:rgba(160,130,255,.45);transform:scale(.96)}
#affkb button.w{flex:1.5 1 0}
#affkb button.sp{flex:5 1 0;font-size:.9rem}
#affkb button.go{flex:2.2 1 0;background:linear-gradient(135deg,#7b5cff,#c04bff);border-color:transparent;font-size:1rem}
#affkb .acc button{height:34px;font-size:1.05rem;background:rgba(255,255,255,.05)}
#affkbSwitch{display:block;margin:2px auto 0;background:none;border:0;color:#b9a9ff;font-size:.8rem;text-decoration:underline;cursor:pointer;height:auto;padding:6px}
`;
document.head.appendChild(css);

const KEY='affinity-kb-internal';
let internal=true;try{internal=localStorage.getItem(KEY)!=='0'}catch(e){}
let kb=null;
function press(ch){
  const i=$('guess');if(!i||i.disabled)return;
  if(ch==='⌫')i.value=i.value.slice(0,-1);
  else if(i.value.length<i.maxLength)i.value+=ch;
  i.dispatchEvent(new Event('input',{bubbles:true}));
  try{navigator.vibrate&&navigator.vibrate(6)}catch(e){}
}
function row(chars,cls){
  const d=document.createElement('div');d.className='r'+(cls?' '+cls:'');
  for(const c of chars){const b=document.createElement('button');b.type='button';b.textContent=c;b.setAttribute('aria-label',c==='⌫'?'Cancella':c);
    if(c==='⌫')b.className='w';
    b.addEventListener('pointerdown',e=>{e.preventDefault();press(c)});
    b.addEventListener('click',e=>e.preventDefault());d.append(b)}
  return d;
}
function build(){
  if(kb||!$('guessform'))return;
  kb=document.createElement('div');kb.id='affkb';kb.setAttribute('role','group');kb.setAttribute('aria-label','Tastiera');
  kb.append(row('àèéìòù\'','acc'),row('qwertyuiop'),row('asdfghjkl'),row('zxcvbnm⌫'));
  const last=document.createElement('div');last.className='r';
  const sp=document.createElement('button');sp.type='button';sp.className='sp';sp.textContent='spazio';
  sp.addEventListener('pointerdown',e=>{e.preventDefault();press(' ')});sp.addEventListener('click',e=>e.preventDefault());
  const go=document.createElement('button');go.type='button';go.className='go';go.textContent='Invia';
  go.addEventListener('pointerdown',e=>{e.preventDefault()});
  go.addEventListener('click',e=>{e.preventDefault();const f=$('guessform');f.requestSubmit?f.requestSubmit():$('send').click()});
  last.append(sp,go);kb.append(last);
  const sw=document.createElement('button');sw.id='affkbSwitch';sw.type='button';
  sw.onclick=()=>{internal=!internal;try{localStorage.setItem(KEY,internal?'1':'0')}catch(e){}apply()};
  kb.append(sw);
  $('guessform').insertAdjacentElement('afterend',kb);
}
function apply(){
  build();if(!kb)return;
  const inp=$('guess');
  const gameVisible=!$('game').classList.contains('hidden');
  let ended=false;try{ended=!!(R&&R.end)}catch(e){}
  if(internal){inp.setAttribute('inputmode','none');inp.setAttribute('enterkeyhint','send')}else inp.removeAttribute('inputmode');
  kb.hidden=!(internal&&gameVisible&&!ended);
  $('affkbSwitch').textContent=internal?'Usa la tastiera del telefono':'Usa la tastiera di AFFINITY';
  if(!internal){const b=document.getElementById('affkbOn');if(!b){const s=document.createElement('button');s.id='affkbOn';s.type='button';s.textContent='⌨ Tastiera AFFINITY';s.style.cssText='display:block;margin:6px auto;background:none;border:0;color:#b9a9ff;text-decoration:underline;font-size:.85rem;cursor:pointer';s.onclick=()=>{internal=true;try{localStorage.setItem(KEY,'1')}catch(e){}apply()};kb.insertAdjacentElement('afterend',s)}}
  const ob=document.getElementById('affkbOn');if(ob)ob.hidden=internal||!gameVisible||ended;
}

function classicStop(){try{const c=S.classicSession;return c&&c.solved>0&&c.solved%3===0}catch(e){return false}}

/* ---- Riesamina: il giocatore segnala che una parola doveva valere di più ---- */
const KR='affinity-riesami-v1',STG=()=>window.AffinityStorage||window.localStorage;
const rdR=()=>{try{return JSON.parse(STG().getItem(KR)||'[]')}catch(e){return[]}};
const wrR=a=>{try{STG().setItem(KR,JSON.stringify(a.slice(-500)))}catch(e){}};
function uxToast(t){let e=document.getElementById('affToast');if(!e){e=document.createElement('div');e.id='affToast';e.style.cssText='position:fixed;left:50%;bottom:92px;transform:translateX(-50%);z-index:9999;background:#241d4a;color:#f4f0ff;border:1px solid #8a7cff;padding:10px 16px;border-radius:14px;max-width:86vw;text-align:center;font-size:14px;opacity:0;transition:opacity .25s;pointer-events:none';document.body.appendChild(e)}e.textContent=t;e.style.opacity=1;clearTimeout(uxToast.t);uxToast.t=setTimeout(()=>e.style.opacity=0,3200)}
function flags(){
  const box=document.getElementById('guesses');if(!box||typeof R==='undefined'||!R||!R.id)return;
  const p=byId[R.id];if(!p)return;const target=String(p[2]||'').toLowerCase();if(!target)return;const list=rdR();
  box.querySelectorAll('.guess').forEach(g=>{
    if(g.querySelector('.affFlag,.affFlagAsk'))return;
    const w=((g.firstElementChild&&g.firstElementChild.textContent)||'').trim().toLowerCase(),sp=g.querySelector('span'),sh=parseFloat(String((sp&&sp.textContent)||'').replace(',','.'))||0;
    if(!w||sh>=100)return;
    const done=list.some(x=>x.t===target&&x.w===w),b=document.createElement('button');b.type='button';b.className='affFlag';
    b.textContent=done?'⚑ in riesame':'⚑ Riesamina';if(done)b.disabled=true;
    b.onclick=()=>{
      g.style.flexWrap='wrap';const ask=document.createElement('div');ask.className='affFlagAsk';
      const q=document.createElement('div');q.textContent=R.end?'«'+w+'» e «'+target+'» sono vicine?':'«'+w+'» dovrebbe valere di più?';ask.append(q);
      const mk=(t,c)=>{const x=document.createElement('button');x.type='button';x.textContent=t;x.onclick=()=>{if(!c){ask.remove();g.append(b);return}send(c)};return x};
      const send=claim=>{
        const e={t:target,w,s:sh,claim,mode:(typeof mode!=='undefined'?mode:''),at:Date.now(),applied:false};
        const free=!['daily','competitive'].includes(e.mode);
        try{if(free&&window.AffinityNeuralNet&&AffinityNeuralNet.observe){for(let i=0,n=claim==='alta'?4:2;i<n;i++)AffinityNeuralNet.observe(target,w,1,1);e.applied=true}}catch(er){}
        wrR(rdR().filter(x=>!(x.t===target&&x.w===w)).concat([e]));
        try{window.AffinityNeuralHost&&AffinityNeuralHost.saveNet()}catch(er){}
        let ns=null;try{ns=score(p,w)}catch(er){}
        uxToast(e.applied&&ns>sh?'Mandata in riesame. Ora «'+w+'» vale '+Number(ns).toLocaleString('it-IT',{minimumFractionDigits:2,maximumFractionDigits:2})+'%':'Mandata in riesame');
        ask.remove();b.textContent='⚑ in riesame';b.disabled=true;g.append(b);
      };
      ask.append(mk('Molto vicine','alta'),mk('Un po’ di più','media'),mk('Annulla',null));b.remove();g.append(ask);
    };
    g.append(b);
  });
}
function afterRender(){
  try{
    apply();
    flags();
    let solved=false;try{solved=R&&R.end==='solved'}catch(e){}
    const old=document.getElementById('affAvanti');if(old)old.remove();
    if(R&&R.end&&mode==='classic'&&!classicStop()){
      const b=document.createElement('button');b.id='affAvanti';b.type='button';b.className='primary';
      b.textContent=R.end==='solved'?'Prossimo enigma ›':'Continua ›';
      b.onclick=()=>{try{cancelAuto()}catch(e){}next();window.scrollTo(0,0)};
      $('result').append(b);
      const sa=$('sessionauto');if(sa)sa.hidden=true;
    }
    if(R&&R.end){const k=R.id+':'+R.end;if(afterRender.seen!==k){afterRender.seen=k;try{if(window.AffinityCalibra&&!R.botPuzzle&&mode!=='daily'||window.AffinityCalibra&&mode==='daily')AffinityCalibra.round(byId[R.id],R.tries,R.end==='solved',R.h)}catch(e){}setTimeout(()=>{try{$('result').scrollIntoView({behavior:'smooth',block:'center'})}catch(e){}},150)}}else afterRender.seen=null;
  }catch(e){console.error('AFFINITY game-ux',e)}
}
try{const sc=document.createElement('script');sc.src='neural/affinity-calibra.js';sc.async=true;sc.onload=()=>{try{AffinityCalibra.loadMap()}catch(e){}};document.head.appendChild(sc)}catch(e){}
function hook(){
  if(typeof render!=='function'||render.__ux)return false;
  const o=render;render=function(){o();afterRender()};render.__ux=true;
  const o2=navigate;if(typeof o2==='function'&&!o2.__ux){navigate=function(){const r=o2.apply(this,arguments);setTimeout(afterRender,0);return r};navigate.__ux=true}
  afterRender();return true;
}

(function(){const st=document.createElement('style');st.textContent='.guess .affFlag{margin-left:10px;padding:3px 9px;font-size:12px;border-radius:10px;border:1px solid rgba(190,180,255,.4);background:transparent;color:#cfc8ff;cursor:pointer}.guess .affFlag:disabled{opacity:.55;cursor:default}.guess .affFlagAsk{width:100%;margin-top:8px;font-size:13px;color:#e8e4ff}.guess .affFlagAsk button{margin:6px 6px 0 0;padding:6px 12px;border-radius:12px;border:1px solid rgba(190,180,255,.5);background:rgba(120,100,255,.18);color:#f4f0ff;font-size:13px}';document.head.appendChild(st)})();
if(!hook()){let n=0;const t=setInterval(()=>{if(hook()||++n>200)clearInterval(t)},100)}
})();
