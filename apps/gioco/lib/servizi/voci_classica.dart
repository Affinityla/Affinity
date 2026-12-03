import 'package:motore_gioco/motore_gioco.dart';

import 'aehtra_gioco.dart';

/// Osserva solo tentativi accettati. Ogni voce interviene al massimo una volta.
class VociClassica {
  int _senzaRecord = 0;
  bool _nova = false, _atlas = false;

  void nuovoIndizio() => _senzaRecord = 0;

  Commento? dopo(Partita p, Esito e) {
    if (e.tipo != TipoEsito.valido) return null;
    _senzaRecord =
        p.tentativi.length == 1 || e.salto > 0 ? 0 : _senzaRecord + 1;
    final t = p.tentativi;
    if (!_atlas && t.length >= 3) {
      final a = t[t.length - 3].parola,
          b = t[t.length - 2].parola,
          c = t.last.parola;
      final ab = p.sasd.vicinanza(a, b),
          ac = p.sasd.vicinanza(a, c),
          bc = p.sasd.vicinanza(b, c);
      if (ab != null &&
          ac != null &&
          bc != null &&
          ab >= .48 &&
          ac < .30 &&
          bc < .30) {
        _atlas = true;
        return _sicuro(
            p,
            const Commento(
                Personaggio.atlas, 'Nuova pista. Quale indizio la sostiene?'));
      }
    }
    if (!_nova && _senzaRecord >= 3) {
      _nova = true;
      return _sicuro(
          p,
          const Commento(
              Personaggio.nova, 'Riparti dalla tua parola più vicina.'));
    }
    return null;
  }

  static Commento? finale(Partita p) {
    if (!p.risolta ||
        p.tentativi.length > 2 ||
        p.indiziUsati != 1 ||
        p.extraSvelati != 0) return null;
    return _sicuro(
        p,
        const Commento(
            Personaggio.loki, 'Un solo indizio? Questa te la concedo.'));
  }

  static Commento? _sicuro(Partita p, Commento c) =>
      AehtraGioco.nonSvela(c.frase, p.enigma.parola, p.enigma.forme) ? c : null;
}
