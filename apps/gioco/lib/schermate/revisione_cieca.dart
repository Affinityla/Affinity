import 'package:flutter/material.dart';
import '../tema.dart';

class RevisioneCieca extends StatefulWidget {
  final Map<String, dynamic> enigma;
  const RevisioneCieca({super.key, required this.enigma});
  @override
  State<RevisioneCieca> createState() => _RevisioneCiecaState();
}

class _RevisioneCiecaState extends State<RevisioneCieca> {
  final ipotesi = TextEditingController();
  int visibili = 1;
  bool conclusa = false;
  final proposte = <String>[];
  @override
  void dispose() {
    ipotesi.dispose();
    super.dispose();
  }

  void conserva() {
    final t = ipotesi.text.trim();
    if (t.isNotEmpty && !proposte.contains(t)) proposte.add(t);
    ipotesi.clear();
  }

  @override
  Widget build(BuildContext context) {
    final indizi = (widget.enigma['indizi'] as List? ?? [])
        .map((s) => s.toString())
        .toList();
    final parola = widget.enigma['parola'].toString();
    return Scaffold(
        body: Cosmo(
            scena: 'atlante',
            lettura: true,
            child: SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                const BackButton(),
                Expanded(child: Text('Prova alla cieca', style: serif(24)))
              ]),
              Pannello(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    for (var i = 0;
                        i <
                            (conclusa
                                ? indizi.length
                                : indizi.take(visibili).length);
                        i++)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Text('${i + 1}', style: serif(20)),
                          title: Text(indizi[i])),
                    if (!conclusa) ...[
                      TextField(
                          controller: ipotesi,
                          maxLength: 64,
                          decoration: const InputDecoration(
                              labelText: 'La tua ipotesi'),
                          onSubmitted: (_) => setState(conserva)),
                      if (visibili < indizi.length)
                        TextButton(
                            onPressed: () => setState(() {
                                  conserva();
                                  visibili++;
                                }),
                            child: const Text('Indizio successivo')),
                      PulsanteOro('Concludi e confronta',
                          onTap: () => setState(() {
                                conserva();
                                conclusa = true;
                              })),
                    ] else ...[
                      Text('Soluzione prevista · $parola', style: serif(20)),
                      if (proposte.isEmpty)
                        const Text('Nessuna ipotesi registrata.'),
                      for (final proposta in proposte)
                        ListTile(
                            title: Text(proposta),
                            subtitle: Text(
                                proposta.toLowerCase() == parola.toLowerCase()
                                    ? 'Coincide con la soluzione'
                                    : 'Possibile risposta alternativa'),
                            trailing: proposta.toLowerCase() ==
                                    parola.toLowerCase()
                                ? null
                                : IconButton(
                                    tooltip: 'Segnala ambiguità',
                                    icon: const Icon(Icons.flag_outlined),
                                    onPressed: () => Navigator.pop(context,
                                        'Anche «$proposta» soddisfa gli indizi. Aggiungere un dettaglio che la distingua da «$parola».'))),
                      TextButton(
                          onPressed: () => Navigator.pop(context, ''),
                          child: const Text('Torna alla revisione')),
                    ],
                  ])),
            ]))));
  }
}
