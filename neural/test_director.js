const fs=require('fs'),path=require('path');
const CF=require('./affinity-clueforge.js'),AN=require('./affinity-neural.js'),AP=require('./affinity-neural-puzzles.js'),AU=require('./affinity-autopilot.js'),DI=require('./affinity-director.js'),TE=require('./affinity-teach.js'),M=require('./affinity-math.js');
let fail=0;const ok=(c,m)=>{if(c)console.log('OK  ',m);else{console.log('FAIL',m);fail++}};
(async()=>{
 const net=await AN.load({dir:__dirname}),P=await AP.load({dir:__dirname});
 const mem=new Map();const storage={getItem:k=>mem.has(k)?mem.get(k):null,setItem:(k,v)=>mem.set(k,v)};
 const teach=TE.create({net,storage});teach.loadBase&&0;
 const base=JSON.parse(fs.readFileSync('/home/claude/out/base/affinity-base-teach.json','utf8'));await teach.loadBase('data:'+0).catch(()=>{});
 const getJson=async u=>JSON.parse(fs.readFileSync(path.join('/home/claude/out/diz',u.replace(/^diz\//,'')),'utf8'));
 const ap=AU.create({net,puzzles:P,forge:CF.forge,CF,storage,getJson,base:'diz/',rng:(()=>{let s=11;return()=>{s=(s*1103515245+12345)&0x7fffffff;return s/0x7fffffff}})(),existingTargets:new Set(['cane']),examples:w=>teach.examples(w)});
 const d=DI.create({ap,net,teach,math:M,CF,storage});
 let made=0;for(let i=0;i<8;i++){const r=await d.cycle();if(r.made)made++}
 ok(made>=3,'il direttore ha prodotto enigmi in 8 cicli: '+made);
 const th=d.thoughts();ok(th.some(t=>t.kind==='piano')&&th.some(t=>t.kind==='scelta'),'pensieri registrati (piano + scelta)');
 console.log(th.slice(-6).map(t=>'['+t.kind+'] '+t.text).join('\n'));
 ok(ap.state.queue.every(p=>p.arm&&p.checks.every(c=>c.ok)),'ogni enigma in coda è verificato e porta la strategia');
 // feedback sposta le strategie
 const p=ap.peek(),a0=JSON.stringify(d.arms());d.report(p.id,{solved:true,cluesUsed:2,rating:'bello'});ok(JSON.stringify(d.arms())!==a0,'un giudizio cambia i punteggi delle strategie');
 for(let i=0;i<8;i++){const q=ap.peek();if(!q)break;d.report(q.id,{solved:false,cluesUsed:5,rating:'vago'})}
 await d.cycle();ok(d.thoughts().some(t=>t.kind==='diagnosi'),'diagnosi dopo molti «vago»: soglia '+ap.getMaxRisk());
 // domande
 for(const q of ['quanto fa tre per sette','radice quadrata di 144','cosa significa vulcano','che legame c\'è tra mare e sale','parole vicine a castello','dimmi qualcosa su roma','francia e parigi','xqzzy']){const r=await d.ask(q);console.log('\n> '+q+'\n'+r.text+'\n  ('+r.kind+'; '+r.why.join(' | ')+')');}
 ok((await d.ask('quanto fa tre per sette')).text.includes('21'),'ask: matematica');
 ok((await d.ask('che legame c\'è tra francia e parigi')).kind==='legame','ask: legame');
 ok((await d.ask('xqzzy')).kind==='ignoto','ask: ignoto onesto');
 // persistenza
 const d2=DI.create({ap,net,teach,math:M,storage});ok(d2.state.cycles===d.state.cycles,'stato del direttore salvato e ripreso');
 console.log(fail?fail+' FALLITI':'0 FAIL');process.exit(fail?1:0)})();
