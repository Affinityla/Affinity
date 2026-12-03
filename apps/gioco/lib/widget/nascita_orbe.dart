import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../servizi/qualita_vfx.dart';
import '../tema.dart';

const _giro = math.pi * 2;
const _palette = [
  kOroChiaro,
  Color(0xFF96CFFF),
  Color(0xFFCAB6FF),
  Color(0xFFFFC899)
];
double _fase(double t, double inizio, double fine) {
  final u = ((t - inizio) / (fine - inizio)).clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}

Offset _polare(double angolo, double raggio) =>
    Offset(math.cos(angolo) * raggio, math.sin(angolo) * raggio);

// Coordinate dei tratti delle lettere. Gli stessi vertici guidano sia le stelle
// in volo sia le connessioni che restano leggibili quando l'orbe si ferma.
const _glifi = {
  'C': ['4030100003041444'],
  'L': ['000444'],
  'A': ['042044', '1232'],
  'S': ['4010010232433404'],
  'I': ['0040', '2024', '0444'],
  '1': ['022024', '1434'],
  'V': ['002440'],
};

class CieloSblocco {
  final gruppi = <List<Offset>>[];
  final centri = <Offset>[];
  final tratti = <List<Offset>>[];
  final lettere = <Offset>[];
  final polvere = <Offset>[];
  final int anelli;

  CieloSblocco(List<String> parole, QualitaVfx qualita)
      : anelli = switch (qualita) {
          QualitaVfx.eco => 4,
          QualitaVfx.standard => 8,
          _ => 13
        } {
    for (var i = 0; i < parole.length; i++) {
      final seed = parole[i]
          .codeUnits
          .fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);
      final rng = math.Random(seed);
      final angolo = (i / parole.length - .25) * _giro;
      centri.add(Offset(math.cos(angolo) * (1.22 + rng.nextDouble() * .17),
          math.sin(angolo) * (1.37 + rng.nextDouble() * .18)));
      gruppi.add([
        for (var j = 0; j < 5; j++)
          _polare(j * 2.4 + rng.nextDouble() * .6, .08 + rng.nextDouble() * .17)
      ]);
    }
    for (final (testo, y, scala) in [
      ('CLASSICA', -.27, .036),
      ('1V1', .045, .050)
    ]) {
      final larghezza = (testo.length * 5.5 - 1.5) * scala;
      for (var i = 0; i < testo.length; i++) {
        for (final linea in _glifi[testo[i]]!) {
          final punti = <Offset>[];
          for (var j = 0; j < linea.length; j += 2) {
            final p = Offset(
                (i * 5.5 + linea.codeUnitAt(j) - 48) * scala - larghezza / 2,
                y + (linea.codeUnitAt(j + 1) - 48) * scala * 1.32);
            punti.add(p);
            lettere.add(p);
          }
          tratti.add(punti);
        }
      }
    }
    final rng = math.Random(139);
    for (var i = 0; i < anelli * 8; i++) {
      polvere.add(Offset(rng.nextDouble() * 4 - 2, rng.nextDouble() * 7 - 3.5));
    }
  }
}

class NascitaOrbe extends CustomPainter {
  final Animation<double> tempo;
  final CieloSblocco cielo;
  final Offset centro;
  final double raggio;
  final _p = Paint()..strokeCap = StrokeCap.round;

  NascitaOrbe(this.tempo, this.cielo, this.centro, this.raggio)
      : super(repaint: tempo);

  void _linea(Canvas c, Offset a, Offset b, Color colore, double alpha,
      double spessore) {
    c.drawLine(
        a,
        b,
        _p
          ..color = colore.withValues(alpha: alpha)
          ..strokeWidth = spessore);
  }

  void _stella(Canvas c, Offset p, double r, Color colore,
      {bool raggi = false}) {
    c.drawCircle(p, r * 2.5, _p..color = colore.withValues(alpha: .16));
    c.drawCircle(p, r, _p..color = colore);
    if (raggi) {
      _linea(
          c, p - Offset(r * 3.8, 0), p + Offset(r * 3.8, 0), colore, .8, .006);
      _linea(
          c, p - Offset(0, r * 3.8), p + Offset(0, r * 3.8), colore, .8, .006);
    }
  }

