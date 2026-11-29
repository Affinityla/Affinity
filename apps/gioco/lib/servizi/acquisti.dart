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

  static const pacchetti = [
    Pacchetto('monete_500', 500, '0,99 €'),
    Pacchetto('monete_1200', 1200, '1,99 €', bonus: 100, etichetta: 'Popolare'),
    Pacchetto('monete_3000', 3000, '4,99 €', bonus: 500),
    Pacchetto('monete_8000', 8000, '9,99 €', bonus: 2000, etichetta: 'Miglior valore'),
  ];

  /// Compra un pacchetto. Restituisce le monete ricevute (0 se annullato).
  Future<int> compra(Pacchetto p) async {
    if (modalitaProva) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return p.totale;
    }
    return 0;
  }
}
