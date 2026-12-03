// Un solo incontro di ritorno per duello, anche per richieste contemporanee.
export function rivincita(st, uid, codice, enigma, ora) {
  return st.transaction(async txn => {
    const d = await txn.get("dl:" + codice);
    if (!d || ora-d.t > 3600000 || !d.vincitore || !d.b) return {errore:"Il duello deve essere concluso.", status:409};
    const io = [d.a,d.b].find(x => x.id === uid);
    if (!io) return {errore:"Non partecipi a questo duello.", status:403};
    const altro = io === d.a ? d.b : d.a;
    if (altro.bot) return {errore:"Rivincita disponibile tra due giocatori.", status:409};
    if (d.ritorno) {
      const match = await txn.get("dl:" + d.ritorno);
      if (!match || match.origine !== codice || match.rifiutato || match.vincitore || (!match.b && ora-match.t >= 180000))
        return {errore:"Questa rivincita è scaduta.", status:410};
      return {match, ricevuto: match.invitato === uid && !match.b};
    }
    if (!enigma || enigma === d.enigma) return {errore:"Serve un nuovo enigma.", status:400};
    let nuovo;
    for (let i=0; i<32; i++) {
      const candidato=String(1000 + Math.floor(Math.random()*9000));
      const vecchio=await txn.get("dl:"+candidato);
      if (!vecchio || ora-vecchio.t>3600000) {nuovo=candidato; break;}
    }
    if (!nuovo) return {errore:"Arena piena. Riprova.", status:503};
    // La serie conserva le vittorie prima del nuovo incontro, per ID stabile.
    const serie = Object.fromEntries([io, altro].map(g => [
      g.id, (d.serie?.[g.id] || 0) + (d.vincitore === g.nick ? 1 : 0),
    ]));
    const match = {serie, codice:nuovo, origine:codice, enigma, t:ora, amichevole:true,
      invitato:altro.id, invitatoNick:altro.nick, a:{id:uid,nick:io.nick,best:0,tent:0,risolta:false,visto:ora}, b:null, vincitore:""};
    const chiave="dinv:"+altro.id;
    const attivi=((await txn.get(chiave)) || []).filter(x=>ora-x.t<180000);
    await txn.put(chiave,[...attivi,{codice:nuovo,da:io.nick,t:ora}].slice(-5));
    await txn.put("dl:"+nuovo,match);
    await txn.put("dl:"+codice,{...d,ritorno:nuovo});
    return {match,ricevuto:false};
  });
}
