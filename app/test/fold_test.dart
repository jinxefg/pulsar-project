import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/models/models.dart';
import 'package:pulsar/store/storage.dart';
import 'package:pulsar/store/store.dart';
import 'package:pulsar/main.dart';
import 'package:pulsar/ui/fold.dart';
import 'package:pulsar/ui/stationery.dart';

void main() {
  Widget host(double fold) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: TrifoldSheet(
              fold: fold,
              width: 232,
              height: 312,
              seed: 9,
              child: MiniLetterFace(
                  date: DateTime(2026, 7, 11), body: 'the words'),
            ),
          ),
        ),
      );

  List<PaperPainter> papers(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((w) => w.painter)
      .whereType<PaperPainter>()
      .toList();

  testWidgets('flat, the sheet shows its written face on ornate paper',
      (tester) async {
    await tester.pumpWidget(host(0));
    // Three band slices, each a cut of the same ornate sheet — no backs.
    final p = papers(tester);
    expect(p.where((x) => x.ornate), hasLength(3));
    expect(p.where((x) => !x.ornate), isEmpty);
    expect(find.text('the words'), findsWidgets);
  });

  testWidgets('folded, both flaps have turned to show the paper\'s back',
      (tester) async {
    await tester.pumpWidget(host(1));
    final p = papers(tester);
    // The middle band still faces up; the two flaps show plain backs.
    expect(p.where((x) => x.ornate), hasLength(1));
    expect(p.where((x) => !x.ornate), hasLength(2));
  });

  testWidgets('half-folded: the bottom flap is past vertical, the top not yet',
      (tester) async {
    await tester.pumpWidget(host(0.5));
    final p = papers(tester);
    expect(p.where((x) => !x.ornate), hasLength(1));
  });

  testWidgets('sealing folds the letter into the envelope before it flies',
      (tester) async {
    final store = PulsarStore(InMemoryStorage());
    await store.load();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField).first, 'Fold me gently.');
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Seal this letter'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seal this letter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In a month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seal it'));

    // Mid-fold: the letter is on-screen, folding — its words visible on
    // the ceremony sheet (the write screen behind the route is offstage).
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(TrifoldSheet), findsOneWidget);
    // The face is built once per band slice, so the words appear in
    // several offstage-clipped copies — what matters is they're there.
    expect(find.text('Fold me gently.'), findsWidgets);

    // Done: the letter is inside the envelope and gone to the sky —
    // nothing left to read.
    await tester.pumpAndSettle();
    expect(find.byType(TrifoldSheet), findsNothing);
    expect(find.text('Fold me gently.'), findsNothing);
    expect(find.text('Sealed.'), findsOneWidget);
  });

  testWidgets('opening ends with the letter unfolded, out of its envelope',
      (tester) async {
    final store = PulsarStore(InMemoryStorage());
    store.now = () => DateTime(2027, 7, 11);
    await store.load();
    await store.seal(
      kind: SealKind.date,
      body: 'out into the light',
      deliverOn: DateTime(2027, 7, 10),
    );
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Done state: the sheet is out and flat, words readable, over a
    // stood-down envelope.
    expect(find.byType(TrifoldSheet), findsOneWidget);
    expect(find.text('out into the light'), findsWidgets);
    expect(find.text('It found you.'), findsOneWidget);
  });
}
