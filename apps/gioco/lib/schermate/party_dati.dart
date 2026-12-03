/// Contenuti della modalità Party: temi della Telepatia, eventi del Caos, carte di After Dark,
/// battute della conduttrice (SUREKSI). Tutto sul telefono, niente rete.
library;

/// Temi per la Telepatia: ognuno scrive di nascosto la prima parola che gli viene in mente.
const temiTelepatia = [
  'La prima cosa che ti viene in mente pensando all\'estate',
  'Un oggetto che trovi in cucina',
  'Qualcosa che fa paura ai bambini',
  'Una cosa che porti sempre con te',
  'Il rumore più fastidioso',
  'Qualcosa di freddo',
  'Una parola che ti ricorda il Natale',
  'Un animale che vive nel mare',
  'La cosa più bella di una domenica',
  'Un colore che ti mette di buon umore',
  'Qualcosa che si rompe facilmente',
  'Un posto dove andresti in vacanza',
  'Qualcosa che si trova in un ospedale',
  'Il primo cibo che ti viene in mente',
  'Una cosa che si fa al mattino appena svegli',
  'Qualcosa che brilla',
  'Uno sport',
  'Qualcosa che c\'è in ogni scuola',
  'Una parola legata alla pioggia',
  'Qualcosa che si regala a un compleanno',
  'Un mestiere',
  'Qualcosa che ha le ruote',
  'Una parola legata alla notte',
  'Un oggetto del bagno',
  'Qualcosa di dolce',
  'Una cosa che si trova in montagna',
  'Un frutto',
  'Qualcosa che vola',
  'Una parola legata alla musica',
  'Qualcosa che fa ridere',
  'Un mezzo di trasporto',
  'Un oggetto che si usa in spiaggia',
  'Qualcosa di rotondo',
  'Una parola legata all\'amicizia',
  'Qualcosa che si trova in un castello',
  'Un elettrodomestico',
  'Qualcosa che profuma',
  'Una parola legata all\'inverno',
  'Qualcosa che si fa in discoteca',
  'Un supereroe dovrebbe avere…',
];

/// Temi della Telepatia proibita e del Doppio senso (solo con After Dark): allusivi, mai espliciti.
const temiAfterDark = [
  'La cosa più romantica che si possa fare a un primo appuntamento',
  'Un posto insolito per un bacio',
  'Una parola che fa arrossire la nonna',
  'Il regalo più imbarazzante per San Valentino',
  'Qualcosa che si fa solo al buio',
  'Un frutto che sembra malizioso',
  'La scusa migliore per non rispondere a un messaggio',
  'Una cosa che non diresti mai al primo appuntamento',
  'Un indumento che non si porta in ufficio',
  'La parola d\'ordine di una festa segreta',
  'Un profumo che fa girare la testa',
  'La cosa più audace mai fatta in vacanza',
  'Un cibo che si mangia con le mani… e con stile',
  'Un posto perfetto per una fuga d\'amore',
  'Una parola che sembra innocente ma non lo è',
  'Il soprannome più sdolcinato',
];

/// Eventi del Caos totale: uno a sorpresa a ogni turno.
enum EventoCaos { nessuno, doppio, tempoDimezzato, invertito, jackpot, scudo, cambioEnigma, sfida, soglia, ruba, rimonta }

const descrizioneCaos = {
  EventoCaos.nessuno: ('Calma apparente', 'Nessun evento: turno normale.'),
  EventoCaos.doppio: ('Punti doppi!', 'Questo turno vale il doppio.'),
  EventoCaos.tempoDimezzato: ('Tempo dimezzato', 'Hai metà del tempo per rispondere.'),
  EventoCaos.invertito: ('Giro invertito', 'Da adesso l\'ordine dei turni va al contrario.'),
  EventoCaos.jackpot: ('Jackpot', 'Se superi il 70%, +150 punti.'),
  EventoCaos.scudo: ('Scudo', 'Ricevi uno scudo: la prossima penalità non ti tocca.'),
  EventoCaos.cambioEnigma: ('Cambio enigma!', 'SUREKSI cambia la parola segreta. Si riparte.'),
  EventoCaos.sfida: ('Sfida diretta', 'Tu contro il primo in classifica: chi fa di più prende +50.'),
  EventoCaos.soglia: ('Soglia alta', 'Sotto il 50% questo turno non vale niente.'),
  EventoCaos.ruba: ('Ladro di punti', 'Se superi il 60%, rubi 30 punti al primo in classifica.'),
  EventoCaos.rimonta: ('Rimonta', 'Se sei ultimo, questo turno vale il triplo.'),
};

/// Le carte di After Dark. Categoria: contatto, provocazione, imbarazzo, confessioni, comiche.
/// Intensità: 1 Light, 2 Hot, 3 Extreme. Contenuti scherzosi tra adulti consenzienti, mai espliciti.
class CartaAfterDark {
  final String testo, categoria;
  final bool verita;
  final int intensita;
  const CartaAfterDark(this.testo, this.categoria, this.verita, this.intensita);
}

