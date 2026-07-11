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

  testWidgets('boots to the writing ritual', (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('A letter to future you'), findsOneWidget);
    expect(find.text('Dear future me,'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Seal this letter'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Seal this letter'), findsOneWidget);
  });

  testWidgets('seal button wakes up only once there are words',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, 'Seal this letter');
    await tester.scrollUntilVisible(find.text('Seal this letter'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.enterText(
        find.byType(TextField).first, 'Dear future me, keep going.');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('sealed shelf shows transit and warm letters, no body text',
      (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 10));
    await store.seal(
      kind: SealKind.date,
      body: 'the secret body',
      deliverOn: DateTime(2027, 7, 10),
      envelopeNote: 'for the anniversary',
    );
    await store.seal(
      kind: SealKind.warm,
      body: 'another secret',
      condition: 'you want to quit',
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    expect(find.text('for the anniversary'), findsOneWidget);
    expect(find.text('Open when you want to quit'), findsOneWidget);
    // The seal holds: no body text anywhere on the shelf.
    expect(find.textContaining('secret'), findsNothing);
  });

  testWidgets('arrived letter opens through the ceremony and lands in the '
      'archive', (tester) async {
    final store = await freshStore(now: () => DateTime(2027, 7, 11));
    await store.seal(
      kind: SealKind.date,
      body: 'Hello from a year ago.',
      deliverOn: DateTime(2027, 7, 10),
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // The arrival ceremony plays first — and ends with the letter out of
    // its envelope, unfolded, its words already in your hands.
    expect(find.text('It found you.'), findsOneWidget);
    expect(find.text('Hello from a year ago.'), findsWidgets);
    expect(store.opened, hasLength(1));

    await tester.tap(find.text('Read it ✳'));
    await tester.pumpAndSettle();

    // The letter page shows the body at last.
    expect(find.text('Hello from a year ago.'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello from a year ago.'), findsOneWidget);
  });

  testWidgets('warm letter asks before opening', (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 10));
    await store.seal(
      kind: SealKind.warm,
      body: 'It passes. It always has.',
      condition: 'you can\'t sleep',
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open when you can\'t sleep'));
    await tester.pumpAndSettle();
    expect(find.text('Is today one of those days?'), findsOneWidget);

    // "Not today" keeps the seal.
    await tester.tap(find.text('Not today'));
    await tester.pumpAndSettle();
    expect(store.waiting, hasLength(1));
    expect(find.text('It passes. It always has.'), findsNothing);
  });

  testWidgets('holding an envelope offers to let that letter go',
      (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 10));
    await store.seal(
      kind: SealKind.date,
      body: 'test letter',
      deliverOn: DateTime(2027, 7, 10),
      envelopeNote: 'a test run',
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('a test run'));
    await tester.pumpAndSettle();
    expect(find.text('Let this letter go?'), findsOneWidget);

    // "Keep it" changes nothing.
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(store.letters, hasLength(1));

    await tester.longPress(find.text('a test run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Let it go'));
    await tester.pumpAndSettle();
    expect(store.letters, isEmpty);
    expect(find.textContaining('Nothing sealed yet.'), findsOneWidget);
  });

  testWidgets('start fresh clears every letter, sealed and opened alike',
      (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 10));
    await store.seal(
      kind: SealKind.date,
      body: 'still traveling',
      deliverOn: DateTime(2027, 7, 10),
    );
    final w = await store.seal(
      kind: SealKind.warm,
      body: 'already read',
      condition: 'you want to quit',
    );
    await store.open(w.id);

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Start fresh'));
    await tester.pumpAndSettle();
    expect(find.text('Start fresh?'), findsOneWidget);
    expect(find.textContaining('no undo'), findsOneWidget);

    await tester.tap(find.text('Start fresh').last);
    await tester.pumpAndSettle();
    expect(store.letters, isEmpty);
    expect(find.textContaining('Nothing sealed yet.'), findsOneWidget);
    // With nothing left, the sweep hides — nothing to start fresh from.
    expect(find.byTooltip('Start fresh'), findsNothing);
  });

  testWidgets('an opened letter can be let go from the archive',
      (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 10));
    final w = await store.seal(
      kind: SealKind.warm,
      body: 'read and released',
      condition: 'you can\'t sleep',
    );
    await store.open(w.id);

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();

    await tester.longPress(find.textContaining('read and released'));
    await tester.pumpAndSettle();
    expect(find.textContaining('leaves the archive'), findsOneWidget);
    await tester.tap(find.text('Let it go'));
    await tester.pumpAndSettle();
    expect(store.letters, isEmpty);
    expect(find.textContaining('None yet'), findsOneWidget);
  });
}