  void _aura(Canvas c, double r, Color colore, double alpha) {
    if (r <= 0 || alpha <= 0) return;
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    final shader = RadialGradient(colors: [
      colore.withValues(alpha: alpha),
      colore.withValues(alpha: alpha * .38),
      colore.withValues(alpha: 0)
    ], stops: const [
      0,
      .34,
      1
    ]).createShader(rect);
    c.drawCircle(Offset.zero, r, Paint()..shader = shader);
  }

  Offset _orbita(double angolo, double r, double inclinazione) {
    final x = math.cos(angolo) * r, y = math.sin(angolo) * r * inclinazione;
    return Offset(x * .966 + y * .259, -x * .259 + y * .966);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (raggio <= 0) return;
    final t = tempo.value;
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(raggio);
    for (var i = 0; i < cielo.polvere.length; i++) {
      final p = cielo.polvere[i] * (1 + .08 * t);
      canvas.drawCircle(p, i % 9 == 0 ? .009 : .004,
          _p..color = _palette[i % 4].withValues(alpha: .54));
    }
    final raccogli = _fase(t, .105, .277);
    final scoppio = _fase(t, .277, .416);
    final gravita = _fase(t, .38, .69);
    final sfera = _fase(t, .61, .85);
    final arrivo = _fase(t, .29, .59);
    _aura(canvas, 1.6, kViola, .08 + .18 * arrivo);
    if (t < .45) {
      final lampo = _fase(t, .24, .285) * (1 - _fase(t, .285, .412));
      _aura(canvas, .3 + scoppio * 2.5, const Color(0xFFFFE6B9), lampo * .92);
      if (scoppio > 0 && scoppio < 1) {
        final luce = math.sin(math.pi * scoppio);
        for (var i = 0; i < cielo.anelli * 5; i++) {
          final a = i * 2.39996;
          final r = (.9 + i % 7 * .29) * scoppio;
          _linea(canvas, _polare(a, r * (.41 + scoppio * .32)), _polare(a, r),
              _palette[i % 4], luce * .8, i % 4 == 0 ? .022 : .008);
        }
        canvas.drawCircle(
            Offset.zero,
            2.65 * scoppio,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .018 * (1 - scoppio)
              ..color = kOroChiaro.withValues(alpha: 1 - scoppio));
      }
    }

    // Il disco lontano passa dietro l'orizzonte degli eventi, le scie vicine davanti.
    final rNucleo = (.09 + .65 * arrivo) * (1 - sfera) + sfera;
    final disco = _fase(t, .37, .52);
    if (disco > 0) _disco(canvas, t, disco, sfera, rNucleo, false);
    _costellazioni(canvas, t, raccogli, scoppio, gravita, sfera, false);
    if (arrivo > 0) {
      final rect = Rect.fromCircle(center: Offset.zero, radius: rNucleo);
      canvas.drawCircle(
          Offset.zero,
          rNucleo,
          Paint()
            ..shader = RadialGradient(colors: [
              Color.lerp(
                  const Color(0xFF03030A), const Color(0xD0141024), sfera)!,
              Color.lerp(
                  const Color(0xFF03030A), const Color(0x9E282044), sfera)!,
              Color.lerp(
                  const Color(0xFF37293F), const Color(0xC1785E97), sfera)!,
            ], stops: const [
              0,
              .83,
              1
            ]).createShader(rect)
            ..color = Colors.white.withValues(alpha: arrivo));
      for (final (spessore, a) in [(.084, .10), (.038, .28), (.012, .94)]) {
        canvas.drawCircle(
            Offset.zero,
            rNucleo,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = spessore
              ..color = kOroChiaro.withValues(alpha: a * arrivo));
      }
    }
    if (disco > 0) _disco(canvas, t, disco, sfera, rNucleo, true);
    _costellazioni(canvas, t, raccogli, scoppio, gravita, sfera, true);
    _titolo(canvas, t);
    canvas.restore();
  }

