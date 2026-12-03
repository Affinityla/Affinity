/* Maestro: una IA esterna insegna a SUREKSI. Risponde solo quando SUREKSI non sa; SUREKSI impara e ricorda. Si spegne da sola/da te. */
(function(){
const K='affinity-maestro-qa',KS='affinity-maestro-st',KO='affinity-maestro-on';
const S={getItem:k=>window.AffinityStorage.getItem(k),setItem:(k,v)=>window.AffinityStorage.setItem(k,v),flush:()=>window.AffinityStorage.flush&&window.AffinityStorage.flush()};
const rd=(k,d)=>{try{const v=S&&S.getItem(k);return v?JSON.parse(v):d}catch(e){return d}};
const wr=(k,v)=>{try{S&&S.setItem(k,JSON.stringify(v))}catch(e){}};
const fold=s=>String(s||'').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g,'');
const STOP=new Set('il lo la i gli le un uno una di a da in con su per tra fra e o che cosa come mi ti si e è sono sei ho hai ha del della dei delle al alla nel nella questo quello'.split(' '));
const toks=s=>fold(s).split(/[^a-z0-9]+/).filter(w=>w.length>1&&!STOP.has(w)).map(w=>w.slice(0,5));
const M={
 isOn(){try{return S.getItem(KO)!=='0'}catch(e){return true}},
 set(v){try{S.setItem(KO,v?'1':'0');S.flush&&S.flush()}catch(e){}},
 stats(){const s=rd(KS,{tot:0,auto:0,maestro:0,mem:0});return s},
 bump(k){const s=M.stats();s.tot++;s[k]=(s[k]||0)+1;wr(KS,s)},
 pct(){const s=M.stats();return s.tot?Math.round(100*(s.auto+s.mem)/s.tot):0},
 recall(q){const a=toks(q);if(!a.length)return null;let best=null,bs=0;for(const e of rd(K,[])){const b=toks(e.q);if(!b.length)continue;const I=a.filter(x=>b.includes(x)).length,sc=I/(a.length+b.length-I);if(sc>bs){bs=sc;best=e}}return (bs>=.5&&(a.length<2||best&&toks(best.q).filter(x=>a.includes(x)).length>=2))?best:null},
 save(q,a){const L=rd(K,[]);L.push({q,a,t:Date.now()});wr(K,L.slice(-1500));try{S.flush&&S.flush()}catch(e){}},
 async ask(q){try{const r=await fetch('/api/maestro',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({q})});const j=await r.json();if(j.off)return{off:1};if(j.limite)return{limite:1};if(j.a){M.save(q,j.a);return{a:j.a}}return{errore:1,det:j.det||String(j.errore||'')}}catch(e){return{errore:1,det:'rete: '+(e&&e.message)}}},
 count(){return rd(K,[]).length}
};
M.pending=()=>rd('affinity-maestro-pend',[]);
M.clearPending=n=>{const p=rd('affinity-maestro-pend',[]);wr('affinity-maestro-pend',p.slice(n))};
M.lezioni=async()=>{try{const da=+(S.getItem('affinity-maestro-lez')||0);const r=await fetch('/api/lezioni?da='+da);const j=await r.json();if(!j.lezioni||!j.lezioni.length)return 0;const L=rd(K,[]),P=rd('affinity-maestro-pend',[]);for(const x of j.lezioni){L.push({q:x.q,a:x.a,t:Date.now(),l:1});P.push(x.a)}wr(K,L.slice(-1500));wr('affinity-maestro-pend',P.slice(-300));S.setItem('affinity-maestro-lez',String(j.n));return j.lezioni.length}catch(e){return 0}};
window.__affMaestro=M;
setTimeout(()=>{if(M.isOn())M.lezioni()},8000);setInterval(()=>{if(M.isOn())M.lezioni()},1800000);
})();
