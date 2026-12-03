import 'dart:convert';
import 'dart:io';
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

  Percentuali(this.archivio, int base) {
    final n = ByteData.sublistView(archivio).getUint32(0, Endian.little);
    final j = jsonDecode(utf8.decode(Uint8List.sublistView(archivio, 4, 4+n))) as Map;
    if (j['versione'] != 1) throw const FormatException('Archivio percentuali incompatibile');
    final aggiunte = List<String>.from(j['extra'] as List);
    parole = base + aggiunte.length;
    extra = {for (var i=0; i<aggiunte.length; i++) aggiunte[i]: base+i};
    _inizio = 4+n;
    _righe = j['righe'] as Map<String, dynamic>;
    firma = j['vocabolario'] as String;
    idsEditoriali = Set<String>.from(j['ids'] as List);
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
      aggiungi(parola, Uint8List.fromList(gzip.decode(blob)));
    }
    return _recenti[parola]!.getUint16(2*tentativo,Endian.little) / 100;
  }
}
