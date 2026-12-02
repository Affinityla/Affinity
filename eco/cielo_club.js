// Una figura per settimana del calendario italiano, una stella per giorno distinto.
const figure = ["Lira", "Cigno", "Delfino", "Corona"];
export function cieloSettimana(settimana) {
  return { settimana, nome: figure[(Number(settimana.slice(-2)) - 1) % figure.length], obiettivo: 5, giorni: {} };
}
const prefisso = club => "atlante-club:" + club.creato + ":" + club.nome.toLowerCase() + ":";
export async function accendiGiorno(st, club, settimana, giorno, id, nick) {
  const chiave = prefisso(club) + settimana;
  await st.transaction(async txn => {
    const cielo = await txn.get(chiave) || cieloSettimana(settimana);
    const voci = cielo.giorni[giorno] || [];
    if (voci.some(v => v.id === id)) return;
    cielo.giorni[giorno] = [...voci, {id, nick}];
    await txn.put(chiave, cielo);
  });
}
function pubblico(cielo) {
  return {...cielo, giorni: Object.fromEntries(Object.entries(cielo.giorni).map(([g,v]) => [g, v.map(x=>x.nick)]))};
}
export async function atlanteClub(st, club, settimana) {
  const prefix = prefisso(club);
  const corrente = await st.get(prefix + settimana) || cieloSettimana(settimana);
  const precedenti = await st.list({prefix, reverse:true});
  const archivio = [...precedenti.values()].filter(s => s.settimana !== settimana && Object.keys(s.giorni).length >= s.obiettivo);
  return { corrente: pubblico(corrente), archivio: archivio.map(pubblico) };
}
