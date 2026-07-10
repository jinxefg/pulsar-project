import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// True under `flutter test`. Ambient animations (twinkle, pulse rings)
/// hold still there so pumpAndSettle can settle; the real app breathes.
/// Release builds never run under the test binding, so they short-circuit
/// before the runtimeType check (whose name may be minified on web).
bool get kStillMotion {
  if (kReleaseMode) return false;
  return WidgetsBinding.instance.runtimeType.toString().contains('Test');
}

/// Tiny xorshift32 — same seed, same sky, on every platform and every build.
/// (Dart's hashCode is not cross-platform stable; this is.)
class SkyRandom {
  SkyRandom(int seed) : _s = seed == 0 ? 0x9E3779B9 : seed & 0xFFFFFFFF;

  int _s;

  /// Uniform in [0, 1).
  double next() {
    var x = _s;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _s = x;
    return (x & 0xFFFFFF) / 0x1000000;
  }
}

class Star {
  const Star({
    required this.x,
    required this.y,
    required this.radius,
    required this.baseAlpha,
    required this.twinklePhase,
    required this.twinkleAmp,
    required this.gold,
  });

  /// Position as fractions of the canvas.
  final double x, y;
  final double radius;
  final double baseAlpha;
  final double twinklePhase;

  /// 0 for steady stars; a minority twinkle.
  final double twinkleAmp;

  /// A few stars carry the signal color.
  final bool gold;
}

List<Star> makeStars({required int seed, int count = 110}) {
  final r = SkyRandom(seed);
  return List.generate(count, (i) {
    final twinkles = r.next() < 0.35;
    return Star(
      x: r.next(),
      y: r.next(),
      radius: 0.4 + r.next() * 1.1,
      baseAlpha: 0.18 + r.next() * 0.45,
      twinklePhase: r.next() * 2 * math.pi,
      twinkleAmp: twinkles ? 0.20 + r.next() * 0.30 : 0.0,
      gold: i % 17 == 0,
    );
  });
}

/// The night behind every screen: a deep gradient and a seeded starfield
/// with a slow twinkle. Wrap a transparent Scaffold in it.
class NightSky extends StatefulWidget {
  const NightSky({super.key, required this.child, this.seed = 7});

  final Widget child;
  final int seed;

  @override
  State<NightSky> createState() => _NightSkyState();
}

class _NightSkyState extends State<NightSky>
    with SingleTickerProviderStateMixin {
  late final List<Star> _stars = makeStars(seed: widget.seed);
  AnimationController? _breath;

  @override
  void initState() {
    super.initState();
    if (!kStillMotion) {
      _breath = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 9),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _breath?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [PPalette.nightDeep, PPalette.night],
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _SkyPainter(_stars, _breath),
            size: Size.infinite,
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.stars, this.breath) : super(repaint: breath);

  final List<Star> stars;
  final Animation<double>? breath;

  @override
  void paint(Canvas canvas, Size size) {
    final t = breath?.value ?? 0.0;
    final paint = Paint();
    for (final s in stars) {
      final alpha = s.twinkleAmp == 0
          ? s.baseAlpha
          : (s.baseAlpha +
                  s.twinkleAmp * math.sin(2 * math.pi * t + s.twinklePhase))
              .clamp(0.05, 1.0)
              .toDouble();
      final color = s.gold ? PPalette.pulse : PPalette.starlight;
      paint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(
          Offset(s.x * size.width, s.y * size.height), s.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.stars != stars;
}
