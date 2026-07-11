import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Paints a sheet of the app's stationery: light falling from the top of
/// the page, a fiber grain seeded so each sheet keeps its own, and — for
/// letters that traveled folded inside an envelope — the two crease lines
/// of a trifold. A letter being written has no creases; it hasn't been
/// folded yet.
void paintPaper(Canvas canvas, Size size, int seed, {bool creased = false}) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [PPalette.paperLit, PPalette.paper, PPalette.paperShade],
        [0.0, 0.45, 1.0],
      ),
  );

  final rng = math.Random(seed);
  final area = size.width * size.height;
  final n = (area / 900).clamp(24, 160).toInt();

  // Flecks of pulp, most too faint to name.
  final fleck = Paint();
  for (var i = 0; i < n; i++) {
    fleck.color =
        PPalette.ink.withValues(alpha: 0.015 + rng.nextDouble() * 0.03);
    canvas.drawCircle(
      Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
      0.3 + rng.nextDouble() * 0.6,
      fleck,
    );
  }
  // A few pale ones catching the light.
  for (var i = 0; i < n ~/ 6; i++) {
    fleck.color = Colors.white.withValues(alpha: 0.35 + rng.nextDouble() * 0.2);
    canvas.drawCircle(
      Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
      0.3 + rng.nextDouble() * 0.5,
      fleck,
    );
  }
  // Short fibers, lying whichever way they dried.
  final fiber = Paint()..strokeWidth = 0.5;
  for (var i = 0; i < n ~/ 5; i++) {
    final p = Offset(
        rng.nextDouble() * size.width, rng.nextDouble() * size.height);
    final a = rng.nextDouble() * math.pi;
    fiber.color =
        PPalette.ink.withValues(alpha: 0.02 + rng.nextDouble() * 0.025);
    canvas.drawLine(
      p,
      p + Offset(math.cos(a), math.sin(a)) * (2.5 + rng.nextDouble() * 5),
      fiber,
    );
  }

  if (creased) {
    // A trifold: shadow above each fold, a thread of light below it.
    for (final f in const [0.345, 0.66]) {
      final y = size.height * f;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = PPalette.ink.withValues(alpha: 0.055)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        Offset(0, y + 1),
        Offset(size.width, y + 1),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
    }
  }
}

class PaperPainter extends CustomPainter {
  const PaperPainter({required this.seed, this.creased = false});

  final int seed;
  final bool creased;

  @override
  void paint(Canvas canvas, Size size) =>
      paintPaper(canvas, size, seed, creased: creased);

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.seed != seed || old.creased != creased;
}

/// A sheet of stationery floating above the night: painted paper, soft
/// drop shadow, a breath of the signal's gold around it.
class Stationery extends StatelessWidget {
  const Stationery({
    super.key,
    required this.child,
    this.seed = 1,
    this.creased = false,
    this.padding = EdgeInsets.zero,
    this.radius = 18,
    this.glowAlpha = 0.07,
  });

  final Widget child;
  final int seed;
  final bool creased;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double glowAlpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
          if (glowAlpha > 0)
            BoxShadow(
              color: PPalette.pulse.withValues(alpha: glowAlpha),
              blurRadius: 48,
              spreadRadius: 6,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: PaperPainter(seed: seed, creased: creased),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
