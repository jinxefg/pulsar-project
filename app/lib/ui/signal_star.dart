import 'package:flutter/widgets.dart';

/// The letter's glyph: a tiny four-point sparkle — a twinkle, the shape a
/// star makes in the eye. Chosen deliberately over the alternatives: five
/// points reads as a rating (or a pentagram), six as the Star of David,
/// eight as a compass rose or the Star of Ishtar. Four concave points
/// belongs to nobody but the night.
Path signalStarPath(Offset center, double r, {double waist = 0.32}) {
  final w = r * waist;
  final c = center;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + w, c.dy - w, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + w, c.dy + w, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - w, c.dy + w, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - w, c.dy - w, c.dx, c.dy - r)
    ..close();
}

/// Draws the sparkle with a soft gold bloom behind it — how the letter
/// appears anywhere it travels as light.
void drawSignalStar(
  Canvas canvas,
  Offset center,
  double r,
  Color color, {
  double glow = 0.3,
}) {
  if (glow > 0) {
    canvas.drawPath(
      signalStarPath(center, r * 1.45),
      Paint()
        ..color = color.withValues(alpha: glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }
  canvas.drawPath(signalStarPath(center, r), Paint()..color = color);
}

/// The sparkle as a widget — for places that stamp it into layout
/// (the wax seal) rather than paint it on a canvas.
class SignalStar extends StatelessWidget {
  const SignalStar({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SignalStarPainter(color),
    );
  }
}

class _SignalStarPainter extends CustomPainter {
  const _SignalStarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      signalStarPath(size.center(Offset.zero), size.shortestSide / 2),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SignalStarPainter old) => old.color != color;
}
