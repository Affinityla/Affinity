import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Video con premio (idea 63): solo quando lo sceglie il giocatore, mai nel Daily.
///
/// Per ora usa i codici di PROVA ufficiali di Google AdMob, che funzionano senza account
/// e mostrano un video di esempio. Quando Andrei avrà l'account AdMob, basterà
/// sostituire [_unitaIos] e [_unitaAndroid] (e l'ID app nella compilazione).
class Pubblicita {
  static const _unitaIos = 'ca-app-pub-3940256099942544/1712485313';
  static const _unitaAndroid = 'ca-app-pub-3940256099942544/5224354917';

  /// Vero sul telefono; nelle prove automatiche si simula il video.
  final bool reale = !kIsWeb && (Platform.isIOS || Platform.isAndroid) && !Platform.environment.containsKey('FLUTTER_TEST');
  bool _avviata = false;
  RewardedAd? _pronto;

  Future<void> avvia() async {
    if (!reale || _avviata) return;
    _avviata = true;
    try {
      // Consenso GDPR (Google UMP): al primo avvio, se serve, Google mostra il suo modulo;
      // gli annunci partono solo quando si possono chiedere.
      await _consenso();
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _carica();
    } catch (_) {}
  }

  Future<void> _consenso() {
    final fatto = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!fatto.isCompleted) fatto.complete();
      }),
      (_) {
        if (!fatto.isCompleted) fatto.complete();
      },
    );
    return fatto.future.timeout(const Duration(seconds: 20), onTimeout: () {});
  }

  /// Le scelte sulla pubblicità si possono cambiare da Impostazioni (quando il modulo è previsto nel paese).
  Future<bool> puoiCambiareConsenso() async {
    if (!reale) return false;
    try {
      return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  Future<void> cambiaConsenso() async {
    if (!reale) return;
    final fatto = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) {
      if (!fatto.isCompleted) fatto.complete();
    });
    await fatto.future;
    if (await ConsentInformation.instance.canRequestAds() && _pronto == null) {
      try {
        await MobileAds.instance.initialize();
        _carica();
      } catch (_) {}
    }
  }

  void _carica() {
    RewardedAd.load(
      adUnitId: Platform.isIOS ? _unitaIos : _unitaAndroid,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _pronto = ad,
        onAdFailedToLoad: (_) => _pronto = null,
      ),
    );
  }

  /// Mostra un video. Restituisce true se il giocatore l'ha guardato fino al premio.
  Future<bool> guarda() async {
    if (kIsWeb) return false;
    if (!reale) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return true;
    }
    await avvia();
    // aspetta un po' se il video non è ancora pronto
    for (var i = 0; i < 16 && _pronto == null; i++) {
      if (i == 0) _carica();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    final ad = _pronto;
    if (ad == null) return false;
    _pronto = null;
    final esito = Completer<bool>();
    var premio = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _carica();
        if (!esito.isCompleted) esito.complete(premio);
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _carica();
        if (!esito.isCompleted) esito.complete(false);
      },
    );
    await ad.show(onUserEarnedReward: (_, __) => premio = true);
    return esito.future;
  }
}
