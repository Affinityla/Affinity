// Uso: node test_neural.js   (usa affinity-neural-words.json)
const fs=require('fs'),path=require('path'),assert=require('assert');
const AN=require('./affinity-neural.js');
const words=JSON.parse(fs.readFileSync(process.argv[2]||path.join(__dirname,'affinity-neural-words.json'),'utf8'));
(async()=>{
  const net=await AN.load({dir:__dirname,words});
  const ok=(c,m)=>{console.log((c?'OK   ':'FAIL ')+m); if(!c) process.exitCode=1;};
  // 1. allineamento con il file
  const emb=fs.readFileSync(path.join(__dirname,'affinity-neural-emb.bin')); const g=words.indexOf('gatto');
  ok(JSON.stringify([...new Int8Array(emb.buffer,emb.byteOffset+g*64,8)])==='[4,5,1,-53,-45,60,34,16]','allineamento vocabolario/embedding (gatto)');
  // 2. vicini
  let t=Date.now(); const nb=net.neighbors('gatto',8); const ms=Date.now()-t;
  console.log('gatto ->',nb.map(x=>x.word+(x.known?'*':'')).join(', '),'('+ms+' ms)');
  ok(nb.some(x=>['micio','gattino','felino'].includes(x.word)),'vicini di "gatto" sensati');
  ok(net.neighbors('gatti',3)[0].word!=='gatti','la forma flessa "gatti" viene ricondotta a "gatto"');
  console.log('medico ->',net.neighbors('medico',6).map(x=>x.word).join(', '));
  console.log('roma ->',net.neighbors('roma',6).map(x=>x.word).join(', '));
  // 3. proposte
  const pr=net.propose('gatto',5,{minScore:0.5});
  ok(pr.length>0&&pr.every(p=>p.status==='unverified'&&p.source==='neural_embedding'),'propose(): solo archi non verificati ('+pr.length+')');
  console.log('proposte gatto:',pr.map(p=>p.b+' '+p.score).join(', '));
  // 4. apprendimento online
  const others=[];for(let i=0;i<300;i++){const a=500+((i*7919)%60000),b=500+((i*104729)%60000);others.push([words[a],words[b]]);}
  const snap=()=>others.map(([a,b])=>net.sim(a,b));
  const before=snap(), nbBefore=net.neighbors('tavolo',5).map(x=>x.word).join();
  const s0=net.sim('gatto','tastiera'); for(let i=0;i<12;i++) net.observe('gatto','tastiera',1,1);
  const s1=net.sim('gatto','tastiera'); console.log('gatto~tastiera',s0.toFixed(3),'->',s1.toFixed(3));
  ok(s1>s0+0.15,'dopo 12 conferme l\'affinità sale');
  const after=snap(); const drift=before.reduce((s,v,i)=>s+Math.abs(v-after[i]),0)/before.length;
  console.log('deriva media su 300 coppie non coinvolte:',drift.toFixed(4)); ok(drift<0.01,'poca deriva sul resto del grafo');
  ok(net.neighbors('tavolo',5).map(x=>x.word).join()===nbBefore,'vicini di una parola non coinvolta invariati');
  const sn0=net.sim('gatto','micio'); for(let i=0;i<10;i++) net.observe('gatto','micio',0,1); const sn1=net.sim('gatto','micio');
  console.log('gatto~micio dopo 10 rifiuti',sn0.toFixed(3),'->',sn1.toFixed(3)); ok(sn1<sn0,'un rifiuto ripetuto riduce l\'affinità');
  ok(net.neighbors('gatto',20).map(x=>x.word).includes('tastiera')||s1>0.3,'il nodo ha imparato il nuovo legame');
  // 5. persistenza
  const st=net.exportState(); const json=JSON.stringify(st); console.log('stato salvato:',(json.length/1024).toFixed(1),'KB per',st.ids.length,'nodi');
  const net2=await AN.load({dir:__dirname,words}); net2.importState(JSON.parse(json));
  ok(Math.abs(net2.sim('gatto','tastiera')-net.sim('gatto','tastiera'))<0.02,'ripristino dello stato salvato');
  let bad=false; try{net2.importState({v:9,ids:[]});}catch(e){bad=true;} ok(bad,'stato non valido rifiutato');
  console.log(net.stats());
})().catch(e=>{console.error(e);process.exit(1)});
