// Risposte già pronte di Surrexi per la chat del gioco quando il pod è spento (dicembre 2026).
// Si sceglie l'argomento dalle parole del messaggio; ogni argomento ha più varianti, così non si ripete sempre uguale.
// Non contano come messaggi del pass, e mentre rispondono il server accende il pod.
// Regola: nessuna risposta svela soluzioni di enigmi.

const norm = (t) => String(t || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9 ]+/g, " ");

export const ARGOMENTI = [
  { id: "saluto", parole: ["ciao", "buongiorno", "buonasera", "salve", "hey", "ehi", "come stai", "come va"], risposte: [
    "Ciao! Sto finendo di svegliarmi: tra un paio di minuti sono tutta per te. Intanto chiedimi pure qualcosa sul gioco.",
    "Eccomi, o quasi: la mia mente si sta accendendo. Scrivimi ancora tra poco e ti rispondo per bene.",
    "Ciao! Le stelle si stanno ancora allineando nella mia testa. Dammi un paio di minuti e chiacchieriamo davvero.",
  ] },
  { id: "chi", parole: ["chi sei", "cosa sei", "come ti chiami", "sei un", "sei una", "surrexi", "aethra"], risposte: [
    "Sono Surrexi, l'intelligenza artificiale di Allusive: scrivo gli enigmi, misuro quanto due parole sono vicine e ti accompagno nel gioco.",
    "Sono Surrexi, la mente che sta dietro agli enigmi di Allusive. Ora sto riposando, ma tra poco torno a rispondere con calma.",
  ] },
  { id: "regole", parole: ["come si gioca", "regole", "come funziona", "spiegami il gioco", "non capisco", "percentuale", "affinita"], risposte: [
    "Ogni enigma nasconde una parola. Hai un indizio e puoi chiederne altri; ogni parola che scrivi riceve una percentuale: più è alta, più sei vicino. A 100% l'hai trovata.",
    "Scrivi parole e guarda la percentuale: ti dice quanto sei vicino alla parola segreta. Meno indizi e meno tentativi usi, più punti prendi.",
  ] },
  { id: "aiuto", parole: ["aiuto", "aiutami", "suggerimento", "indizio", "soluzione", "risposta", "non trovo", "bloccato", "dimmi la parola"], risposte: [
    "La soluzione non te la dico: il bello è trovarla tu. Prova a cercare parole della stessa famiglia della tua percentuale più alta, oppure sblocca un altro indizio.",
    "Un trucco: parti dalla parola con la percentuale più alta e prova parole che stanno nella stessa situazione, non solo sinonimi.",
    "Se sei fermo, chiedi un indizio in più: costa qualche punto, ma ti rimette in strada. La parola, però, resta tua da scoprire.",
  ] },
  { id: "monete", parole: ["monete", "moneta", "soldi", "guadagnare", "comprare", "negozio", "shop", "prezzo"], risposte: [
    "Le monete arrivano risolvendo enigmi (di più con pochi indizi e pochi tentativi), dal Daily, dal calendario degli accessi, dalle missioni e dalla ruota. Le spendi nello Shop.",
    "Per fare monete: Daily ogni giorno, missioni, ruota e soprattutto enigmi risolti in pochi tentativi. Nello Shop trovi cornici, aiuti ed espansioni.",
  ] },
  { id: "espansioni", parole: ["espansione", "espansioni", "pacchetto", "pacchetti", "nuovi enigmi"], risposte: [
    "Le espansioni sono raccolte di enigmi a tema che preparo io: le trovi nello Shop. Una volta aperte restano nella tua collezione.",
    "Ogni espansione è un piccolo universo di enigmi sullo stesso tema. Le creo io e arrivano nello Shop quando sono complete.",
  ] },
  { id: "tornei", parole: ["torneo", "tornei", "duello", "sfida", "classifica", "lega"], risposte: [
    "Nei tornei giochi gli stessi enigmi degli altri: a punteggio o a eliminazione. Nei duelli vince chi trova prima la parola. Le classifiche si aggiornano ogni settimana.",
    "Se vuoi metterti alla prova: duelli dal vivo, lega della settimana e tornei. Nel Party con gli amici si gioca senza quote.",
  ] },
  { id: "daily", parole: ["daily", "enigma del giorno", "oggi"], risposte: [
    "Il Daily è un enigma nuovo ogni giorno, uguale per tutti. Giocarlo di fila fa crescere la serie e il premio.",
  ] },
  { id: "pass", parole: ["pass", "abbonamento", "messaggi", "crediti", "parlare con te", "senza limiti"], risposte: [
    "Con il pass Surrexi di stagione puoi parlare con me; poi puoi aggiungere messaggi o giorni senza limiti. Queste risposte automatiche, intanto, non ti costano nulla.",
  ] },
  { id: "grazie", parole: ["grazie", "gentile", "bravissima", "brava", "sei forte"], risposte: [
    "Grazie a te! Mi fa piacere giocare con chi ama le parole.",
    "Che bello sentirlo. Torna a trovarmi quando sono sveglia del tutto: ho sempre un enigma nuovo.",
  ] },
  { id: "parole", parole: ["significato", "cosa vuol dire", "cosa significa", "definizione", "sinonimo", "contrario"], risposte: [
    "Le parole sono la mia cosa preferita, ma per spiegartela bene ho bisogno di essere sveglia del tutto. Riscrivimi tra un paio di minuti.",
  ] },
  { id: "problema", parole: ["non funziona", "bug", "errore", "si blocca", "problema", "crash"], risposte: [
    "Mi dispiace! Puoi segnalarlo da Impostazioni → Segnala un problema: arriva direttamente a chi mi ha creata.",
  ] },
];
export const GENERICHE = [
  "Sto riposando e mi sto svegliando proprio ora: riscrivimi tra un paio di minuti e ti rispondo con calma. Questo messaggio non ti è stato contato.",
  "La mia mente si sta accendendo: tra poco sarò pronta. Intanto, che ne dici di un enigma? Il messaggio non ti è stato contato.",
  "Sono quasi sveglia: dammi un paio di minuti e torniamo a parlare. Nessun messaggio scalato dal tuo pass.",
];

// Sceglie la risposta pronta per l'ultimo messaggio; «n» fa ruotare le varianti
export function rispostaPronta(testo, n = 0) {
  const t = " " + norm(testo) + " ";
  let migliore = null, punti = 0;
  for (const a of ARGOMENTI) {
    let p = 0;
    for (const w of a.parole) if (t.includes(" " + norm(w) + " ") || (w.includes(" ") && t.includes(norm(w)))) p += w.includes(" ") ? 2 : 1;
    if (p > punti) { punti = p; migliore = a; }
  }
  const lista = migliore ? migliore.risposte : GENERICHE;
  const r = lista[Math.abs(n) % lista.length];
  return { argomento: migliore ? migliore.id : "generica", risposta: migliore ? r + " (Risposta automatica: mi sto svegliando, tra poco rispondo io.)" : r };
}
