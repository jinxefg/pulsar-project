import 'package:flutter/material.dart';

import '../theme.dart';
import 'night_sky.dart';

/// The pulsar's signature: concentric signal rings expanding outward.
/// Repeats in the app; renders one still ring under `flutter test`.
class PulseRings extends StatefulWidget {
  const PulseRings({
    super.key,
    required this.size,
    this.color = PPalette.pulse,
    this.rings = 3,
    this.period = const Duration(milliseconds: 2600),
    this.child,
  });

  final double size;
  final Color color;
  final int rings;
  final Duration period;
  final Widget? child;

  @override
  State<PulseRings> createState() => _PulseRingsState();
}

class _PulseRingsState extends State<PulseRings>
    with SingleTickerProviderStateMixin {
  AnimationController? _tick;

  @override
  void initState() {
    super.initState();
    if (!kStillMotion) {
      _tick = AnimationController(vsync: this, duration: widget.period)
        ..repeat();
    }
  }

  @override
  void dispose() {
    _tick?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: CustomPaint(
        painter: _RingPainter(
          tick: _tick,
          color: widget.color,
          rings: widget.rings,
        ),
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.tick, required this.color, required this.rings})
      : super(repaint: tick);

  final Animation<double>? tick;
  final Color color;
  final int rings;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tick?.value ?? 0.45;
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < rings; i++) {
      final p = (t + i / rings) % 1.0;
      // Rings fade as they travel; never fully opaque, never abrupt.
      paint.color = color.withValues(alpha: (1 - p) * 0.45);
      canvas.drawCircle(center, 4 + p * (maxR - 4), paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.rings != rings;
}
