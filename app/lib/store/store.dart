import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'storage.dart';

/// App state: the letters, and nothing else. Everything the UI shows —
/// shelves, arrival counts, transit times — derives from the list.
class PulsarStore extends ChangeNotifier {
  PulsarStore(this._storage);

  final Storage _storage;

  final List<Letter> letters = [];

  /// Deleted-letter tombstones (id → deletedAt, UTC). Sync needs a deletion
  /// to out-argue the synced copy, so letting a letter go leaves a dated
  /// marker instead of just vanishing. Tiny — ids and timestamps, never
  /// the words.
  final Map<String, DateTime> tombstones = {};

  bool _loaded = false;
  bool get loaded => _loaded;

  /// Injectable clock so tests can sit on a day boundary.
  DateTime Function() now = DateTime.now;

  Future<void> load() async {
    final raw = await _storage.read();
    if (raw != null) {
      try {
        final doc = jsonDecode(raw) as Map<String, dynamic>;
        letters.addAll(
          (doc['letters'] as List? ?? const [])
              .map((j) => Letter.fromJson((j as Map).cast())),
        );
        ((doc['tombstones'] as Map?) ?? const {}).forEach((id, at) {
          final t = DateTime.tryParse('$at');
          if (t != null) tombstones['$id'] = t.toUtc();
        });
      } catch (e) {
        debugPrint('pulsar: could not read saved letters: $e');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    await _storage.write(jsonEncode({
      'version': 1,
      'letters': letters.map((l) => l.toJson()).toList(),
      if (tombstones.isNotEmpty)
        'tombstones':
            tombstones.map((id, at) => MapEntry(id, at.toIso8601String())),
    }));
  }

  /// The seal ceremony's commit. The letter enters the list sealed; there is
  /// no API to read or edit a sealed body — only [open] ends the wait.
  Future<Letter> seal({
    required SealKind kind,
    required String body,
    String? envelopeNote,
    DateTime? deliverOn,
    String? condition,
    List<Attachment> attachments = const [],
  }) async {
    assert(kind == SealKind.date ? deliverOn != null : condition != null,
        'a date seal needs a day, a warm seal needs a condition');
    final letter = Letter(
      id: newId(),
      kind: kind,
      body: body,
      envelopeNote: (envelopeNote ?? '').trim().isEmpty ? null : envelopeNote!.trim(),
      writtenAt: now(),
      deliverOn: deliverOn,
      condition: condition,
      attachments: List.unmodifiable(attachments),
    );
    letters.add(letter);
    await _save();
    notifyListeners();
    return letter;
  }

  /// The open ceremony. Idempotent; an opened letter never re-seals.
  Future<void> open(String id) async {
    final letter = letters.firstWhere((l) => l.id == id);
    if (letter.openedAt != null) return;
    letter.openedAt = now();
    letter.updatedAt = DateTime.now().toUtc();
    await _save();
    notifyListeners();
  }

  /// Letting one letter go — sealed or opened, it leaves for good.
  /// The tombstone makes "for good" hold across devices too.
  Future<void> remove(String id) async {
    letters.removeWhere((l) => l.id == id);
    tombstones[id] = DateTime.now().toUtc();
    await _save();
    notifyListeners();
  }

  /// The clean slate: every letter, gone. For clearing test letters
  /// before the real thing begins.
  Future<void> clearAll() async {
    final now = DateTime.now().toUtc();
    for (final l in letters) {
      tombstones[l.id] = now;
    }
    letters.clear();
    await _save();
    notifyListeners();
  }

  // Shelves — derived fresh on every read so midnight needs no timer.

  List<Letter> get inTransit => _where(LetterState.inTransit)
    ..sort((a, b) => a.deliverOn!.compareTo(b.deliverOn!));

  List<Letter> get arrived => _where(LetterState.arrived)
    ..sort((a, b) => a.deliverOn!.compareTo(b.deliverOn!));

  List<Letter> get waiting => _where(LetterState.waiting)
    ..sort((a, b) => a.writtenAt.compareTo(b.writtenAt));

  List<Letter> get opened => _where(LetterState.opened)
    ..sort((a, b) => b.openedAt!.compareTo(a.openedAt!));

  int get sealedCount => letters.length - opened.length;

  List<Letter> _where(LetterState s) =>
      letters.where((l) => l.stateOn(now()) == s).toList();

  // ── Sync engine surface ────────────────────────────────────────────────
  // Batch mutations applied while merging the remote copy. None of these
  // persist or notify on their own; the engine calls [commitRemoteChanges]
  // once at the end of a round that pulled anything. The no-peek seal holds
  // untouched: a pulled letter's state still derives from the clock, and
  // nothing here renders a body.

  /// Insert or replace a letter with the remote copy; clears any tombstone
  /// (a save that postdates a delete resurrects the letter).
  void applyRemoteLetter(Letter l) {
    tombstones.remove(l.id);
    final i = letters.indexWhere((x) => x.id == l.id);
    if (i >= 0) {
      letters[i] = l;
    } else {
      letters.add(l);
    }
  }

  /// Honor a remote deletion (or record its tombstone for a letter this
  /// device never had).
  void applyRemoteDelete(String id, DateTime deletedAt) {
    letters.removeWhere((l) => l.id == id);
    final existing = tombstones[id];
    if (existing == null || deletedAt.isAfter(existing)) {
      tombstones[id] = deletedAt.toUtc();
    }
  }

  Future<void> commitRemoteChanges() async {
    await _save();
    notifyListeners();
  }
}
