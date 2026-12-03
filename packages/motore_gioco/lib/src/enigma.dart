/// Un enigma: la parola da indovinare e 5 indizi, dal più vago alla definizione.
class Enigma {
  final String id;
  final String parola;
  final String difficolta;
  final List<String> indizi;
  final List<String> forme;
  final bool daily;
  final String? spiegazione;
  final String autore;
  final String? tema;

  /// Categoria e sottocategoria scelte da Surrexi (per il catalogo stanno in categorie.json).
  final String? categoria, sottocategoria;

  const Enigma({
    required this.id,
    required this.parola,
    required this.indizi,
    this.difficolta = 'normal',
    this.forme = const [],
    this.daily = false,
    this.autore = 'catalogo',
    this.spiegazione,
    this.tema,
    this.categoria,
    this.sottocategoria,
  });

  /// L'ultimo indizio è quasi una definizione: si mostra a fine partita.
  String get definizione => spiegazione ?? (indizi.isEmpty ? '' : indizi.last);

  factory Enigma.daJson(Map<String, dynamic> j) {
    final parola = (j['parola'] as String).trim().toLowerCase();
    return Enigma(
      id: (j['id'] ?? 'x-$parola').toString(),
      parola: parola,
      difficolta: (j['difficolta'] as String?) ?? 'normal',
      indizi: [for (final i in j['indizi'] as List) i.toString()],
      forme: {
        parola,
        for (final f in (j['forme'] as List? ?? const []))
          f.toString().toLowerCase()
      }.toList(),
      daily: j['daily'] == true,
      spiegazione: j['definizione'] is String &&
              (j['definizione'] as String).trim().isNotEmpty
          ? j['definizione'] as String
          : null,
      autore: (j['autore'] as String?) ?? 'catalogo',
      tema: j['tema'] as String?,
      categoria: j['categoria'] as String?,
      sottocategoria: j['sottocategoria'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'parola': parola,
        'difficolta': difficolta,
        'indizi': indizi,
        'forme': forme,
        'daily': daily,
        if (spiegazione != null) 'definizione': spiegazione,
        'autore': autore,
        if (tema != null) 'tema': tema,
        if (categoria != null) 'categoria': categoria,
        if (sottocategoria != null) 'sottocategoria': sottocategoria,
      };

  static const nomiDifficolta = {
    'easy': 'Facile',
    'normal': 'Normale',
    'hard': 'Difficile',
    'expert': 'Esperto',
    'legendary': 'Leggendario',
    'mythic': 'Mitico',
    'impossible': 'Impossibile',
  };

  String get nomeDifficolta => nomiDifficolta[difficolta] ?? difficolta;
}
