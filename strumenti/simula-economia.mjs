// Proiezione per 30 giorni. I giocatori completano il Daily e risparmiano le ricompense.
import { moneteDiPartita, VOCI, TETTO_MONETE_PARTITE_GIORNO } from '../eco/config.js';

const scenari = [
  { nome: 'Occasionale', classiche: 1, vittorie: 0, missioni: 1 },
  { nome: 'Regolare', classiche: 3, vittorie: 1, missioni: 3 },
  { nome: 'Assiduo', classiche: 8, vittorie: 4, missioni: 3 },
];
for (const s of scenari) {
  const partite = s.classiche * 20 + s.vittorie * 15 + moneteDiPartita(5, 3);
  const giorno = Math.min(TETTO_MONETE_PARTITE_GIORNO, partite)
    + VOCI['daily-bonus'].monete + s.missioni * VOCI.missione.monete;
  console.log(s.nome, { giorno, settimana: giorno * 7, mese: giorno * 30,
    giorniPerPrimaCornice: Math.ceil(500 / giorno) });
}
