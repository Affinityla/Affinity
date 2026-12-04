import 'package:flutter/material.dart';
import '../tema.dart';
import '../versione.dart';

/// Crediti e licenze (dicembre 2026): le attribuzioni richieste dalle licenze dei dati e dei modelli,
/// più l'elenco automatico delle licenze dei componenti Flutter.
class SchermataCrediti extends StatelessWidget {
  const SchermataCrediti({super.key});

  static const voci = <(String, String)>[
    ('Colonna sonora e suoni di gioco', 'Musica originale per Allusive. Registrazioni strumentali di Versilian Studios e dei collaboratori di VSCO 2 Community Edition, CC0 1.0.'),
    ('Caratteri tipografici', 'DM Sans e Cormorant Garamond. SIL Open Font License 1.1.'),
    ('Vettori delle parole', 'Derivati da fastText cc.it.300 (Facebook AI Research), licenza CC BY-SA 3.0. I vettori del gioco sono un\'opera derivata distribuita con la stessa licenza.'),
    ('Dizionario, definizioni e sinonimi', 'Wikizionario italiano (it.wiktionary.org) tramite wiktextract e kaikki.org, licenza CC BY-SA 4.0. Le equivalenze tra parole e il dizionario sono opere derivate con la stessa licenza.'),
    ('Frasi enciclopediche', 'SQuAD-it (Università di Roma Tor Vergata), licenza CC BY-SA 4.0; frasi di Wikipedia in italiano dal dataset «dialettometro», CC BY-SA 4.0.'),
    ('Frasi di esempio', 'Tatoeba (tatoeba.org), contributori di Tatoeba, licenza CC BY 2.0 FR.'),
    ('Paesi e capitali', '«countries» di mledoze, licenza ODbL 1.0.'),
    ('Comuni italiani', '«comuni-italiani» di Michele Locati, dati ISTAT, licenza CC BY 4.0.'),
    ('Lessico di informatica', 'MDN Web Docs in italiano (CC BY-SA 2.5), corso di C (CC BY 4.0) e documentazione di progetti con licenze MIT, BSD e Apache 2.0.'),
    (firmaSurrexi, 'Surrexi è la chatbot di Allusive. Modello linguistico basato su Qwen3.5-9B (© Alibaba Cloud, licenza Apache 2.0), con ulteriore addestramento per Allusive. Voce basata su Qwen3-TTS (Apache 2.0). Cindrime non è affiliata né sponsorizzata da Alibaba Cloud.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kInchiostro,
        appBar: AppBar(backgroundColor: Colors.transparent, title: Text('Crediti e licenze', style: serif(21))),
        body: Cosmo(scena: 'atlante', child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(firmaAllusive, style: serif(24)),
          const SizedBox(height: 8),
          const Text('Qui trovi gli autori e le licenze dei dati, dei modelli e della musica del gioco.',
              style: TextStyle(color: kSmorto, height: 1.4)),
          const SizedBox(height: 12),
          for (final (titolo, testo) in voci)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Pannello(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.auto_awesome_rounded, color: kOro, size: 15),
                    const SizedBox(width: 7),
                    Expanded(child: Text(titolo, style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w800))),
                  ]),
                  const SizedBox(height: 5),
                  Text(testo, style: const TextStyle(color: kTesto, height: 1.4)),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () async {
              final v = await VersioneApp.installata;
              if (!context.mounted) return;
              showLicensePage(context: context, applicationName: 'Allusive', applicationVersion: v?.completa, applicationLegalese: firmaAllusive);
            },
            child: const Text('Licenze dei componenti dell\'app'),
          ),
        ])),
      );
}