  void _disco(Canvas c, double t, double vis, double sfera, double nucleo,
      bool davanti) {
    c.save();
    c.rotate(-.262);
    final bordo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < cielo.anelli; i++) {
      final f = i / cielo.anelli;
      final r =
          nucleo * (1.38 + f * .98) * (1 - sfera) + (1.06 + f * .12) * sfera;
      final rect = Rect.fromLTRB(
          -r, -r * (.22 + .76 * sfera), r, r * (.22 + .76 * sfera));
      // La luce del disco retrostante si incurva attorno al nucleo.
      if (!davanti && sfera < 1) {
        final x = nucleo * (1.04 + .36 * f);
        final y = nucleo * (1.05 + .22 * f);
        final arco = Rect.fromLTRB(-x, -y, x, y);
        bordo
          ..color = Color.lerp(const Color(0xFFFFB77E), kOroChiaro, 1 - f)!
              .withValues(alpha: vis * (1 - sfera) * (.93 - f * .63))
          ..strokeWidth = .023 - .011 * f;
        c.drawArc(arco, math.pi + .15, math.pi - .28, false, bordo);
      }
      // Gli archi sfalsati lasciano visibili i filamenti del disco in rotazione.
      final ondulazione = .08 + .16 * math.sin(t * 19 + i);
      bordo
        ..color = _palette[i % 4].withValues(alpha: vis * (.55 - f * .31))
        ..strokeWidth = (.016 - f * .01) * (1 - sfera * .44);
      c.drawArc(rect, (davanti ? 0 : math.pi) + .25 + ondulazione,
          math.pi - .58, false, bordo);
    }
    c.restore();
  }

  void _costellazioni(Canvas c, double t, double unione, double onda,
      double gravita, double sfera, bool davanti) {
    for (var i = 0; i < cielo.gruppi.length; i++) {
      Offset? precedente;
      final origine = cielo.centri[i];
      final ritardo = (i * 7 % 10) * .005;
      for (var j = 0; j < cielo.gruppi[i].length; j++) {
        final indice = i * 5 + j;
        final angolo = origine.direction + j * .085 + .48 * unione;
        final spin =
            angolo + gravita * (2.9 + .55 * j) + _fase(t, .52, .87) * 4.7;
        final vicino = math.sin(spin) >= 0;
        if ((t < .38 ? false : vicino) != davanti) {
          precedente = null;
          continue;
        }
        final r = (1.28 + j * .21) * (1 - sfera) +
            (1.08 + .08 * math.sin(indice * 4.3)) * sfera;
        final nodo = cielo.gruppi[i][j];
        final scarto = _polare(nodo.direction + .56 * math.sin(indice * 2.4),
            .20 + (indice % 4) * .085);
        Offset frammento(double tempo) {
          final rottura =
              _fase(tempo, .032 + ritardo + j * .004, .115 + ritardo);
          final caduta = _fase(tempo, .116 + ritardo + j * .003, .277);
          final sciolto = origine + nodo + scarto * rottura;
          // Velocità tangenziale diversa per stella, stesso fuoco di attrazione.
          return _polare(
              sciolto.direction + caduta * (.76 + (indice % 5) * .20),
              sciolto.distance * (1 - caduta));
        }

        final partenza = t < .277 ? frammento(t) : Offset.zero;
        final espansa = _polare(angolo, onda * (1.65 + (indice % 7) * .15));
        final orbita = _orbita(spin, r, .27 + .69 * sfera);
        final p = Offset.lerp(partenza + espansa, orbita, gravita)!;
        final colore = _palette[i % 4];
        if (precedente != null && unione < 1) {
          final taglio = .032 + ritardo + j * .004;
          final crepa = _fase(t, taglio, taglio + .052);
          if (crepa < 1) {
            final lunghezza = .5 * (1 - crepa);
            _linea(c, precedente, Offset.lerp(precedente, p, lunghezza)!,
                colore, .85 * (1 - crepa), .012);
            _linea(c, p, Offset.lerp(p, precedente, lunghezza)!, colore,
                .85 * (1 - crepa), .012);
            if (crepa > 0) {
              final scheggia =
                  Offset.lerp(precedente, p, .5)! + scarto * (.26 * crepa);
              _stella(
                  c, scheggia, .018 * math.sin(math.pi * crepa), kOroChiaro);
            }
          }
        }
        precedente = p;
        if (unione > 0 && t < .277) {
          final scia = math.sin(unione * math.pi);
          final coda = frammento(t - .011);
          final mezzo = frammento(t - .005);
          _linea(c, coda, mezzo, colore, scia * .32, .012);
          _linea(c, mezzo, p, colore, scia * .80, .018);
        }
        if (gravita > 0 && sfera < 1) {
          final coda = _orbita(spin - .28 * gravita, r, .27 + .69 * sfera);
          _linea(c, Offset.lerp(partenza + espansa, coda, gravita)!, p, colore,
              gravita * (1 - sfera) * .72, .012);
        }
        _stella(c, p, j == 0 ? .023 : .013, colore, raggi: j == 0);
      }
    }
  }

  void _titolo(Canvas c, double t) {
    if (t < .70) return;
    final connessione = _fase(t, .83, .985);
    for (final tratto in cielo.tratti) {
      for (var j = 1; j < tratto.length; j++) {
        final a = tratto[j - 1], b = tratto[j];
        _linea(c, a, Offset.lerp(a, b, connessione)!, kOroChiaro, connessione,
            .018);
      }
    }
    for (var i = 0; i < cielo.lettere.length; i++) {
      final meta = cielo.lettere[i];
      final ritardo = (meta.dx + 1) * .039;
      final volo = _fase(t, .70 + ritardo, .89 + ritardo);
      if (volo == 0) continue;
      final angolo = i * 2.39996 + volo * 1.4;
      final punto = Offset.lerp(_orbita(angolo, 1.12, .95), meta, volo)!;
      _stella(c, punto, .011, kOroChiaro, raggi: i % 13 == 0);
    }
  }

  @override
  bool shouldRepaint(NascitaOrbe old) =>
      old.tempo != tempo ||
      old.cielo != cielo ||
      old.centro != centro ||
      old.raggio != raggio;
}

