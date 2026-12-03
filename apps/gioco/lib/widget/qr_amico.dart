import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../tema.dart';

/// Il link del profilo dentro il QR: inquadrandolo con la fotocamera dell'iPhone si apre una pagina
/// con il tasto «Aggiungi in Allusive» (apre l'app e manda la richiesta d'amicizia).
String linkAmico(String codice) => 'https://affinity.sascau1607.workers.dev/a/${Uri.encodeComponent(codice)}';

Future<void> mostraQrAmico(BuildContext context, {required String codice, required String nick}) => showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        child: Pannello(
          raggio: 22,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('@$nick', style: serif(24)),
            const SizedBox(height: 4),
            Text(codice, style: const TextStyle(color: kOroChiaro, letterSpacing: 2, fontSize: 15)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: QrImageView(
                data: linkAmico(codice),
                size: 220,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: Color(0xFF241C3A)),
                dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: Color(0xFF241C3A)),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Fai inquadrare questo QR con la fotocamera: si apre Allusive e arriva la richiesta d\'amicizia.',
                textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Chiudi', style: TextStyle(color: kOroChiaro))),
          ]),
        ),
      ),
    );
