import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote.dart';

/// SyncRemote backed by Supabase Postgres — one `pulsar_sync` table in the
/// shared project (see supabase/schema.sql), shape
/// (user_id, collection, id, data jsonb, updated_at, deleted) with
/// row-level security scoping every query to auth.uid() — the client never
/// filters by user itself. Letters live under collection 'letters'; the
/// collection column is headroom for future synced state.
class SupabaseRemote implements SyncRemote {
  SupabaseRemote(this._client);

  final SupabaseClient _client;

  static const _table = 'pulsar_sync';
  static const _collection = 'letters';

  // Letters are short text rows, but chunk anyway so a years-deep first
  // upload keeps request bodies sane.
  static const _chunk = 500;

  String get _uid => _client.auth.currentUser!.id;

  /// PostgREST's ways of saying "no such table": 42P01 is Postgres
  /// undefined_table, PGRST205 is "not in the schema cache". Guards every
  /// op — the whole table is absent until the one-time SQL runs.
  Future<T> _tableGuard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on PostgrestException catch (e) {
      if (e.code == '42P01' || e.code == 'PGRST205') {
        throw const MissingTableException();
      }
      rethrow;
    }
  }

  @override
  Future<List<RemoteRow>> fetchLetters() => _tableGuard(() async {
        final rows = await _client
            .from(_table)
            .select('id, data, updated_at, deleted')
            .eq('collection', _collection);
        return [
          for (final r in rows)
            RemoteRow(
              id: r['id'] as String,
              data: ((r['data'] as Map?) ?? const {}).cast<String, dynamic>(),
              updatedAt: DateTime.parse(r['updated_at'] as String).toUtc(),
              deleted: (r['deleted'] as bool?) ?? false,
            ),
        ];
      });

  @override
  Future<void> upsertLetters(List<RemoteRow> rows) => _tableGuard(() async {
        for (var i = 0; i < rows.length; i += _chunk) {
          final slice = rows.sublist(
              i, i + _chunk > rows.length ? rows.length : i + _chunk);
          await _client.from(_table).upsert([
            for (final r in slice)
              {
                'user_id': _uid,
                'collection': _collection,
                'id': r.id,
                'data': r.data,
                'updated_at': r.updatedAt.toUtc().toIso8601String(),
                'deleted': r.deleted,
              },
          ]);
        }
      });
}
