import test from "node:test";
import assert from "node:assert/strict";
import {crea} from "./ambiente.mjs";
import {orariQualificazioni} from "../eco/qualificazioni.js";
import {taraturaPrivata} from "../eco/affinita.js";

test("Le quattro fasce seguono l'orario italiano anche con l'ora legale", () => {
  for (const [giorno,sera] of [["2026-11-30",20],["2026-07-06",19]]) {
    const orari = orariQualificazioni(Date.parse(giorno+"T10:00:00Z"));
    assert.deepEqual(orari.map(e=>new Date(e.inizio).getUTCHours()),[sera,sera,sera-5,sera]);
  }
});

test("Il creatore paga anche per un torneo pubblico a ingresso libero",async()=>{
  const a=crea();
  const g=await a.giocatore("fondatore",{monete:1000,admin:true});
  await a.U.ctx.storage.put("cfg:eco",{scritture:true});
  await a.riservaTornei(8);
  const api=(via,corpo)=>a.chiama("/api/acc/"+via,{token:g.token,corpo});
  const p=(await api("torneo-preventivo",{formato:"punteggio",visibilita:"pubblico",capienza:8,ingressoLibero:true})).j;
  assert.equal(p.costo,200);
  assert.equal(p.quota,0);
  assert.deepEqual(p.premi,[]);
  const r=await api("torneo-crea",{preventivo:p.nonce});
  assert.equal(r.status,200,JSON.stringify(r.j));
  assert.equal(r.j.saldo.monete,800);
  const pr=(await api("torneo-preventivo-iscrizione",{id:r.j.torneo.id})).j;
  const entrata=await api("torneo-unisciti",{preventivo:pr.nonce});
  assert.equal(entrata.j.saldo.monete,800);
  assert.equal(entrata.j.torneo.montepremi,0);
});

test("Qualificazione: cambio fascia, addebito unico, replay di un invio e ingresso gratuito dopo la vittoria",async()=>{
  const a=crea(), st=a.U.ctx.storage;
  a.orologio.ora=Date.parse("2026-11-30T10:00:00Z");
  const g=await Promise.all(["alba","brina","cometa","dalia"].map(n=>a.giocatore(n,{monete:500})));
  await st.put("cfg:eco",{scritture:true});
  await a.riservaTornei(25);
  const api=(u,via,corpo)=>a.chiama("/api/acc/"+via,{token:u.token,corpo});
  const [prima,seconda]=orariQualificazioni(a.orologio.ora);
  const entra=(u,f,quota=100)=>api(u,"qualificazione-iscriviti",{fascia:f.fascia,quota});
  const r=await entra(g[0],prima);
  assert.equal(r.status,200,JSON.stringify(r.j));
  assert.equal(r.j.saldo.monete,400);
  const x=await entra(g[0],seconda);
  assert.equal(x.j.saldo.monete,400);
  const id=x.j.id;
  assert.equal((await st.get("tr:"+r.j.id)).iscritti.length,0);
  for(const u of g.slice(1)) assert.equal((await entra(u,seconda)).status,200);
  a.orologio.ora=Date.parse(seconda.inizio);
  await api(g[0],"torneo-stato",{id});
  const partita=await st.get("tr:"+id);
  await api(g[0],"torneo-mossa",{id,indice:0,azione:"apri"});
  a.orologio.ora+=5000;
  const b={id,indice:0,parola:partita.enigmi[0].parola,invio:"invio-test-0001"};
  const due=await Promise.all([api(g[0],"torneo-mossa",b),api(g[0],"torneo-mossa",b)]);
  assert.deepEqual(due.map(r=>r.j.giusta),[true,true]);
  assert.equal((await st.get("tr:"+id)).giocatori[g[0].id].enigmi[0].tentativi,1);
  a.orologio.ora=Date.parse(partita.fine)+1;
  await api(g[0],"torneo-stato",{id});
  assert.deepEqual(await st.get("ticket-weekend:"+g[0].id),[id]);
  assert.equal(await st.get("qualifica-gratis:"+g[0].id),true);
  assert.equal((await entra(g[0],orariQualificazioni(a.orologio.ora)[0],0)).status,409);
  a.orologio.ora+=7*86400000;
  const f=orariQualificazioni(a.orologio.ora)[0];
  const gratis=await entra(g[0],f,0);
  assert.equal(gratis.status,200,JSON.stringify(gratis.j));
  assert.equal(gratis.j.saldo.monete,400);
  assert.equal(await st.get("qualifica-gratis:"+g[0].id),undefined);
  await api(g[0],"torneo-esci",{id:gratis.j.id});
  assert.equal(await st.get("qualifica-gratis:"+g[0].id),true);
  assert.deepEqual(await st.get("ticket-weekend:"+g[0].id),[id]);
  const secondo = (await entra(g[0],f,0)).j.id;
  for (const u of g.slice(1)) assert.equal((await entra(u,f)).status,200);
  a.orologio.ora=Date.parse(f.inizio);
  await api(g[1],"torneo-stato",{id:secondo});
  const gara = await st.get("tr:"+secondo);
  await api(g[1],"torneo-mossa",{id:secondo,indice:0,azione:"apri"});
  a.orologio.ora+=5000;
  await api(g[1],"torneo-mossa",{id:secondo,indice:0,parola:gara.enigmi[0].parola});
  a.orologio.ora=Date.parse(gara.fine)+1;
  await api(g[0],"torneo-stato",{id:secondo});
  assert.deepEqual(await st.get("ticket-weekend:"+g[0].id),[id]);
  a.orologio.ora+=7*86400000;
  const terza = await entra(g[0],orariQualificazioni(a.orologio.ora)[0]);
  assert.equal(terza.j.saldo.monete,300);
});

test("La vecchia distribuzione non può abilitare la taratura riservata",()=>{
  assert.equal(taraturaPrivata({AFFINITY_TARATURA_PRIVATA:"30,30,25,10,5"}),null);
  assert.equal(taraturaPrivata({AFFINITY_TARATURA_PRIVATA:"1,2,3,4,5"}),null);
  assert.equal(taraturaPrivata({}),null);
});
