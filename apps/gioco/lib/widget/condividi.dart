import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Apre il pannello «Condividi» del telefono. Su iPhone/iPad serve sapere da dove parte
/// (sharePositionOrigin), altrimenti il pannello non si apre. Se qualcosa va storto,
/// il testo viene copiato e lo si può incollare dove si vuole.
Future<void> condividi(BuildContext context, String testo, {Future<Uint8List> Function()? immagine}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origine = box == null || !box.hasSize ? const Rect.fromLTWH(0, 0, 1, 1) : box.localToGlobal(Offset.zero) & box.size;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (immagine != null) {
    try {
      final png = XFile.fromData(await immagine(), mimeType: 'image/png', name: 'Allusive.png');
      await Share.shareXFiles([png], fileNameOverrides: ['Allusive.png'], text: testo, sharePositionOrigin: origine);
      return;
    } catch (_) { /* Il canale testuale resta disponibile anche senza allegati. */ }
  }
  try {
    await Share.share(testo, sharePositionOrigin: origine);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: testo));
    messenger?.showSnackBar(const SnackBar(content: Text('Testo copiato: incollalo dove vuoi')));
  }
}
