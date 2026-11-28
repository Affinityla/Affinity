const fs=require('fs'),assert=require('assert');
const CF=require('./affinity-clueforge.js'),AN=require('./affinity-neural.js'),AP=require('./affinity-neural-puzzles.js');
let fail=0;const ok=(c,m)=>{if(c)console.log('OK  ',m);else{console.log('FAIL',m);fail++}};
(async()=>{
 const net=await AN.load({dir:__dirname}),P=await AP.load({dir:__dirname});
 // --- unit
 ok(CF.leaks('La forchetta è sul tavolo','forchetta'),'leaks: stesso termine');
 ok(CF.leaks('Le forchette sono pulite','forchetta'),'leaks: plurale');
 ok(!CF.leaks('Si usa a tavola','forchetta'),'leaks: nessuna perdita');
 ok(CF.leaks('animale della superclasse dei pesci','pesce'),'leaks: radice di 4 lettere (pesce/pesci)');
 ok(CF.leaks('il cane abbaia','cane')&&!CF.leaks('il canestro è pieno','cane'),'leaks: parola corta solo esatta');
 ok(CF.mask("mangiare con la forchetta","forchetta")==="mangiare con la ____",'mask esempio');
 ok(CF.tidy("l' azzurro dello sfondo ( approfondimento)")==="l'azzurro dello sfondo",'tidy apostrofi e parentesi');
 const sp=CF.splitGloss('posata dotata di rebbi per prendere il cibo');
 ok(sp&&sp.head==='posata'&&/^dotata di rebbi/.test(sp.rest),'splitGloss testa/differenza');
 // --- fixture di test (inventata solo per verificare la logica, NON dati reali)
 const fx=[
  {w:'forchetta',p:'noun',s:[{g:['posata dotata di rebbi per prendere il cibo'],e:['mangiare la pasta con la forchetta','la forchetta si usa insieme al coltello e al cucchiaio','ho infilzato un pezzo di carne con la forchetta']}],hypernyms:['posata'],facts:[{t:'Si usa a tavola insieme al coltello e al cucchiaio.',r:3.5},{t:'Ha da due a quattro punte sottili.',r:4}],synonyms:['forchettone'],c:['Sostantivi in italiano']},
  {w:'solo',p:'noun',s:[{g:['figurato: un singolo'],t:['figuratively']}]},
  {w:'azzurro',p:'noun',s:[{g:['colore tra il celeste e il turchino'],e:["c'era un cielo azzurro"],o:['color']}],hypernyms:['colore']},
 ];
 let r=CF.forge('forchetta',fx,{net,puzzles:P});
 ok(r.ok,'forge forchetta ok');
 if(r.ok){console.log(r.clues.map((c,i)=>(i+1)+'. '+c).join('\n'));
  ok(r.clues.length===5,'5 indizi');
  ok(r.clues.every(c=>!CF.leaks(c,'forchetta')),'nessun indizio rivela la parola');
  ok(new Set(r.used.map(u=>u.type)).size>=3,'almeno 3 tipi diversi');
  const rv=r.used.map(u=>u.reveal);ok(rv.every((x,i)=>i===0||x>=rv[i-1]),'ordine di rivelazione crescente: '+rv.join(','));
  ok(r.status==='unverified','stato unverified');}
 r=CF.forge('solo',fx,{net,puzzles:P});ok(!r.ok,'voce con soli sensi figurati scartata');
 r=CF.forge('azzurro',fx,{net,puzzles:P});ok(!r.ok||r.clues.length===5,'materiale scarso: scartato o completato dalla rete');
 // --- dati reali (campione) se presente
 const f='/mnt/user-data/uploads/78338bad-dizionario_campione.jsonl';
 if(fs.existsSync(f)){
  const E=fs.readFileSync(f,'utf8').split('\n').filter(Boolean).map(JSON.parse);
  const by=new Map();for(const e of E){const k=e.w.toLowerCase();(by.get(k)||by.set(k,[]).get(k)).push(e)}
  let good=0,tot=0;const ex=[];
  let nn=0;for(const [w,es] of by){if(++nn>60)break;const o=CF.forge(w,es,{net,puzzles:P});tot++;if(o.ok){good++;if(ex.length<3)ex.push(o)}}
  console.log('\nCampione reale: voci utilizzabili',good,'su',tot);
  for(const o of ex){console.log('\n##',o.target,'rischio',o.risk.toFixed(2));console.log(o.clues.map((c,i)=>(i+1)+'. '+c).join('\n'))}
 }
 console.log(fail?('\n'+fail+' FALLITI'):'\n0 FAIL');process.exit(fail?1:0);
})();
