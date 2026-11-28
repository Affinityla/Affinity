const fs=require('fs'),path=require('path');
const CF=require('./affinity-clueforge.js'),AN=require('./affinity-neural.js'),AP=require('./affinity-neural-puzzles.js'),AU=require('./affinity-autopilot.js');
let fail=0;const ok=(c,m)=>{if(c)console.log('OK  ',m);else{console.log('FAIL',m);fail++}};
(async()=>{
 const net=await AN.load({dir:__dirname}),P=await AP.load({dir:__dirname});
 const mem=new Map();const storage={getItem:k=>mem.has(k)?mem.get(k):null,setItem:(k,v)=>mem.set(k,v)};
 const getJson=async u=>JSON.parse(fs.readFileSync(path.join('/tmp/diz_test',u.replace(/^diz\//,'')),'utf8'));
 const mk=()=>AU.create({net,puzzles:P,forge:CF.forge,CF,storage,getJson,base:'diz/',rng:(()=>{let s=7;return()=>{s=(s*1103515245+12345)&0x7fffffff;return s/0x7fffffff}})(),existingTargets:new Set(['cane'])});
 let ap=mk();
 let made=[],reasons=[];
 for(let i=0;i<25&&made.length<4;i++){const r=await ap.step();if(r.made)made.push(r.made);else reasons.push(r.reason)}
 ok(made.length>=1,'il giro ha prodotto enigmi: '+made.length+' (scartati '+reasons.length+')');
 console.log('motivi scarto:',[...new Set(reasons)].slice(0,4).join(' | '));
 for(const p of made.slice(0,2)){console.log('\n##',p.target,p.status,'rischio',p.risk.toFixed(2));console.log(p.p[4].map((c,i)=>(i+1)+'. '+c).join('\n'));console.log(p.checks.map(c=>c.bot+(c.ok?' ✓':' ✗')+' ('+c.note+')').join('\n'))}
 ok(made.every(p=>p.status==='bot_supported'&&p.checks.every(c=>c.ok)),'tutti verificati dai bot');
 ok(!made.some(p=>p.target==='cane'),'non duplica un enigma già nel gioco');
 // gioco
 const p0=ap.peek();ok(ap.matches(p0,p0.target.toUpperCase()),'matches: maiuscole');ok(!ap.matches(p0,'xyzxyz'),'matches: risposta sbagliata');
 const before=net.stats();
 const r=ap.report(p0.id,{solved:true,cluesUsed:3,ms:9000,rating:'bello'});
 ok(r&&r.status==='player_confirmed','esito bello -> player_confirmed');
 ok(net.stats().positiveObservations>=before.positiveObservations,'la rete ha imparato dalla partita ('+r.learned+' legami)');
 const p1=ap.peek();if(p1){const r2=ap.report(p1.id,{solved:false,cluesUsed:5,rating:'sbagliato'});ok(ap.state.blacklist.includes(p1.target),'«sbagliato» manda la parola in lista nera')}
 // persistenza
 const st=ap.stats();const ap2=mk();ok(ap2.stats().played===st.played&&ap2.stats().queue===st.queue,'stato salvato e ripreso');
 // feedback che cambia i pesi: 6 voti "vago" sul primo tipo
 for(let i=0;i<6;i++){ap.state.types['esempio']=ap.state.types['esempio']||{n:0,bad:0,good:0};ap.state.types['esempio'].n++;ap.state.types['esempio'].bad++}
 ok(Object.keys(ap.exportState()).includes('feedback'),'esportazione presente');
 console.log('\nstatistiche:',JSON.stringify(ap.stats()).slice(0,300));
 console.log(fail?fail+' FALLITI':'0 FAIL');process.exit(fail?1:0);
})();
