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
}