const carteAfterDark = [
  // ---- verità
  CartaAfterDark('Qual è stato il tuo appuntamento più disastroso?', 'confessioni', true, 1),
  CartaAfterDark('Chi è stata la tua prima cotta? Nome e cognome!', 'confessioni', true, 1),
  CartaAfterDark('Qual è la bugia più grossa che hai detto per uscire di casa?', 'confessioni', true, 1),
  CartaAfterDark('Hai mai scritto un messaggio alla persona sbagliata? Cosa diceva?', 'imbarazzo', true, 1),
  CartaAfterDark('Qual è la canzone che canti di nascosto sotto la doccia?', 'imbarazzo', true, 1),
  CartaAfterDark('Chi, in questa stanza, porteresti su un\'isola deserta? Perché?', 'provocazione', true, 1),
  CartaAfterDark('Qual è la frase da rimorchio più brutta che hai usato (o subìto)?', 'imbarazzo', true, 1),
  CartaAfterDark('Qual è la cosa più romantica che hai fatto per qualcuno?', 'confessioni', true, 1),
  CartaAfterDark('Di chi qui hai pensato «è carino/a» la prima volta che l\'hai visto/a?', 'provocazione', true, 2),
  CartaAfterDark('Qual è il complimento che ti ha fatto più arrossire?', 'provocazione', true, 2),
  CartaAfterDark('Qual è il posto più strano in cui hai dato un bacio?', 'provocazione', true, 2),
  CartaAfterDark('Hai mai fatto finta di non vedere qualcuno che ti piaceva? Racconta.', 'confessioni', true, 2),
  CartaAfterDark('Qual è la tua «bandiera rossa» al primo appuntamento?', 'confessioni', true, 2),
  CartaAfterDark('Cosa ti conquista subito in una persona?', 'provocazione', true, 2),
  CartaAfterDark('Qual è il sogno più imbarazzante che ricordi?', 'imbarazzo', true, 2),
  CartaAfterDark('Qual è la cosa più audace che hai fatto per conquistare qualcuno?', 'provocazione', true, 3),
  CartaAfterDark('Con chi qui faresti un viaggio di coppia, solo per finta… o forse no?', 'provocazione', true, 3),
  CartaAfterDark('Qual è il segreto che non hai mai detto al tuo migliore amico?', 'confessioni', true, 3),
  CartaAfterDark('Qual è la cosa più pazza che hai fatto per amore?', 'confessioni', true, 3),
  // ---- obblighi
  CartaAfterDark('Imita il modo di camminare di un giocatore a tua scelta per 10 secondi.', 'comiche', false, 1),
  CartaAfterDark('Fai una dichiarazione d\'amore teatrale alla lampada più vicina.', 'comiche', false, 1),
  CartaAfterDark('Parla come un telecronista per tutto il prossimo turno.', 'comiche', false, 1),
  CartaAfterDark('Leggi ad alta voce l\'ultimo messaggio che hai mandato (puoi saltare i nomi).', 'imbarazzo', false, 1),
  CartaAfterDark('Fai il tuo miglior sguardo seducente alla persona alla tua destra.', 'provocazione', false, 1),
  CartaAfterDark('Mostra l\'ultima foto nella galleria (puoi scegliere tra le ultime 3).', 'imbarazzo', false, 1),
  CartaAfterDark('Canta il ritornello di una canzone d\'amore guardando qualcuno negli occhi.', 'imbarazzo', false, 2),
  CartaAfterDark('Fai un complimento sincero e un po\' sfacciato a ogni giocatore.', 'provocazione', false, 2),
  CartaAfterDark('Balla 15 secondi una musica lenta da solo/a, con sentimento.', 'comiche', false, 2),
  CartaAfterDark('Sussurra una frase da film romantico all\'orecchio di chi vuoi (se è d\'accordo).', 'provocazione', false, 2),
  CartaAfterDark('Scegli qualcuno: vi tenete per mano fino al prossimo round (se è d\'accordo).', 'contatto', false, 2),
  CartaAfterDark('Massaggio alle spalle di 20 secondi alla persona che scegli (se è d\'accordo).', 'contatto', false, 2),
  CartaAfterDark('Bacio sulla guancia alla persona alla tua sinistra (se è d\'accordo).', 'contatto', false, 3),
  CartaAfterDark('Scegli una coppia del gruppo: si scambiano un complimento audace a turno.', 'provocazione', false, 3),
  CartaAfterDark('Lento abbracciati 20 secondi con chi vuoi (se è d\'accordo).', 'contatto', false, 3),
  CartaAfterDark('Fai una dichiarazione da serenata alla persona che il gruppo sceglie.', 'provocazione', false, 3),
];

/// Battute della conduttrice: presentano i round e animano la serata.
const presentazioni = {
  'classic': ('Classic Party', 'Una parola segreta, tutti a caccia. Si risponde a turno e ogni risposta vale punti: più è vicina, più vale.'),
  'telepatia': ('Telepatia', 'Vi do un tema. Ognuno scrive di nascosto la prima parola che gli viene in mente. Vediamo quanto pensate uguale.'),
  'bomba': ('Bomba', 'La bomba passa di mano solo con una risposta abbastanza vicina. La soglia sale. Quando esplode… peggio per chi la tiene.'),
  'impostore': ('Impostore', 'Tutti conoscono la parola tranne uno. Ognuno dice un\'associazione, poi votate chi sta fingendo.'),
  'caos': ('Caos totale', 'Le regole cambiano a ogni turno. Nessuno è al sicuro, nemmeno chi è in testa.'),
  'finale': ('Gran finale', 'Ultimo round, punti raddoppiati: 200 al primo che supera il 75%, jackpot di 300 a chi trova la parola.'),
};
