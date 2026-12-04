import 'package:flutter/foundation.dart';

/// Un pacchetto di monete in vendita.
class Pacchetto {
  final String id;
  final int monete;
  final int bonus;
  final String prezzo;
  final String? etichetta;
  const Pacchetto(this.id, this.monete, this.prezzo, {this.bonus = 0, this.etichetta});
  int get totale => monete + bonus;
}

/// Acquisti con soldi veri.
///
/// I pagamenti reali passano dall'App Store / Google Play e funzionano solo quando l'app
/// è pubblicata sugli store (con i prodotti creati in App Store Connect). Fino ad allora
/// l'app è in MODALITÀ PROVA: l'acquisto dà le monete senza alcun addebito, ed è scritto
/// chiaramente sullo schermo. I prezzi sono provvisori, da decidere.
class Acquisti {
  final bool modalitaProva = true;

  // stessi ID dei prodotti da creare in App Store Connect (e di eco/config.js sul server): circa 1.000 monete = 1 €
  static const pacchetti = [
    Pacchetto('monete_1000', 1000, '0,99 €'),
    Pacchetto('monete_3300', 3000, '2,99 €', bonus: 300, etichetta: 'Popolare'),
    Pacchetto('monete_6000', 5000, '4,99 €', bonus: 1000),
    Pacchetto('monete_13000', 10000, '9,99 €', bonus: 3000, etichetta: 'Miglior valore'),
  ];

  /// Compra un pacchetto. Restituisce le monete ricevute (0 se annullato).
  Future<int> compra(Pacchetto p) async {
    if (kIsWeb) return 0;
    if (modalitaProva) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return p.totale;
    }
    return 0;
  }
}
