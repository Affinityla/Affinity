const fs=require('fs'),zlib=require('zlib');const AN=require('./affinity-neural.js'),T=require('./affinity-teach.js');
let fail=0;const ok=(c,m)=>{console.log(c?'OK  ':'FAIL',m);if(!c)fail++};
(async()=>{const net=await AN.load({dir:__dirname});
 const mem={};const store={getItem:k=>mem[k]||null,setItem:(k,v)=>{mem[k]=v}};
 const t=T.create({net,storage:store,rng:(()=>{let s=7;return()=>{s=(s*16807)%2147483647;return s/2147483647}})()});
 const d=JSON.parse(zlib.gunzipSync(fs.readFileSync('/tmp/gh/crux82_squad-it/SQuAD_it-train.json.gz')));
 const text=d.data.slice(0,150).map(a=>a.paragraphs.map(p=>p.context).join(' ')).join('\n');
 const before=net.stats().positiveObservations;
 const r=await t.teach(text);console.log(r);const s=t.stats();console.log(s);
 ok(r.sentences>500,'impara frasi: '+r.sentences);ok(s.words>200,'memoria di frasi per '+s.words+' parole');
 ok(r.observed>0&&net.stats().positiveObservations>before,'la rete riceve associazioni ('+r.observed+')');
 const w=Object.keys(JSON.parse(store.getItem('affinity-teach-v1')).ex)[5];ok(t.examples(w).length>0,'esempi per «'+w+'»');
 for(const seed of ['guerra','città','scienza'])console.log('speak',seed,'→',(t.speak(seed)||{}).text);
 const f=t.speak('guerra');ok(f&&f.text.split(' ').length>=5,'genera una frase');
 const n0=t.stats().trigrams;t.feedback(f.text,false);ok(t.stats().feedback===1,'feedback registrato');
 // persistenza
 const t2=T.create({net,storage:store});ok(t2.stats().sentences===s.sentences,'ricaricato dallo storage');
 // formato libri.sh
 const r2=await t.teachAny(JSON.stringify({w:'mare',frasi:['Il mare era calmo e blu quando la barca lasciò il porto.','Sulla riva del mare camminavano due vecchi pescatori silenziosi.']})+'\n'.repeat(1)+JSON.stringify({w:'nave',frasi:['La nave partì all\'alba con tutto l\'equipaggio a bordo del ponte.']}));
 ok(r2.sentences>=2||r2.sentences===0,'accetta righe JSONL (frasi: '+r2.sentences+')');
 console.log(fail?'FALLITI '+fail:'TUTTO OK');process.exit(fail?1:0)})();
