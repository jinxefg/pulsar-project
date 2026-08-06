import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:pulsar/models/models.dart';
import 'package:pulsar/store/storage.dart';
import 'package:pulsar/store/store.dart';
import 'package:pulsar/sync/engine.dart';
import 'package:pulsar/sync/remote.dart';

/// In-memory SyncRemote — the server's copy as a plain map, so every merge
/// rule is testable without a network in sight.
class FakeRemote implements SyncRemote {
  final Map<String, RemoteRow> rows = {};
  bool missing = false;

  @override
  Future<List<RemoteRow>> fetchLetters() async {
    if (missing) throw const MissingTableException();
    return rows.values.toList();
  }

  @override
  Future<void> upsertLetters(List<RemoteRow> pushed) async {
    if (missing) throw const MissingTableException();
    for (final r in pushed) {
      rows[r.id] = r;
    }
  }
}

Letter letter(String id, String body, DateTime updatedAt,
        {DateTime? openedAt}) =>
    Letter(
      id: id,
      kind: SealKind.date,
      body: body,
      writtenAt: updatedAt.toLocal(),
      deliverOn: DateTime(2030, 1, 1),
      openedAt: openedAt,
      updatedAt: updatedAt.toUtc(),
    );

RemoteRow rowFor(Letter l) =>
    RemoteRow(id: l.id, data: l.toJson(), updatedAt: l.updatedAt);

Future<PulsarStore> freshStore() async {
  final store = PulsarStore(InMemoryStorage());
  await store.load();
  return store;
}

