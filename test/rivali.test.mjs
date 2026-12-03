import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {crea} from './ambiente.mjs';
import {enigmi,percorsi} from '../eco/percorsi.js';

const api=(a,u,rotta,corpo)=>a.chiama('/api/acc/'+rotta,{token:u.token,corpo});
async function attendi(st,codice) {
  const d=await st.get('dl:'+codice);
  d.t-=6500;
  await st.put('dl:'+codice,d);
}
function assets(a) {
  a.env.ASSETS={fetch:async r=>new Response(await readFile(new URL('..'+new URL(r.url).pathname,import.meta.url)))};
}

test('la coda preferisce gli umani, rispetta annullamento e separazione della Classificata',async()=>{
  const a=crea(), st=a.U.ctx.storage, uno=await a.giocatore('CieloUno'), due=await a.giocatore('CieloDue');
  const cerca=async (u,rotta='duello-classica-cerca')=>(await api(a,u,rotta,{})).j.duello;
  const stato=async (codice)=>(await api(a,uno,'duello-stato',{codice})).j.duello;
  const d=await cerca(uno);
  assert.equal((await stato(d.codice)).avversario,null);
  await attendi(st,d.codice);
  assert.equal((await cerca(due)).codice,d.codice);
  assert.equal((await stato(d.codice)).avversario.nick,due.nick.toLowerCase());
  const c=await cerca(uno);
  await api(a,uno,'duello-annulla',{codice:c.codice});
  await attendi(st,c.codice);
  assert.equal((await stato(c.codice)).avversario,null);
  const r=await cerca(uno,'duello-cerca');
  await attendi(st,r.codice);
  assert.equal((await stato(r.codice)).avversario,null);
});

test('dieci soluzioni classiche verificate contro i rivali aprono la Classificata una sola volta',async()=>{
  const a=crea(), st=a.U.ctx.storage, u=await a.giocatore('Astrale');
  await st.put('percorso:'+u.id,{solo:percorsi.solo,vittorie:0});
  await st.put('cfg:eco',{scritture:true});
  assert.equal((await api(a,u,'duello-cerca',{})).status,403);
  let precedente;
  for (let i=0;i<10;i++) {
    const id=percorsi.classica[i];
    const {codice}= (await api(a,u,'duello-classica-cerca',{enigma:id})).j.duello;
    await attendi(st,codice);
    const d=(await api(a,u,'duello-stato',{codice})).j.duello;
    assert.equal(d.avversario.simulato,true);
    assert.notEqual(d.avversario.rivale,precedente);
    precedente=d.avversario.rivale;
    assert.equal(d.passiRivale,undefined);
    assert.equal((await api(a,u,'duello-mossa',{codice,risolta:true,parola:'erratissima'})).j.duello.vincitore,'');
    const m={codice,risolta:true,parola:enigmi.get(id).parola,tentativi:2};
    for (const r of await Promise.all([api(a,u,'duello-mossa',m),api(a,u,'duello-mossa',m)])) {
      assert.equal(r.j.duello.vincitore,u.nick.toLowerCase());
    }
    assert.equal((await api(a,u,'percorso')).j.vittorie,i+1);
  }
  assert.equal((await api(a,u,'duello-cerca',{})).status,200);
  assert.equal(await st.get('de:'+u.id),undefined);
  const movimenti=await st.list({prefix:'mv:'+u.id+':'});
  assert.equal([...movimenti.values()].filter(m=>m.tipo==='classica').length,10);
  assert.equal((await st.list({prefix:'mv:bot:'})).size,0);
});

test('la taratura richiede il ruolo admin, isola i profili e respinge un salvataggio obsoleto',async()=>{
  const a=crea(), u=await a.giocatore('Viola'), admin=await a.giocatore('Curatore',{admin:true});
  const priv='rivali-calibra';
  assert.equal((await api(a,u,priv)).status,403);
  const originali=(await api(a,admin,priv)).j.rivali;
  const prof=originali[0];
  const richiesta={...prof,ritmo:23,precisione:17,pazienza:5,curiosita:80,revisione:0};
  assert.equal((await api(a,u,priv,richiesta)).status,403);
  const salvati=(await api(a,admin,priv,richiesta)).j.rivali;
  assert.equal(salvati[0].ritmo,23);
  assert.equal(salvati[0].revisione,1);
  assert.deepEqual(salvati.slice(1),originali.slice(1));
  assert.equal((await api(a,admin,priv,richiesta)).status,409);
  assert.ok((await api(a,admin,priv,{...richiesta,ritmo:-2,revisione:1})).status>=400);
  const pubblico=(await api(a,u,'rivali-circuito')).j.rivali;
  assert.equal(pubblico.length,6);
  assert.equal(pubblico[0].ritmo,undefined);
});

test('il circuito registra mosse effettive e punti una volta per fascia, senza esporre le soluzioni',async()=>{
  const a=crea(), u=await a.giocatore('Fenice');
  assets(a);
  const ora=Date.now();
  await Promise.all([a.U.incontroRivali(ora),a.U.incontroRivali(ora)]);
  const d=(await api(a,u,'rivali-circuito')).j;
  assert.equal(d.recenti.length,1);
  const [m]=d.recenti;
  assert.equal(m.parola,undefined);
  assert.equal(m.mosseA,undefined);
  assert.ok(m.tentativiA+m.tentativiB>0);
  assert.equal(d.rivali.reduce((s,p)=>s+p.partite,0),2);
  assert.equal(d.rivali.reduce((s,p)=>s+p.punti,0),m.vincitore?3:2);
  assert.equal((await a.U.ctx.storage.list({prefix:'de:'})).size,0);
});

test('durante una sfida il rivale gioca le mosse scadute e una resa non sblocca progressione',async()=>{
  const a=crea(), st=a.U.ctx.storage, u=await a.giocatore('Lunare');
  assets(a);
  await st.put('percorso:'+u.id,{solo:percorsi.solo,vittorie:0});
  const {codice}=(await api(a,u,'duello-classica-cerca',{})).j.duello;
  await attendi(st,codice);
  await api(a,u,'duello-stato',{codice});
  const d=await st.get('dl:'+codice);
  d.via-=1000*d.passiRivale[0].secondi+100;
  await st.put('dl:'+codice,d);
  const vista=(await api(a,u,'duello-stato',{codice})).j.duello;
  assert.equal(vista.avversario.tent,1);
  assert.equal(vista.avversario.ultima,d.passiRivale[0].parola);
  const m=(await api(a,u,'duello-mossa',{codice,arreso:true})).j.duello;
  assert.equal(m.vincitore,vista.avversario.nick);
  assert.equal((await api(a,u,'percorso')).j.vittorie,0);
});