/// La stessa geometria che si disgrega all'inizio della sequenza di sblocco.
class MappaSolo extends StatelessWidget {
  final List<String> semi;
  final int completate;
  const MappaSolo({super.key, required this.semi, required this.completate});

  @override
  Widget build(BuildContext context) {
    final titolo = 'Costellazioni Solo · $completate/${semi.length}';
    return Column(children: [
      Text(titolo, textAlign: TextAlign.center, style: serif(17, color: kOroChiaro)),
      ExcludeSemantics(child: SizedBox(width: 188, height: 130,
        child: CustomPaint(painter: _MappaSolo(CieloSblocco(semi, QualitaVfx.eco), completate)))),
    ]);
  }
}

class _MappaSolo extends CustomPainter {
  final CieloSblocco cielo;
  final int completate;
  _MappaSolo(this.cielo, this.completate);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final r = math.min(size.width / 3.5, size.height / 3.8);
    final pennello = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < cielo.gruppi.length; i++) {
      final origine = centro + cielo.centri[i] * r;
      if (i >= completate) {
        canvas.drawCircle(origine, 2, pennello..color = kSmorto.withValues(alpha: .45));
        continue;
      }
      final colore = _palette[i % _palette.length];
      Offset? prima;
      for (final nodo in cielo.gruppi[i]) {
        final punto = origine + nodo * r;
        if (prima != null) canvas.drawLine(prima, punto, pennello..color = colore.withValues(alpha: .7));
        canvas.drawCircle(punto, i == completate - 1 ? 2 : 1.5, pennello..color = colore);
        prima = punto;
      }
    }
  }

  @override
  bool shouldRepaint(_MappaSolo old) => old.cielo != cielo || old.completate != completate;
}
