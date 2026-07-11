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
  Future<void> remove(String id) async {
    letters.removeWhere((l) => l.id == id);
    await _save();
    notifyListeners();
  }

  /// The clean slate: every letter, gone. For clearing test letters
  /// before the real thing begins.
  Future<void> clearAll() async {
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
}
