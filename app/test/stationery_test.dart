import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/models/models.dart';
import 'package:pulsar/ui/envelope.dart';
import 'package:pulsar/ui/letter_page.dart';
import 'package:pulsar/ui/stationery.dart';

void main() {
  bool paperCreased(WidgetTester tester) {
    final paints = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((w) => w.painter is PaperPainter)
        .map((w) => w.painter as PaperPainter);
    expect(paints, isNotEmpty, reason: 'the sheet should be painted paper');
    return paints.any((p) => p.creased);
  }

  testWidgets('an opened letter reads on creased paper — it traveled folded',
      (tester) async {
    final letter = Letter(
      id: 'l1',
      kind: SealKind.date,
      body: 'Hello.',
      writtenAt: DateTime(2026, 1, 8),
      deliverOn: DateTime(2026, 7, 10),
      openedAt: DateTime(2026, 7, 10),
    );
    await tester.pumpWidget(MaterialApp(home: LetterPage(letter: letter)));
    await tester.pumpAndSettle();
    expect(paperCreased(tester), isTrue);
  });

  testWidgets('fresh stationery has no creases until it is folded',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Stationery(seed: 3, child: SizedBox(width: 200, height: 120)),
      ),
    ));
    expect(paperCreased(tester), isFalse);
  });

  testWidgets('a ceremony envelope paints the folded back and its note',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(child: CeremonyEnvelope(line: 'for the hard January')),
      ),
    ));
    expect(find.text('for the hard January'), findsOneWidget);
    final backs = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((w) => w.painter is EnvelopeBackPainter);
    expect(backs, hasLength(1));
  });

  testWidgets('a sheet of stationery is ornate and deckled — fine paper',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Stationery(seed: 3, child: SizedBox(width: 300, height: 260)),
      ),
    ));
    final paper = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<PaperPainter>()
        .single;
    expect(paper.ornate, isTrue,
        reason: 'the writing sheet carries the gold rules + watermark');
    expect(paper.deckled, isTrue,
        reason: 'the writing sheet has a gilt deckled edge');
  });

  testWidgets('the letterhead masthead sits on the fresh sheet',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Stationery(
          seed: 3,
          child: Column(children: [Letterhead(), SizedBox(height: 60)]),
        ),
      ),
    ));
    expect(find.byType(Letterhead), findsOneWidget);
  });

  testWidgets('an opened letter reads under the letterhead too',
      (tester) async {
    final letter = Letter(
      id: 'l2',
      kind: SealKind.date,
      body: 'Hold on.',
      writtenAt: DateTime(2026, 1, 8),
      deliverOn: DateTime(2026, 7, 10),
      openedAt: DateTime(2026, 7, 10),
    );
    await tester.pumpWidget(MaterialApp(home: LetterPage(letter: letter)));
    await tester.pumpAndSettle();
    expect(find.byType(Letterhead), findsOneWidget);
  });

  group('deckledPath', () {
    const size = Size(300, 220);

    test('stays on the sheet — inward-only, bounded wander', () {
      final bounds = deckledPath(size, 42).getBounds();
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.top, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(size.width));
      expect(bounds.bottom, lessThanOrEqualTo(size.height));
      // The tear wanders, but never deeper than the deckle amplitude.
      expect(bounds.left, lessThanOrEqualTo(4));
      expect(bounds.top, lessThanOrEqualTo(4));
      expect(bounds.right, greaterThanOrEqualTo(size.width - 4));
      expect(bounds.bottom, greaterThanOrEqualTo(size.height - 4));
    });

    test('is deterministic per seed — a sheet always tears the same', () {
      final a = deckledPath(size, 7);
      final b = deckledPath(size, 7);
      expect(a.computeMetrics().single.length,
          b.computeMetrics().single.length);
      expect(a.getBounds(), b.getBounds());
    });

    test('two sheets tear differently', () {
      final a = deckledPath(size, 7).computeMetrics().single.length;
      final b = deckledPath(size, 8).computeMetrics().single.length;
      expect(a, isNot(equals(b)));
    });

    test('the interior is solid paper — the clip only nibbles the edge', () {
      final path = deckledPath(size, 42);
      for (final p in const [
        Offset(150, 110),
        Offset(10, 10),
        Offset(290, 210),
        Offset(150, 6),
        Offset(6, 110),
      ]) {
        expect(path.contains(p), isTrue, reason: '$p should be on the sheet');
      }
    });
  });
}
