// Uso: node test_puzzles.js [studies.json adapt.json]  (senza argomenti esegue solo i controlli di base)
const fs=require('fs'),AP=require('./affinity-neural-puzzles.js');
(async()=>{
 const ap=await AP.load({dir:__dirname}); const ok=(c,m)=>{console.log((c?'OK   ':'FAIL ')+m);if(!c)process.exitCode=1};
 const good=['Sono una fonte luminosa di cera e stoppino.','Una piccola fibra alimenta la mia fiamma.','Posso accompagnare un rito o un compleanno.','Il calore trasforma parte del mio corpo in liquido.','La mia vita si accorcia mentre svolgo il mio compito.'];
 const a=ap.assess('candela',good); console.log('candela',JSON.stringify({risk:a.risk,verdict:a.verdict,ranks:a.ranks,rivals:a.rivals.map(r=>r.word)}));
 ok(a.ranks.length===5&&a.risk>=0&&a.risk<=1,'assess(): rischio e ranghi per ogni indizio');
 const bad=['Mi usano spesso.','Posso essere grande o piccolo.','Mi puoi trovare in molti posti.','Alcune persone mi amano.','Sono molto comune.'];
 const b=ap.assess('candela',bad); console.log('indizi vaghi',b.risk,b.verdict,b.rank); ok(b.risk>a.risk,'indizi vaghi → rischio maggiore');
 const pool=[...good,...bad,'Mi accendi con un fiammifero.','Brucio lentamente e sciolgo la mia cera.','Illumino una torta di compleanno.'];
 const r=ap.refine('candela',pool); console.log('refine →',r.clues,'risk',r.risk); ok(r.clues&&r.clues.length===5&&r.risk<=a.risk+0.05,'refine sceglie 5 indizi senza peggiorare il rischio');
const vague=['Sono molto comune.','Posso essere grande o piccolo.','Mi usano spesso.','Mi puoi trovare in molti posti.','Alcune persone mi amano.'];
 ok(!r.clues.some(c=>vague.includes(c)),'refine scarta gli indizi vaghi');
 if(process.argv[3]){
  const S=JSON.parse(fs.readFileSync(process.argv[2])),A=JSON.parse(fs.readFileSync(process.argv[3])); const latest={}; S.forEach(s=>latest[s.id]=s);
  const rows=[]; for(const id in latest){ if(!A[id])continue; const rs=A[id].map(c=>ap.assess(latest[id].target,c)).filter(x=>!x.error); if(rs.length===A[id].length) rows.push([latest[id].wins<=2, rs.reduce((s,x)=>s+x.risk,0)/rs.length]); }
  const pos=rows.filter(r=>r[0]).map(r=>r[1]),neg=rows.filter(r=>!r[0]).map(r=>r[1]); let w=0; for(const p of pos)for(const n of neg) w+=(p>n)+.5*(p===n);
  const auc=w/(pos.length*neg.length);
  let better=0,tot=0,sumB=0,sumA=0; for(const id in latest){ if(!A[id]||A[id].length<3)continue; const base=A[id].map(c=>ap.assess(latest[id].target,c)); if(base.some(x=>x.error))continue; const rf=ap.refine(latest[id].target,[].concat(...A[id])); if(rf.error)continue; const m=base.reduce((s,x)=>s+x.risk,0)/base.length; tot++; sumB+=m; sumA+=rf.risk; if(rf.risk<=m)better++; }
  console.log('refine su',tot,'enigmi reali: rischio medio stimato',(sumB/tot).toFixed(3),'→',(sumA/tot).toFixed(3),'| non peggiora in',better,'casi'); console.log('AUC in JS su',rows.length,'enigmi reali:',auc.toFixed(3),'(fallimenti:',pos.length+')'); ok(auc>0.8,'AUC JS > 0,80 sui risultati reali dei bot');
 }
})().catch(e=>{console.error(e);process.exit(1)});
