import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/main.dart';
import 'package:pulsar/models/models.dart';
import 'package:pulsar/store/storage.dart';
import 'package:pulsar/store/store.dart';

void main() {
  Future<PulsarStore> freshStore({DateTime Function()? now}) async {
    final store = PulsarStore(InMemoryStorage());
    if (now != null) store.now = now;
    await store.load();
    return store;
  }

  Future<void> writeAndPickSeal(WidgetTester tester, String body) async {
    await tester.enterText(find.byType(TextField).first, body);
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Seal this letter'), 200,
        scrollable: find.byType(Scrollable).first);
    // Let the scroll's ballistics settle — a tap mid-scroll is ignored.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seal this letter'));
    await tester.pumpAndSettle();
    expect(find.text('When should it find you?'), findsOneWidget);
  }

  testWidgets('sealing a date letter runs the full ceremony', (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    await writeAndPickSeal(tester, 'Dear future me, keep going.');
    await tester.tap(find.text('In a month'));
    await tester.pumpAndSettle();

    // The confirm step, on the night — nothing sealed yet.
    expect(find.text('Seal it?'), findsOneWidget);
    expect(find.textContaining('no peeking'), findsOneWidget);
    expect(store.letters, isEmpty);

    await tester.tap(find.text('Seal it'));
    await tester.pumpAndSettle();

    // The letter is sealed and the ceremony has played through.
    expect(store.letters, hasLength(1));
    expect(store.letters.single.kind, SealKind.date);
    expect(find.text('Sealed.'), findsOneWidget);
    expect(find.textContaining('days from now'), findsOneWidget);

    await tester.tap(find.text('Until then ✳'));
    await tester.pumpAndSettle();

    // Back at the desk with a fresh sheet of paper: the hint is showing
    // again, the sealed words are gone. (The screen header may be culled
    // by the lazy ListView after the earlier scroll — don't assert on it.)
    expect(find.text('Dear future me,'), findsOneWidget);
    expect(find.text('Dear future me, keep going.'), findsNothing);
  });

  testWidgets('keep writing backs out without sealing', (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    await writeAndPickSeal(tester, 'Not ready to let this one go.');
    await tester.tap(find.text('In a year'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keep writing'));
    await tester.pumpAndSettle();

    // Nothing sealed; the words are still on the paper.
    expect(store.letters, isEmpty);
    expect(find.text('Not ready to let this one go.'), findsOneWidget);
  });

  testWidgets('sealing a warm letter lands it on the open-when shelf',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    await writeAndPickSeal(tester, 'It passes. It always has.');
    await tester.tap(find.text('you want to quit'));
    await tester.pumpAndSettle();

    expect(find.textContaining('open when'), findsOneWidget);
    await tester.tap(find.text('Seal it'));
    await tester.pumpAndSettle();

    expect(store.waiting, hasLength(1));
    expect(find.text('Sealed.'), findsOneWidget);
    expect(find.textContaining('no clock on it'), findsOneWidget);
  });
}