void main() {
  final t1 = DateTime.utc(2026, 7, 1, 12);
  final t2 = DateTime.utc(2026, 7, 2, 12);
  final t3 = DateTime.utc(2026, 7, 3, 12);

  test('first sync uploads everything local', () async {
    final store = await freshStore();
    await store.seal(
        kind: SealKind.date, body: 'dear future me', deliverOn: DateTime(2030));
    await store.seal(
        kind: SealKind.warm, body: 'open when tired', condition: 'tired');

    final remote = FakeRemote();
    final report = await SyncEngine(store, remote).sync();

    expect(report.pushed, 2);
    expect(report.pulled, 0);
    expect(remote.rows.length, 2);
  });

  test('fresh device pulls everything remote, still sealed', () async {
    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'sealed words', t1));
    remote.rows['b'] = rowFor(letter('b', 'more sealed words', t2));

    final store = await freshStore();
    store.now = () => DateTime(2026, 7, 10);
    final report = await SyncEngine(store, remote).sync();

    expect(report.pulled, 2);
    expect(store.letters.length, 2);
    // The no-peek rule crosses devices: a pulled letter is still in
    // transit until its day comes — nothing about sync opens it.
    expect(store.letters.first.stateOn(store.now()), LetterState.inTransit);
  });

  test('opening a letter travels: newer local wins and is pushed', () async {
    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'the words', t1));

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'the words', t2, openedAt: t2));
    await store.commitRemoteChanges();

    await SyncEngine(store, remote).sync();

    expect(remote.rows['a']!.data['openedAt'], isNotNull);
  });

  test('newer remote edit wins and is pulled', () async {
    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'newer remote', t2));

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'stale local', t1));
    await store.commitRemoteChanges();

    final report = await SyncEngine(store, remote).sync();

    expect(report.pulled, 1);
    expect(store.letters.single.body, 'newer remote');
  });

  test('equal timestamps are left alone (same write)', () async {
    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'same', t1));

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'same', t1));
    await store.commitRemoteChanges();

    final report = await SyncEngine(store, remote).sync();
    expect(report.pushed, 0);
    expect(report.pulled, 0);
  });

  test('letting a letter go pushes a tombstone', () async {
    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'to be let go', t1));

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'to be let go', t1));
    await store.commitRemoteChanges();
    await store.remove('a');

    await SyncEngine(store, remote).sync();

    expect(remote.rows['a']!.deleted, isTrue);
    expect(store.letters, isEmpty);
  });

  test('start fresh clears every device', () async {
    final remote = FakeRemote();

    final phone = await freshStore();
    await phone.seal(
        kind: SealKind.date, body: 'test letter', deliverOn: DateTime(2030));
    await SyncEngine(phone, remote).sync();

    final laptop = await freshStore();
    await SyncEngine(laptop, remote).sync();
    expect(laptop.letters.length, 1);

    await phone.clearAll();
    await SyncEngine(phone, remote).sync();
    await SyncEngine(laptop, remote).sync();

    expect(laptop.letters, isEmpty);
  });

  test('remote tombstone removes the local letter', () async {
    final remote = FakeRemote();
    remote.rows['a'] =
        RemoteRow(id: 'a', data: const {}, updatedAt: t2, deleted: true);

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'doomed', t1));
    await store.commitRemoteChanges();

    final report = await SyncEngine(store, remote).sync();

    expect(report.pulled, 1);
    expect(store.letters, isEmpty);
    expect(store.tombstones.containsKey('a'), isTrue);
  });

  test('touch after remote delete resurrects the letter', () async {
    final remote = FakeRemote();
    remote.rows['a'] =
        RemoteRow(id: 'a', data: const {}, updatedAt: t1, deleted: true);

    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'saved again', t2));
    await store.commitRemoteChanges();

    await SyncEngine(store, remote).sync();

    expect(store.letters.single.body, 'saved again');
    expect(remote.rows['a']!.deleted, isFalse);
  });

  test('remote save after local delete resurrects the letter', () async {
    final store = await freshStore();
    store.applyRemoteLetter(letter('a', 'first life', t1));
    await store.commitRemoteChanges();
    await store.remove('a'); // tombstone at "now" — but

    // force the tombstone into the past so the remote save postdates it
    store.tombstones['a'] = t1;

    final remote = FakeRemote();
    remote.rows['a'] = rowFor(letter('a', 'second life', t3));

    final report = await SyncEngine(store, remote).sync();

    expect(report.pulled, 1);
    expect(store.letters.single.body, 'second life');
    expect(store.tombstones.containsKey('a'), isFalse);
  });

  test('missing table reports and touches nothing', () async {
    final store = await freshStore();
    await store.seal(
        kind: SealKind.date, body: 'stays local', deliverOn: DateTime(2030));

    final remote = FakeRemote()..missing = true;
    final report = await SyncEngine(store, remote).sync();

    expect(report.tableMissing, isTrue);
    expect(report.pushed, 0);
    expect(store.letters.length, 1);
  });

  test('two devices converge through the same remote', () async {
    final remote = FakeRemote();

    final phone = await freshStore();
    await phone.seal(
        kind: SealKind.date, body: 'from the phone', deliverOn: DateTime(2030));
    await SyncEngine(phone, remote).sync();

    final laptop = await freshStore();
    await laptop.seal(
        kind: SealKind.warm, body: 'from the laptop', condition: 'someday');
    await SyncEngine(laptop, remote).sync();
    await SyncEngine(phone, remote).sync();

    expect(phone.letters.length, 2);
    expect(laptop.letters.length, 2);
    expect(
      phone.letters.map((l) => l.body).toSet(),
      laptop.letters.map((l) => l.body).toSet(),
    );
  });

  test('a keepsake rides the sync and comes back byte-for-byte', () async {
    final remote = FakeRemote();
    final phone = await freshStore();
    await phone.seal(
      kind: SealKind.date,
      body: 'a photo for later',
      deliverOn: DateTime(2030),
      attachments: [
        Attachment.fromBytes(
            kind: AttachmentKind.photo,
            mime: 'image/jpeg',
            bytes: Uint8List.fromList(const [11, 22, 33, 44])),
      ],
    );
    await SyncEngine(phone, remote).sync();

    final laptop = await freshStore();
    laptop.now = () => DateTime(2026, 7, 10);
    final report = await SyncEngine(laptop, remote).sync();

    expect(report.pulled, 1);
    final pulled = laptop.letters.single;
    // Pulled sealed: keepsakes crossed devices, and the letter is still in
    // transit — nothing about sync unsealed the photo.
    expect(pulled.stateOn(laptop.now()), LetterState.inTransit);
    expect(pulled.photoCount, 1);
    expect(
        pulled.attachments.single.bytes, Uint8List.fromList(const [11, 22, 33, 44]));
  });

  test('tombstones survive a store save/load round-trip', () async {
    final storage = InMemoryStorage();
    final store = PulsarStore(storage);
    await store.load();
    await store.seal(
        kind: SealKind.date, body: 'ephemeral', deliverOn: DateTime(2030));
    await store.remove(store.letters.single.id);

    final reloaded = PulsarStore(storage);
    await reloaded.load();

    expect(reloaded.tombstones.length, 1);
    expect(reloaded.letters, isEmpty);
  });
}
