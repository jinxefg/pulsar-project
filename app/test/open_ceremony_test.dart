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

  testWidgets('opening an arrived letter plays the full arrival',
      (tester) async {
    // Sealed in July, opened in January — the ceremony names the crossing.
    var today = DateTime(2026, 7, 10);
    final store = await freshStore(now: () => today);
    await store.seal(
      kind: SealKind.date,
      body: 'the sealed words',
      deliverOn: DateTime(2027, 1, 10),
      envelopeNote: 'for the hard January',
    );
    today = DateTime(2027, 1, 10);

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(milliseconds: 500));

    // Mid-ceremony: opened is committed, the body is still nowhere.
    expect(store.opened, hasLength(1));
    expect(find.text('the sealed words'), findsNothing);

    // Mid seal-break: the envelope landed with its note, but the words
    // only exist once the paper has left it. (Two pumps: the ceremony's
    // clock starts a frame after the commit, so give it its first tick.)
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('for the hard January'), findsWidgets);
    expect(find.text('the sealed words'), findsNothing);

    await tester.pumpAndSettle();

    // The arrival names the journey, and the letter itself came out and
    // unfolded — the emptied envelope has bowed out of the moment.
    expect(find.text('It found you.'), findsOneWidget);
    expect(find.textContaining('crossing the dark'), findsOneWidget);
    expect(find.text('for the hard January'), findsNothing);
    expect(find.text('the sealed words'), findsWidgets);

    await tester.tap(find.text('Read it ✳'));
    await tester.pumpAndSettle();
    expect(find.text('the sealed words'), findsOneWidget);
    expect(find.textContaining('184 days in transit'), findsOneWidget);
  });

  testWidgets('a tap mid-arrival skips to the end', (tester) async {
    final store = await freshStore(now: () => DateTime(2027, 7, 11));
    await store.seal(
      kind: SealKind.date,
      body: 'patience is optional',
      deliverOn: DateTime(2027, 7, 10),
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    // Past the route fade (350ms) but well before the ceremony's end. The
    // second pump lets the navigator drop its during-transition pointer
    // shield, so the skip tap can land.
    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Read it ✳'), findsNothing);

    // Tap anywhere on the night: the ceremony jumps to done.
    await tester.tapAt(tester.getCenter(find.byType(PulsarApp)));
    await tester.pump();
    expect(find.text('Read it ✳'), findsOneWidget);

    // And a second tap reads.
    await tester.tapAt(tester.getCenter(find.byType(PulsarApp)));
    await tester.pumpAndSettle();
    expect(find.text('patience is optional'), findsOneWidget);
  });

  testWidgets('warm letters confirm on the night, and Not today keeps the '
      'seal', (tester) async {
    var today = DateTime(2026, 7, 10);
    final store = await freshStore(now: () => today);
    await store.seal(
      kind: SealKind.warm,
      body: 'It passes. It always has.',
      condition: 'you can\'t sleep',
    );
    today = DateTime(2026, 7, 20);

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open when you can\'t sleep'));
    await tester.pumpAndSettle();

    // The guard, on the ceremony night — no dialog chrome, seal intact.
    expect(find.text('Is today one of those days?'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(store.waiting, hasLength(1));

    await tester.tap(find.text('Not today'));
    await tester.pumpAndSettle();
    expect(store.waiting, hasLength(1));
    expect(find.text('It passes. It always has.'), findsNothing);

    // Back in, and through: the arrival plays with the waited-for copy.
    await tester.tap(find.text('Open when you can\'t sleep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open it'));
    await tester.pumpAndSettle();

    expect(find.text('It found you.'), findsOneWidget);
    expect(find.textContaining('It waited 10 days for this'), findsOneWidget);
    expect(store.opened, hasLength(1));

    await tester.tap(find.text('Read it ✳'));
    await tester.pumpAndSettle();
    expect(find.text('It passes. It always has.'), findsOneWidget);
  });

  testWidgets('backing out mid-ceremony still counts as opened',
      (tester) async {
    final store = await freshStore(now: () => DateTime(2027, 7, 11));
    await store.seal(
      kind: SealKind.date,
      body: 'you left before the end',
      deliverOn: DateTime(2027, 7, 10),
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(milliseconds: 400));

    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await tester.pumpAndSettle();

    // Honest state: the seal broke when the arrival began. The letter is
    // opened, waiting in the archive, and the arrived shelf is empty.
    expect(store.opened, hasLength(1));
    expect(store.arrived, isEmpty);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('you left before the end'), findsOneWidget);
  });

  testWidgets('a same-day arrival gets its own line', (tester) async {
    final store = await freshStore(now: () => DateTime(2026, 7, 11));
    await store.seal(
      kind: SealKind.date,
      body: 'no time at all',
      deliverOn: DateTime(2026, 7, 11),
    );

    await tester.pumpWidget(PulsarApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('it found you the same day'), findsOneWidget);
  });
}
