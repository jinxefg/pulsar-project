import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulsar/models/models.dart';
import 'package:pulsar/store/storage.dart';
import 'package:pulsar/store/store.dart';

void main() {
  test('sealing keepsakes persists them, still sealed, across reload',
      () async {
    final storage = InMemoryStorage();
    final store = PulsarStore(storage);
    store.now = () => DateTime(2026, 7, 10);
    await store.load();

    await store.seal(
      kind: SealKind.date,
      body: 'a photo of today',
      deliverOn: DateTime(2027, 1, 10),
      attachments: [
        Attachment.fromBytes(
            kind: AttachmentKind.photo,
            mime: 'image/jpeg',
            bytes: Uint8List.fromList(const [10, 20, 30])),
        Attachment.fromBytes(
            kind: AttachmentKind.voice,
            mime: 'audio/webm;codecs=opus',
            bytes: Uint8List.fromList(const [40, 50]),
            durationMs: 8000),
      ],
    );

    final reloaded = PulsarStore(storage);
    reloaded.now = () => DateTime(2026, 7, 11);
    await reloaded.load();

    final l = reloaded.letters.single;
    // Still sealed on reload — keepsakes ride inside a letter still in transit.
    expect(reloaded.inTransit, hasLength(1));
    expect(l.photoCount, 1);
    expect(l.voiceCount, 1);
    expect(l.attachments.first.bytes, Uint8List.fromList(const [10, 20, 30]));
    expect(l.attachments.last.durationMs, 8000);
  });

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

  test('remove lets one letter go and it stays gone after reload', () async {
    final storage = InMemoryStorage();
    final store = PulsarStore(storage);
    store.now = () => DateTime(2026, 7, 11);
    await store.load();

    final keep = await store.seal(
        kind: SealKind.date, body: 'keep', deliverOn: DateTime(2027, 1, 1));
    final gone = await store.seal(
        kind: SealKind.warm, body: 'gone', condition: 'you want to quit');

    await store.remove(gone.id);
    expect(store.letters.map((l) => l.id), [keep.id]);

    final reloaded = PulsarStore(storage);
    await reloaded.load();
    expect(reloaded.letters.map((l) => l.id), [keep.id]);
  });

  test('clearAll is the clean slate — and it persists', () async {
    final storage = InMemoryStorage();
    final store = PulsarStore(storage);
    store.now = () => DateTime(2026, 7, 11);
    await store.load();

    await store.seal(
        kind: SealKind.date, body: 'a', deliverOn: DateTime(2027, 1, 1));
    final opened = await store.seal(
        kind: SealKind.warm, body: 'b', condition: 'you can\'t sleep');
    await store.open(opened.id);
    expect(store.letters, hasLength(2));

    await store.clearAll();
    expect(store.letters, isEmpty);
    expect(store.sealedCount, 0);

    final reloaded = PulsarStore(storage);
    await reloaded.load();
    expect(reloaded.letters, isEmpty);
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
