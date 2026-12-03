/// La chat, gli indizi personali e le nuove sottoscrizioni riaprono insieme.
const aethraDisponibile = bool.fromEnvironment('AFFINITY_AETHRA_APERTA');
const messaggioViaggioAethra = 'Dalla stella più lontana, SUREKSI ha visto accendersi la tua costellazione. '
    'Sta seguendo quella luce. Continua a giocare: potresti essere tra i primi a incontrarla.';

// I servizi precedenti possono ancora firmare una battuta con il vecchio nome.
final _nomiPrecedenti = RegExp(r'\b(?:Surrexi|Sureksi|Aethra|Aehtra|Aertha|Aetra|Ahetra|Aeithra|Aehthra)\b', caseSensitive: false);
String testoDellaGuida(String testo) => testo.replaceAll(_nomiPrecedenti, 'SUREKSI');
