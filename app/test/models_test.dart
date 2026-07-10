import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/models/models.dart';

void main() {
  Letter dateLetter({DateTime? deliverOn, DateTime? openedAt}) => Letter(
        id: 'l1',
        kind: SealKind.date,
        body: 'Dear future me, hold the line.',
        writtenAt: DateTime(2026, 7, 10, 14, 30),
        deliverOn: deliverOn ?? DateTime(2027, 1, 1),
        openedAt: openedAt,
      );

  Letter warmLetter({DateTime? openedAt}) => Letter(
        id: 'w1',
        kind: SealKind.warm,
        body: 'You have been here before and you got out.',
        writtenAt: DateTime(2026, 7, 10),
        condition: 'you can\'t sleep',
        openedAt: openedAt,
      );

  group('letter state', () {
    test('date letter is in transit before its day', () {
      expect(dateLetter().stateOn(DateTime(2026, 12, 31, 23, 59)),
          LetterState.inTransit);
    });

    test('date letter arrives the moment its day starts', () {
      expect(dateLetter().stateOn(DateTime(2027, 1, 1, 0, 0)),
          LetterState.arrived);
    });

    test('date letter stays arrived after its day until opened', () {
      expect(
          dateLetter().stateOn(DateTime(2027, 6, 15)), LetterState.arrived);
    });

    test('warm letter waits regardless of date', () {
      expect(warmLetter().stateOn(DateTime(2026, 7, 10)), LetterState.waiting);
      expect(warmLetter().stateOn(DateTime(2036, 7, 10)), LetterState.waiting);
    });

    test('opened wins over everything', () {
      expect(
          dateLetter(openedAt: DateTime(2027, 1, 2))
              .stateOn(DateTime(2027, 3, 1)),
          LetterState.opened);
      expect(
          warmLetter(openedAt: DateTime(2026, 8, 1))
              .stateOn(DateTime(2026, 9, 1)),
          LetterState.opened);
    });
  });

  group('json', () {
    test('date letter roundtrips', () {
      final l = dateLetter(openedAt: DateTime(2027, 1, 3, 9, 15));
      final back = Letter.fromJson(l.toJson());
      expect(back.id, l.id);
      expect(back.kind, SealKind.date);
      expect(back.body, l.body);
      expect(back.writtenAt, l.writtenAt);
      expect(back.deliverOn, l.deliverOn);
      expect(back.openedAt, l.openedAt);
      expect(back.condition, isNull);
    });

    test('warm letter roundtrips', () {
      final back = Letter.fromJson(warmLetter().toJson());
      expect(back.kind, SealKind.warm);
      expect(back.condition, 'you can\'t sleep');
      expect(back.deliverOn, isNull);
      expect(back.openedAt, isNull);
    });

    test('unknown seal kind falls back to date', () {
      expect(sealKindFrom('sparkle'), SealKind.date);
      expect(sealKindFrom(null), SealKind.date);
    });
  });

  test('ids are unique', () {
    final seen = <String>{};
    for (var i = 0; i < 500; i++) {
      expect(seen.add(newId()), isTrue);
    }
  });
}
