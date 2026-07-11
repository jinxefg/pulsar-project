import '../models/models.dart';
import '../store/store.dart';
import 'remote.dart';

/// What one sync round did — surfaced on the Account screen.
class SyncReport {
  const SyncReport({this.pushed = 0, this.pulled = 0, this.tableMissing = false});

  final int pushed;
  final int pulled;

  /// True when the shared project has no `pulsar_sync` table yet (the
  /// one-time SQL hasn't been run). Everything stayed local.
  final bool tableMissing;

  bool get changedAnything => pushed > 0 || pulled > 0;
}

/// Full-state merge sync. Every round pulls all remote letters, resolves
/// each id, and pushes only the rows where the local copy won (or the
/// remote has never seen). Fine at letter scale — a lifetime of letters is
/// a few thousand short rows, one GET — and it means there is no cursor
/// state that can drift or corrupt.
///
/// Resolution rules:
///  - last-write-wins on the client-supplied `updatedAt`. Equal timestamps
///    mean "same write" and are left alone. Opening a letter bumps its
///    clock, so "opened" travels to every device.
///  - deletions: tombstones (id → deletedAt). A tombstone beats a row it
///    postdates; a row saved after the tombstone resurrects it.
///
/// The no-peek seal is untouched by all of this: state derives from the
/// clock on every device, and the engine never reads a body.
class SyncEngine {
  SyncEngine(this.store, this.remote);

  final PulsarStore store;
  final SyncRemote remote;

  Future<SyncReport> sync() async {
    List<RemoteRow> remoteRows;
    try {
      remoteRows = await remote.fetchLetters();
    } on MissingTableException {
      return const SyncReport(tableMissing: true);
    }

    var pulled = 0;
    final push = <RemoteRow>[];
    final localById = {for (final l in store.letters) l.id: l};
    final remoteIds = <String>{};

    for (final row in remoteRows) {
      remoteIds.add(row.id);
      final local = localById[row.id];
      final tomb = store.tombstones[row.id];

      if (row.deleted) {
        if (local != null && local.updatedAt.isAfter(row.updatedAt)) {
          push.add(_rowFor(local)); // touched after the delete — resurrect
        } else if (local != null || tomb == null || row.updatedAt.isAfter(tomb)) {
          final hadLetter = local != null;
          store.applyRemoteDelete(row.id, row.updatedAt);
          if (hadLetter) pulled++;
        }
      } else if (tomb != null) {
        if (tomb.isAfter(row.updatedAt)) {
          // Our delete postdates their copy — push the tombstone.
          push.add(RemoteRow(
            id: row.id,
            data: const {},
            updatedAt: tomb,
            deleted: true,
          ));
        } else {
          store.applyRemoteLetter(_letterFrom(row)); // saved after our delete
          pulled++;
        }
      } else if (local == null) {
        store.applyRemoteLetter(_letterFrom(row));
        pulled++;
      } else if (local.updatedAt.isAfter(row.updatedAt)) {
        push.add(_rowFor(local));
      } else if (row.updatedAt.isAfter(local.updatedAt)) {
        store.applyRemoteLetter(_letterFrom(row));
        pulled++;
      }
    }

    // Anything the remote has never seen: letters and tombstones alike.
    for (final l in store.letters) {
      if (!remoteIds.contains(l.id)) push.add(_rowFor(l));
    }
    store.tombstones.forEach((id, at) {
      if (!remoteIds.contains(id)) {
        push.add(RemoteRow(id: id, data: const {}, updatedAt: at, deleted: true));
      }
    });

    if (push.isNotEmpty) await remote.upsertLetters(push);
    if (pulled > 0) await store.commitRemoteChanges();

    return SyncReport(pushed: push.length, pulled: pulled);
  }

  static RemoteRow _rowFor(Letter l) => RemoteRow(
        id: l.id,
        data: l.toJson(),
        updatedAt: l.updatedAt.toUtc(),
      );

  static Letter _letterFrom(RemoteRow row) {
    final l = Letter.fromJson(row.data);
    // The row's updatedAt is authoritative — the payload's copy should
    // match, but the merge clock must be the one both sides compared.
    l.updatedAt = row.updatedAt;
    return l;
  }
}
