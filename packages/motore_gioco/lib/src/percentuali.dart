import 'dart:convert';
import 'package:archive/archive.dart' show GZipDecoder;
import 'dart:typed_data';

/// Righe precalcolate dal Worker, nello stesso ordine del vocabolario mobile.
class Percentuali {
  final Uint8List archivio;
  late final int parole;
  late final Map<String,int> extra;
  late final int _inizio;
  late final Map<String, dynamic> _righe;
  late final String firma;
  late final Set<String> idsEditoriali;
  final _recenti = <String, ByteData>{};

  Map<String, dynamic> _motivi = const {};

  Map<String, dynamic> _relazioni = const {};

  Percentuali(this.archivio, int base, [Uint8List? motivi]) {
    final n = ByteData.sublistView(archivio).getUint32(0, Endian.little);
    final j = jsonDecode(utf8.decode(Uint8List.sublistView(archivio, 4, 4+n))) as Map;
    if (j['versione'] != 1) throw const FormatException('Archivio percentuali incompatibile');
    final aggiunte = List<String>.from(j['extra'] as List);
    parole = base + aggiunte.length;
    extra = {for (var i=0; i<aggiunte.length; i++) aggiunte[i]: base+i};
    _inizio = 4+n;
    _righe = j['righe'] as Map<String, dynamic>;
    firma = j['vocabolario'] as String;
    if (motivi != null) {
      final dati = jsonDecode(utf8.decode(GZipDecoder().decodeBytes(motivi))) as Map;
      if (dati['firma'] == firma) {
        _motivi = dati['motivi'] as Map<String, dynamic>;
        _relazioni = dati['relazioni'] as Map<String, dynamic>? ?? const {};
      }
    }
    idsEditoriali = Set<String>.from(j['ids'] as List);
  }

  /// Una spiegazione dopo la partita richiede la coppia revisionata nel senso dell'enigma.
  String? spiegaLegame(String id, String soluzione, String parola) {
    if (!idsEditoriali.contains(id)) return null;
    final tipo = (_relazioni[soluzione] as Map?)?[parola];
    if (tipo == null) return null;
    if (soluzione == 'violino' && parola == 'archetto' && tipo == 'strumento') {
      return 'L’archetto sfrega le corde del violino e le fa vibrare.';
    }
    return switch (tipo) {
      'parte' || 'componente' => '«$parola» indica una parte di «$soluzione».',
      'materiale' || 'materia' || 'tessuto' => '«$parola» è un materiale con cui si può realizzare «$soluzione».',
      'contenuto' || 'carico' => '«$soluzione» può contenere o trasportare «$parola».',
      'ingrediente' => '«$parola» è un ingrediente usato per preparare «$soluzione».',
      'habitat' || 'rifugio' => '«$parola» è un luogo in cui si può trovare «$soluzione».',
      'strumento' || 'attrezzatura' => '«$parola» e «$soluzione» si usano insieme.',
      'variante' => '«$parola» indica un tipo particolare di «$soluzione».',
      'piccolo' => '«$parola» è il nome del piccolo di «$soluzione».',
      'scopo' => '«$parola» e «$soluzione» servono allo stesso scopo.',
      'contenitore' => '«$parola» può contenere «$soluzione».',
      'suono' => '«$parola» è il suono associato a «$soluzione».',
      _ => null,
    };
  }

  // Solo coppie direzionali revisionate per il significato del catalogo.
  String? legame(String id, String soluzione, String tentativo) {
    if (!idsEditoriali.contains(id)) return null;
    final tipo = (_relazioni[soluzione] as Map? ?? const {})[tentativo];
    return switch (tipo) {
      'variante' => 'Hai trovato un tipo più specifico',
      'scopo' => 'Serve allo stesso scopo',
      'piccolo' => 'Hai trovato il suo piccolo',
      'famiglia' => 'Hai trovato la famiglia a cui appartiene',
      'parte' || 'componente' => 'Hai trovato una sua parte',
      'materiale' || 'materia' || 'tessuto' => 'Hai trovato un materiale di cui è fatto',
      'contenuto' || 'carico' => 'Hai trovato qualcosa che può contenere',
      'habitat' || 'rifugio' => 'Hai trovato il luogo in cui vive',
      'ingrediente' => 'Hai trovato un ingrediente',
      'misura' => 'Hai trovato ciò che misura',
      'suono' => 'Hai riconosciuto il suo suono',
      'strumento' || 'attrezzatura' => 'Hai trovato uno strumento usato insieme',
      'rivestimento' => 'Hai trovato ciò che lo riveste',
      'produttore' => 'Hai trovato chi lo produce',
      'origine' => 'Hai trovato la sua origine',
      'contenitore' => 'Hai trovato ciò che lo contiene',
      _ => null,
    };
  }

  String? motivo(String soluzione, int indice) {
    final coppie = _motivi[soluzione] as List?;
    if (coppie == null) return null;
    var da = 0, a = coppie.length;
    while (da < a) {
      final m = (da + a) ~/ 2, codice = coppie[m] as int;
      final parola = codice ~/ 4;
      if (parola == indice) {
        return const ['Stesso contesto', 'Legame diretto', 'Categoria vicina', 'Significati vicini'][codice % 4];
      }
      if (parola < indice) { da = m + 1; } else { a = m; }
    }
    return null;
  }

  bool contiene(String parola) => _recenti.containsKey(parola) || _righe.containsKey(parola);

  void aggiungi(String parola, Uint8List dati) {
    if (dati.length != 2 * parole) throw const FormatException('Riga percentuali incompleta');
    if (_recenti.length >= 8) _recenti.remove(_recenti.keys.first);
    _recenti[parola] = ByteData.sublistView(dati);
  }

  double? leggi(String parola, int tentativo) {
    if (!_recenti.containsKey(parola)) {
      final loc = _righe[parola] as List?;
      if (loc == null) return null;
      final start = _inizio + (loc[0] as int);
      final blob = Uint8List.sublistView(archivio,start,start+(loc[1] as int));
      aggiungi(parola, Uint8List.fromList(GZipDecoder().decodeBytes(blob)));
    }
    return _recenti[parola]!.getUint16(2*tentativo,Endian.little) / 100;
  }
}
