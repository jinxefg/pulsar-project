import 'dart:math';

/// Two seals, one letter. A date seal arrives on a calendar day; a warm seal
/// waits on the "open when..." shelf for the day its condition is true.
enum SealKind { date, warm }

SealKind sealKindFrom(String? name) => SealKind.values.firstWhere(
      (k) => k.name == name,
      orElse: () => SealKind.date,
    );

/// Where a letter is in its life. Derived, never stored — see [Letter.stateOn].
enum LetterState {
  /// Date-sealed, arrival day not here yet. Body is unreadable.
  inTransit,

  /// Date-sealed and the day has come — waiting to be opened.
  arrived,

  /// Warm-sealed, unopened — sitting on the "open when..." shelf.
  waiting,

  /// Opened. Readable forever in the archive.
  opened,
}

/// One letter. `body` is the sealed content: the UI never renders it until
/// the letter's state is [LetterState.opened] — the no-peek seal is the
/// product's one hard rule. `envelopeNote` is the outside of the envelope
/// (visible while sealed); `condition` is the warm letter's "open when...".
class Letter {
  Letter({
    required this.id,
    required this.kind,
    required this.body,
    this.envelopeNote,
    required this.writtenAt,
    this.deliverOn,
    this.condition,
    this.openedAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? writtenAt.toUtc();

  final String id;
  final SealKind kind;
  final String body;
  final String? envelopeNote;

  /// When it was written and sealed (local) — the letter's dateline.
  final DateTime writtenAt;

  /// Date seal: the calendar day it arrives (time-of-day ignored).
  final DateTime? deliverOn;

  /// Warm seal: the condition on the envelope — "open when you can't sleep".
  final String? condition;

  /// Set once, at the open ceremony. An opened letter never re-seals.
  DateTime? openedAt;

  /// Last mutation (UTC) — future sync's LWW clock; harmless to carry now.
  DateTime updatedAt;

  LetterState stateOn(DateTime today) {
    if (openedAt != null) return LetterState.opened;
    if (kind == SealKind.warm) return LetterState.waiting;
    return _dayOnOrBefore(deliverOn!, today)
        ? LetterState.arrived
        : LetterState.inTransit;
  }

  /// Calendar-day compare in local time: a letter sealed "for March 3"
  /// arrives the moment March 3 starts, whatever the clock says.
  static bool _dayOnOrBefore(DateTime day, DateTime today) {
    final a = DateTime(day.year, day.month, day.day);
    final b = DateTime(today.year, today.month, today.day);
    return !a.isAfter(b);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'body': body,
        if (envelopeNote != null) 'envelopeNote': envelopeNote,
        'writtenAt': writtenAt.toIso8601String(),
        if (deliverOn != null) 'deliverOn': deliverOn!.toIso8601String(),
        if (condition != null) 'condition': condition,
        if (openedAt != null) 'openedAt': openedAt!.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Letter.fromJson(Map<String, dynamic> j) => Letter(
        id: j['id'] as String,
        kind: sealKindFrom(j['kind'] as String?),
        body: j['body'] as String? ?? '',
        envelopeNote: j['envelopeNote'] as String?,
        writtenAt: DateTime.parse(j['writtenAt'] as String),
        deliverOn: j['deliverOn'] != null
            ? DateTime.parse(j['deliverOn'] as String)
            : null,
        condition: j['condition'] as String?,
        openedAt: j['openedAt'] != null
            ? DateTime.parse(j['openedAt'] as String)
            : null,
        updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
      );
}

final _rand = Random();

String newId() {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = _rand.nextInt(1 << 30).toRadixString(36);
  return '$t-$r';
}
