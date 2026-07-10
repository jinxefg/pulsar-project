import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/models/models.dart';
import 'package:pulsar/store/storage.dart';
import 'package:pulsar/store/store.dart';

void main() {
  test('seal → persist → reload keeps the letter sealed', () async {
    final storage = InMemoryStorage();
    final store = PulsarStore(storage);
    store.now = () => DateTime(2026, 7, 10);
    await store.load();

    await store.seal(
      kind: SealKind.date,
      body: 'See you in six months.',
      deliverOn: DateTime(2027, 1, 10),
      envelopeNote: '  ',
    );

    final reloaded = PulsarStore(storage);
    reloaded.now = () => DateTime(2026, 7, 11);
    await reloaded.load();
    expect(reloaded.letters, hasLength(1));
    expect(reloaded.inTransit, hasLength(1));
    expect(reloaded.arrived, isEmpty);
    expect(reloaded.opened, isEmpty);
    // Blank envelope notes are dropped, not stored as whitespace.
    expect(reloaded.letters.single.envelopeNote, isNull);
  });

  test('a letter crosses shelves as the clock moves — no mutation needed',
      () async {
    final store = PulsarStore(InMemoryStorage());
    var today = DateTime(2026, 7, 10);
    store.now = () => today;
    await store.load();

    await store.seal(
      kind: SealKind.date,
      body: 'Happy new year.',
      deliverOn: DateTime(2027, 1, 1),
    );
    expect(store.inTransit, hasLength(1));
    expect(store.arrived, isEmpty);

    today = DateTime(2027, 1, 1);
    expect(store.inTransit, isEmpty);
    expect(store.arrived, hasLength(1));
  });

  test('open moves a letter to the archive and is idempotent', () async {
    final store = PulsarStore(InMemoryStorage());
    store.now = () => DateTime(2027, 2, 1);
    await store.load();

    final l = await store.seal(
      kind: SealKind.date,
      body: 'Hello.',
      deliverOn: DateTime(2027, 1, 1),
    );
    expect(store.arrived, hasLength(1));

    await store.open(l.id);
    expect(store.arrived, isEmpty);
    expect(store.opened, hasLength(1));
    final openedAt = l.openedAt;

    await store.open(l.id);
    expect(l.openedAt, openedAt, reason: 'an opened letter never re-opens');
  });

  test('warm letters wait on their own shelf until opened', () async {
    final store = PulsarStore(InMemoryStorage());
    store.now = () => DateTime(2026, 7, 10);
    await store.load();

    final w = await store.seal(
      kind: SealKind.warm,
      body: 'Breathe.',
      condition: 'you can\'t sleep',
    );
    expect(store.waiting, hasLength(1));
    expect(store.arrived, isEmpty);
    expect(store.sealedCount, 1);

    await store.open(w.id);
    expect(store.waiting, isEmpty);
    expect(store.opened, hasLength(1));
    expect(store.sealedCount, 0);
  });

  test('shelves sort: transit by arrival day, archive newest opening first',
      () async {
    final store = PulsarStore(InMemoryStorage());
    var today = DateTime(2026, 7, 10);
    store.now = () => today;
    await store.load();

    final far = await store.seal(
        kind: SealKind.date, body: 'far', deliverOn: DateTime(2028, 1, 1));
    final near = await store.seal(
        kind: SealKind.date, body: 'near', deliverOn: DateTime(2026, 8, 1));
    expect(store.inTransit.map((l) => l.id), [near.id, far.id]);

    today = DateTime(2028, 1, 2);
    await store.open(near.id);
    today = DateTime(2028, 1, 3);
    await store.open(far.id);
    expect(store.opened.map((l) => l.id), [far.id, near.id]);
  });

  test('corrupt storage loads as an empty shelf, not a crash', () async {
    final storage = InMemoryStorage();
    await storage.write('{not json');
    final store = PulsarStore(storage);
    await store.load();
    expect(store.loaded, isTrue);
    expect(store.letters, isEmpty);
  });
}
