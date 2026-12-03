import test from "node:test";
import assert from "node:assert/strict";
import {crea} from "./ambiente.mjs";
import {nuovaSerie, regolaSerie, chiudiManche, riservaSerie} from "../eco/serie_torneo.js";

test("Regole ordinarie e mondiali, inclusi i tre criteri in una finale 5–5", () => {
  assert.deepEqual([4,2,1].map(n=>regolaSerie(false,n).limite),[3,5,5]);
  assert.deepEqual([4,2,1].map(n=>regolaSerie(true,n).limite),[5,7,10]);
  assert.equal(riservaSerie(8,true),44);
  for (const [k,differenza,motivo] of [["indizi",1,"meno indizi totali"],["tentativi",1,"meno tentativi totali"],["msFine",1,"meno tempo totale"]]) {
    const serie = nuovaSerie(true,1);
    let r;
    for (let i=0;i<10;i++) {
      const x = {indizi:2,tentativi:3,msFine:12000};
      const y = {...x};
      if (!i) y[k] += differenza;
      r = chiudiManche({a:"a",b:"b",g:{a:x,b:y}, enigma:i, vincitore:i%2?"b":"a",serie},1000,120,"b");
      if (i===4) assert.equal(r.ripresa,181000);
    }
    assert.deepEqual(r,{vincitore:"a",motivo});
  }
});

test("Mondiale reale: pass, uscita, rientro, pausa vincolante, finale 5–5 e podio",async()=>{
  const a=crea(), st=a.U.ctx.storage, utenti=[];
  for (const nick of ["polare","orione","arturo","deneb"]) utenti.push(await a.giocatore(nick));
  const api=(u,via,corpo)=>a.chiama("/api/acc/"+via,{token:u.token,corpo});
  const m=(await api(utenti[0],"tornei")).j.circuito_annuale.mondiale;
  const id=m.id, entra=u=>api(u,"finale-iscriviti",{id});
  assert.equal((await entra(utenti[0])).status,409);
  await a.riservaTornei(45);
  for (const u of utenti) {
    await st.put("podio-circuito:"+u.id,{mondiali:["finaleOrigine"]});
    assert.equal((await entra(u)).status,200);
  }
  await api(utenti[0],"torneo-esci",{id});
  assert.equal((await api(utenti[0],"collezione-mondiale")).j.biglietti[0].usatoPer,null);
  await Promise.all([entra(utenti[0]),entra(utenti[0])]);
  assert.equal((await api(utenti[0],"collezione-mondiale")).j.biglietti[0].usatoPer,id);
  const partita=()=>st.get("tr:"+id);
  assert.equal((await partita()).iscritti.length,4);
  a.orologio.ora=Date.parse(m.inizio);
  await api(utenti[0],"torneo-stato",{id});
  const u=id=>utenti.find(p=>p.id===id);
  const mossa=(giocatore,s,azione,parola)=>api(u(giocatore),"torneo-mossa",{id,mano:s.enigma,azione,parola});
  for (const [turno,limite,pausaDopo,pausa] of [[0,7,4,90000],[1,10,5,180000]]) {
    for(let i=0;i<limite;i++){
      const t=await partita();
      const sfide=t.tabellone.sfide[turno];
      for(const s of sfide) {
        assert.equal(s.serie.giocate,i);
        assert.equal(s.serie.limite,limite);
        if(i===pausaDopo) {
          const attesa=s.inizio-a.orologio.ora;
          if(attesa>0) {
            assert.equal(attesa,pausa);
            assert.equal((await mossa(s.a,s,"apri")).status,409);
            a.orologio.ora=s.inizio-1;
            assert.equal((await mossa(s.a,s,"apri")).status,409);
            a.orologio.ora++;
          }
        }
        const vince=i%2?s.b:s.a, perde=i%2?s.a:s.b;
        if(!i) await mossa(s.b,s,"indizio");
        const parola=t.enigmi[s.enigma].parola;
        assert.equal((await mossa(vince,s,"prova",parola)).status,200);
        assert.equal((await mossa(perde,s,"arrenditi")).status,200);
        if(i===0) assert.equal((await mossa(perde,s,"apri")).status,409);
      }
    }
  }
  const fine=await partita(), f=fine.tabellone.sfide.at(-1)[0];
  assert.equal(fine.stato,"concluso");
  assert.deepEqual([f.serie.a.vinte,f.serie.b.vinte],[5,5]);
  assert.equal(f.motivo,"meno indizi totali");
  assert.equal(f.vincitore,f.a);
  assert.equal(f.serie.storia.length,10);
});
