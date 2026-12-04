import test from 'node:test';
import assert from 'node:assert/strict';
import {crea} from './ambiente.mjs';
const fb='/api/fb/eventi';
const key='k=segreto-di-prova';

test('La coda Allusive contiene solo eventi del gioco; Surrexi riceve solo un cursore senza dati', async () => {
  const a=crea();
  await a.R.evento({tipo:'indizio_corretto', prima:'prima privata', dopo:'dopo privato', motivo:'nota'});
  await a.R.evento({tipo:'correzione',domanda:'ciao',risposta:'ciao'});
  await a.R.evento({tipo:'caso_corretto',caso:'caso-1',dopo:{titolo:'Caso nuovo'}});
  await a.R.evento({tipo:'caso_sbagliato',caso:'caso-2',motivo:'manca un indizio'});
  const g=(await a.chiama(fb+'?'+key)).j;
  assert.equal(g.n,4);
  assert.deepEqual(g.eventi.map(x=>x.tipo),['feedback_riservato_allusive','correzione','feedback_riservato_allusive','feedback_riservato_allusive']);
  assert.ok(!JSON.stringify(g).includes('prima privata'));
  const q=(await a.chiama(fb+'?'+key+'&destinazione=allusive')).j;
  assert.equal(q.n,4);
  assert.deepEqual(q.eventi.map(x=>x.tipo),['indizio_corretto','caso_corretto','caso_sbagliato']);
  assert.ok(q.eventi.every(x=>x.destinazione==='allusive' && x.id>0 && x.prontoAddestramento===false));
  const tail=(await a.chiama(fb+'?'+key+'&destinazione=allusive&da=3')).j;
  assert.deepEqual(tail.eventi.map(x=>x.id),[4]);
});

test('Il lettore non autorizzato non può accedere alla coda', async () => {
  const a=crea();
  assert.equal((await a.chiama(fb+'?destinazione=allusive')).status,403);
});

test('Il writer generico non può fabbricare approvazioni Allusive', async () => {
  const a=crea();
  const st=a.R.ctx.storage, put=st.put.bind(st);
  st.put=async (k,v) => typeof k==='object' ? Promise.all(Object.entries(k).map(([key,val])=>put(key,val))) : put(k,v);
  await a.R.fetch(new Request('https://x'+fb,{method:'POST',body:JSON.stringify([{tipo:'indizio_corretto',prima:'non fidato'},{tipo:'chat',domanda:'normale'}])}));
  const q=(await a.chiama(fb+'?'+key+'&destinazione=allusive')).j;
  assert.deepEqual(q.eventi,[]);
  assert.equal(q.n,1);
});

test('Neanche un vecchio riferimento approvato porta Allusive al trainer generale',async()=>{
  const a=crea();
  await a.R.evento({tipo:'indizio_corretto',domanda:'privata',risposta:'privata'});
  await a.R.evento({tipo:'correzione',domanda:'generale',risposta:'generale'});
  const s=a.R.ctx.storage;
  await s.put('ap:000000001',1);await s.put('ap:000000002',2);
  const r=await a.R.fetch(new Request('https://x/api/aehtra/feedback-approvati'));
  const j=await r.json();assert.equal(j.n,2);assert.deepEqual(j.eventi.map(x=>x.id),[2]);
});
