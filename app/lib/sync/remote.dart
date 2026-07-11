/// The wire-level seam between the merge engine and whatever backend holds
/// the synced copy. Pure Dart so the engine is unit-testable with an
/// in-memory fake; `SupabaseRemote` is the real implementation.
library;

class RemoteRow {
  const RemoteRow({
    required this.id,
    required this.data,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final Map<String, dynamic> data;

  /// Client-supplied logical timestamp (NOT a server write time) — both
  /// sides of a conflict compare the same clock domain.
  final DateTime updatedAt;

  final bool deleted;
}

/// The shared project doesn't have Pulsar's table yet (the one-time SQL
/// hasn't been run). The engine catches this and reports it instead of
/// erroring, so an un-migrated backend degrades to "letters stay local"
/// rather than "sync is broken".
class MissingTableException implements Exception {
  const MissingTableException();

  @override
  String toString() => 'MissingTableException(pulsar_sync)';
}

abstract class SyncRemote {
  Future<List<RemoteRow>> fetchLetters();
  Future<void> upsertLetters(List<RemoteRow> rows);
}
