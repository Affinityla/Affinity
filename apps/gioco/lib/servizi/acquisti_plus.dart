import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'account.dart';
import 'disponibilita_aethra.dart';

/// Allusive Plus usa StoreKit e diventa attivo soltanto dopo la verifica del server.
class AcquistiPlus extends ChangeNotifier {
  static const prodottoId = 'affinity_plus_mensile';
  final Account account;
  StreamSubscription<List<PurchaseDetails>>? _ricevute;
  final _inVerifica = <String>{};

  ProductDetails? prodotto;
  bool attivo = false;
  bool occupato = false;
  bool ripristinabile = false;
  String? avviso;
  String? _contoApple;
  bool _ripristinoInCorso = false;

  AcquistiPlus(this.account);

  Future<void> carica() async {
    prodotto = null;
    ripristinabile = false;
    _contoApple = null;
    attivo = false;
    if (!account.registrato) {
      notifyListeners();
      return;
    }
    final sessione = account.token;
    final (stato, _) = await account.acc('aethra-stato');
    if (account.token != sessione) return;
    attivo = stato?['inclusoInPlus'] == true;
    notifyListeners();
    if (kIsWeb || !Platform.isIOS) return;

    final (pagamenti, _) = await account.acc('prodotti');
    if (account.token != sessione || pagamenti?['attivi'] != true) return;
    final conto = pagamenti?['contoApple'] as String?;
    if (conto == null) return;
    try {
      final store = InAppPurchase.instance;
      if (!await store.isAvailable() || account.token != sessione) return;
      final risposta = await store.queryProductDetails({prodottoId});
      if (account.token != sessione) return;
      _contoApple = conto;
      ripristinabile = true;
      prodotto = risposta.productDetails.firstOrNull;
      _ricevute ??= store.purchaseStream.listen(
        (ricevute) => unawaited(_verifica(ricevute)),
        onError: (Object _) =>
            _fine('App Store non disponibile. Riprova tra poco.'),
      );
      notifyListeners();
    } catch (_) {
      _fine('App Store non disponibile. Riprova tra poco.');
    }
  }

  Future<void> compra() async {
    final articolo = prodotto, conto = _contoApple;
    if (!aethraDisponibile || articolo == null || conto == null || occupato || attivo) return;
    occupato = true;
    avviso = null;
    notifyListeners();
    try {
      final avviato = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam:
            PurchaseParam(productDetails: articolo, applicationUserName: conto),
      );
      if (!avviato) _fine('Acquisto non avviato. Riprova tra poco.');
    } catch (_) {
      _fine('Impossibile avviare l’acquisto.');
    }
  }

  Future<void> ripristina() async {
    if (!ripristinabile || occupato || _ripristinoInCorso) return;
    _ripristinoInCorso = true;
    try {
      avviso = 'Ripristino acquisti in corso…';
      notifyListeners();
      await InAppPurchase.instance
          .restorePurchases(applicationUserName: _contoApple);
    } catch (_) {
      _fine('Impossibile ripristinare l’acquisto.');
    } finally {
      _ripristinoInCorso = false;
    }
  }

  Future<void> _verifica(List<PurchaseDetails> ricevute) async {
    if (ricevute.isEmpty && avviso == 'Ripristino acquisti in corso…') {
      _fine('Non risultano abbonamenti da ripristinare.');
      return;
    }
    for (final ricevuta in ricevute) {
      if (ricevuta.productID != prodottoId) continue;
      switch (ricevuta.status) {
        case PurchaseStatus.pending:
          occupato = true;
          notifyListeners();
        case PurchaseStatus.canceled:
          _fine();
        case PurchaseStatus.error:
          _fine('Acquisto non riuscito. Riprova tra poco.');
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final transazione = ricevuta.purchaseID;
          if (!account.registrato || transazione == null) {
            _fine('Accedi al tuo profilo e ripristina l’acquisto.');
            continue;
          }
          if (!_inVerifica.add(transazione)) continue;
          final sessione = account.token;
          try {
            final (esito, errore) = await account
                .acc('acquisto-verifica', {'transazione': transazione});
            if (esito?['ok'] != true) {
              _fine(errore ??
                  'Verifica non disponibile. Usa Ripristina acquisti per riprovare.');
              continue;
            }
            if (ricevuta.pendingCompletePurchase)
              await InAppPurchase.instance.completePurchase(ricevuta);
            if (sessione != account.token) return;
            final (stato, _) = await account.acc('aethra-stato');
            if (sessione != account.token) return;
            attivo = stato?['inclusoInPlus'] == true;
            _fine(attivo
                ? 'Allusive Plus è attivo.'
                : 'Nessun abbonamento attivo trovato.');
          } catch (_) {
            _fine(
                'Verifica non disponibile. Usa Ripristina acquisti per riprovare.');
          } finally {
            _inVerifica.remove(transazione);
          }
      }
    }
  }

  void _fine([String? messaggio]) {
    occupato = false;
    avviso = messaggio;
    notifyListeners();
  }

  @override
  void dispose() {
    _ricevute?.cancel();
    super.dispose();
  }
}
