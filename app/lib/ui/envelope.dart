import 'package:flutter/material.dart';

import '../theme.dart';
import 'stationery.dart';

/// The back of a cream envelope: the same stationery, folded — four flaps
/// meeting at one point, which is where the wax goes.
class EnvelopeBackPainter extends CustomPainter {
  const EnvelopeBackPainter({required this.seed, this.meetY = 0.54});

  final int seed;

  /// Where the flaps converge, as a fraction of the height.
  final double meetY;

  @override
  void paint(Canvas canvas, Size size) {
    paintPaper(canvas, size, seed);

    final c = Offset(size.width / 2, size.height * meetY);

    // The top flap lies over the side ones — a breath of shadow on its face.
    final flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(c.dx, c.dy)
      ..close();
    canvas.drawPath(
        flap, Paint()..color = PPalette.ink.withValues(alpha: 0.03));

    // Its edges cast the fold's shadow, then the crisp seam on top.
    final soft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = PPalette.ink.withValues(alpha: 0.035);
    final crisp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PPalette.ink.withValues(alpha: 0.10);
    // A kiss of gold along the top flap's edges — the same gilt as the
    // sheet inside, so envelope and paper read as one set.
    final gilt = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = PPalette.pulseInk.withValues(alpha: 0.14);
    for (final corner in [Offset.zero, Offset(size.width, 0)]) {
      canvas.drawLine(corner, c, soft);
      canvas.drawLine(corner, c, crisp);
      canvas.drawLine(corner, c, gilt);
    }

    // The bottom flap tucks under — quieter seams up from the low corners.
    final under = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PPalette.ink.withValues(alpha: 0.06);
    for (final corner in [
      Offset(0, size.height),
      Offset(size.width, size.height)
    ]) {
      canvas.drawLine(corner, c, under);
    }
  }

  @override
  bool shouldRepaint(EnvelopeBackPainter old) =>
      old.seed != seed || old.meetY != meetY;
}

/// The sealed letter as the ceremonies hold it: an envelope back with the
/// note written along its bottom, and the wax — whatever state the moment
/// has it in — sitting where the flaps meet. The wax slot lives outside
/// the paper's clip so a breaking seal's sparks can fly past its edge.
class CeremonyEnvelope extends StatelessWidget {
  const CeremonyEnvelope({
    super.key,
    required this.line,
    this.seal,
    this.seed = 5,
    this.glowAlpha = 0,
  });

  final String line;
  final Widget? seal;
  final int seed;
  final double glowAlpha;

  static const double width = 276;
  static const double height = 168;
  static const double _meetY = 0.54;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          if (glowAlpha > 0)
            BoxShadow(
              color: PPalette.pulse.withValues(alpha: glowAlpha),
              blurRadius: 40,
              spreadRadius: 4,
            ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: EnvelopeBackPainter(seed: seed, meetY: _meetY),
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 14,
            child: Text(
              line,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Lora',
                fontStyle: FontStyle.italic,
                fontSize: 14.5,
                color: PPalette.ink,
              ),
            ),
          ),
          if (seal != null)
            Align(
              alignment: const Alignment(0, 2 * _meetY - 1),
              child: seal,
            ),
        ],
      ),
    );
  }
}
