// I totali e la pausa appartengono alla sfida e sopravvivono ai singoli enigmi.
export function regolaSerie(mondiale, sfide) {
  if (!mondiale) return { limite: sfide <= 2 ? 5 : 3, pausaDopo: 0, pausaMs: 0 };
  if (sfide === 1) return { limite: 10, pausaDopo: 5, pausaMs: 180000 };
  if (sfide === 2) return { limite: 7, pausaDopo: 4, pausaMs: 90000 };
  return { limite: 5, pausaDopo: 0, pausaMs: 0 };
}

export function riservaSerie(posti, mondiale) {
  let n = 0;
  for (let sfide = posti / 2; sfide >= 1; sfide /= 2) n += sfide * regolaSerie(mondiale, sfide).limite;
  return n;
}

export function nuovaSerie(mondiale, sfide) {
  const totale = () => ({ vinte: 0, indizi: 0, tentativi: 0, millisecondi: 0 });
  return { ...regolaSerie(mondiale, sfide), giocate: 0, a: totale(), b: totale(), storia: [] };
}

export function chiudiManche(s, ora, secondiMassimi, primoIscritto) {
  const serie = s.serie;
  serie.giocate++;
  for (const lato of ['a','b']) {
    const x = s.g[s[lato]], tot = serie[lato];
    if (s.vincitore === s[lato]) tot.vinte++;
    tot.indizi += x?.indizi || 0;
    tot.tentativi += x?.tentativi || 0;
    const durataMassima = secondiMassimi * 1000;
    const attesa = x && Number.isFinite(s.scade) ? Math.min(durataMassima, Math.max(0, s.scade - x.inizio)) : durataMassima;
    tot.millisecondi += x?.msFine ?? (x?.secondi != null ? x.secondi * 1000 : attesa);
  }
  serie.storia.push({enigma: s.enigma, vincitore: s.vincitore || null,
    tentativi: [s.g[s.a]?.tentativi || 0, s.g[s.b]?.tentativi || 0]});
  const diff = serie.a.vinte - serie.b.vinte;
  if (s.g[s.a]?.uscito || s.g[s.b]?.uscito) return {vincitore: s.g[s.a]?.uscito ? s.b : s.a, motivo: 'abbandono del torneo'};
  if (Math.abs(diff) > serie.limite - serie.giocate || serie.giocate === serie.limite && diff)
    return {vincitore: diff > 0 ? s.a : s.b, motivo: 'vittorie nella serie'};
  if (serie.giocate === serie.limite) {
    for (const [k, motivo] of [['indizi','meno indizi totali'],['tentativi','meno tentativi totali'],['millisecondi','meno tempo totale']]) {
      if (serie.a[k] !== serie.b[k]) return {vincitore: serie.a[k] < serie.b[k] ? s.a : s.b, motivo};
    }
    return {vincitore: primoIscritto, motivo: 'parità completa: ordine di iscrizione'};
  }
  return {ripresa: ora + (serie.giocate === serie.pausaDopo ? serie.pausaMs : 0)};
}
