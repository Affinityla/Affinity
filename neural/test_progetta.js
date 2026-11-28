const P=require('./affinity-progetta.js'),AN=require('./affinity-neural.js'),fs=require('fs');
(async()=>{let f=0;const ok=(c,m)=>{console.log((c?'OK   ':'FAIL ')+m);if(!c)f++};
const C=P.codice(JSON.parse(fs.readFileSync(__dirname+'/affinity-codice.json')));
for(const [q,w] of [['come si ordina una lista','sort'],['algoritmo per numeri primi','prime'],['calcola il fattoriale','factorial'],['ricerca binaria','binary'],['rete neurale con gradiente','neur|grad|value|mlp'],['cammino minimo in un grafo','path|graph|dijk']]){const r=C.cerca(q,3);console.log(' ',q,'→',r.map(x=>x.n).join(', '));ok(r.some(x=>new RegExp(w,'i').test(x.n+x.t+x.d)),q)}
const net=await AN.load({dir:__dirname});const mem={};let s=1;const rng=()=>(s=(s*1664525+1013904223)>>>0)/4294967296;
const pg=P.progettista({net,storage:{getItem:k=>mem[k]||null,setItem:(k,v)=>{mem[k]=v}},rng});
const before=JSON.stringify(net.exportState().ids.length);const r=pg.riprogetta(6);console.log(' ',r.text);ok(r.tried===7,'prove');ok(JSON.stringify(net.exportState().ids.length)===before,'stato ripristinato dopo le prove');
process.exit(f?1:0)})()
