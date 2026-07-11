import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/theme.dart';
import 'package:pulsar/ui/night_sky.dart';

void main() {
  group('the sky is deterministic', () {
    test('same seed, same stars', () {
      final a = makeStars(seed: 7);
      final b = makeStars(seed: 7);
      expect(a.length, b.length);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].x, b[i].x);
        expect(a[i].y, b[i].y);
        expect(a[i].radius, b[i].radius);
        expect(a[i].twinkleAmp, b[i].twinkleAmp);
      }
    });

    test('different seeds, different skies', () {
      final a = makeStars(seed: 7);
      final b = makeStars(seed: 11);
      expect(
        List.generate(a.length, (i) => a[i].x == b[i].x).every((same) => same),
        isFalse,
      );
    });

    test('star positions stay on the canvas', () {
      for (final s in makeStars(seed: 3, count: 500)) {
        expect(s.x, inInclusiveRange(0, 1));
        expect(s.y, inInclusiveRange(0, 1));
        expect(s.baseAlpha, inInclusiveRange(0, 1));
      }
    });
  });

  group('transit progress', () {
    final written = DateTime(2026, 7, 1);
    final deliverOn = DateTime(2026, 7, 11);

    test('halfway through a ten-day journey', () {
      expect(transitProgress(written, deliverOn, DateTime(2026, 7, 6)), 0.5);
    });

    test('just sealed', () {
      expect(transitProgress(written, deliverOn, written), 0);
    });

    test('arrival day and beyond clamp to done', () {
      expect(transitProgress(written, deliverOn, deliverOn), 1);
      expect(transitProgress(written, deliverOn, DateTime(2027, 1, 1)), 1);
    });

    test('clock skew before the seal clamps to zero', () {
      expect(transitProgress(written, deliverOn, DateTime(2026, 6, 20)), 0);
    });

    test('same-day delivery counts as a whole journey', () {
      expect(transitProgress(written, written, written), 1);
    });
  });

  group('days between', () {
    test('a span across a DST change still counts whole calendar days', () {
      // In a DST timezone the local difference is 183 days 23 hours, and
      // inDays used to floor it to 183. Jan 8 → Jul 11 is 184 days.
      expect(daysBetween(DateTime(2026, 1, 8), DateTime(2026, 7, 11)), 184);
      // And the fall-back direction can't overcount either.
      expect(daysBetween(DateTime(2026, 7, 11), DateTime(2027, 1, 8)), 181);
    });

    test('clock-of-day never changes the count', () {
      expect(
          daysBetween(
              DateTime(2026, 7, 10, 23, 59), DateTime(2026, 7, 11, 0, 1)),
          1);
    });
  });
}
