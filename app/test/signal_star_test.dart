import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/ui/signal_star.dart';

void main() {
  group('signalStarPath', () {
    const c = Offset(50, 50);
    const r = 10.0;
    final star = signalStarPath(c, r);

    test('spans exactly its radius in the four cardinal directions', () {
      final b = star.getBounds();
      expect(b.left, closeTo(c.dx - r, 0.01));
      expect(b.right, closeTo(c.dx + r, 0.01));
      expect(b.top, closeTo(c.dy - r, 0.01));
      expect(b.bottom, closeTo(c.dy + r, 0.01));
    });

    test('has four points: solid at the tips and center', () {
      expect(star.contains(c), isTrue);
      expect(star.contains(c.translate(0, -r * 0.92)), isTrue);
      expect(star.contains(c.translate(r * 0.92, 0)), isTrue);
      expect(star.contains(c.translate(0, r * 0.92)), isTrue);
      expect(star.contains(c.translate(-r * 0.92, 0)), isTrue);
    });

    test('waists in between — a sparkle, not a disc or a diamond', () {
      // A circle of radius r contains these; a straight-edged diamond
      // contains the nearer pair. The concave sparkle contains none —
      // its diagonal waist tops out near 0.41r.
      for (final d in [0.55, 0.45]) {
        expect(star.contains(c.translate(r * d, r * d)), isFalse);
        expect(star.contains(c.translate(-r * d, r * d)), isFalse);
        expect(star.contains(c.translate(r * d, -r * d)), isFalse);
        expect(star.contains(c.translate(-r * d, -r * d)), isFalse);
      }
    });
  });
}
