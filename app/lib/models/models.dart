import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Two seals, one letter. A date seal arrives on a calendar day; a warm seal
/// waits on the "open when..." shelf for the day its condition is true.
enum SealKind { date, warm }

/// What a keepsake attached to a letter is: a photo, or a voice note. Both
/// ride sealed inside the letter — the UI only ever surfaces them from the
/// opened archive page, never from a sealed shelf, so the no-peek rule holds
/// for pictures and voice exactly as it does for the words.
enum AttachmentKind { photo, voice }

AttachmentKind attachmentKindFrom(String? name) =>
    AttachmentKind.values.firstWhere(
      (k) => k.name == name,
      orElse: () => AttachmentKind.photo,
    );

/// One keepsake sealed into a letter. The bytes live inline as base64 — the
/// whole letter (words + keepsakes) is the sealed unit, so a photo or voice
/// note syncs and persists on the same last-write-wins clock as the body and
/// is gated behind the same open ceremony. Photos are compressed before they
/// ever reach here (see media/compress.dart); voice notes carry their length.
///
/// Inline base64 keeps v0 backend-free and offline-true, at the cost of a
/// soft size budget (see [byteLength] / kAttachmentBudgetBytes). A future
/// build moves media to Supabase Storage when scale demands it.
class Attachment {
  Attachment({
    required this.id,
    required this.kind,
    required this.mime,
    required this.data,
    this.durationMs,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Build one from raw bytes — the capture path's entry point.
  factory Attachment.fromBytes({
    required AttachmentKind kind,
    required String mime,
    required Uint8List bytes,
    int? durationMs,
  }) =>
      Attachment(
        id: newId(),
        kind: kind,
        mime: mime,
        data: base64Encode(bytes),
        durationMs: durationMs,
      );

  final String id;
  final AttachmentKind kind;

  /// MIME type — 'image/jpeg', 'audio/webm;codecs=opus', etc. Drives both
  /// the `data:` URI on playback and how the reveal widget renders it.
  final String mime;

  /// The keepsake itself, base64-encoded (no `data:` prefix).
  final String data;

  /// Voice notes only: recorded length in milliseconds, for the play control.
  final int? durationMs;

  final DateTime createdAt;

  /// Decoded bytes — for Image.memory and audio playback.
  Uint8List get bytes => base64Decode(data);

  /// Decoded size in bytes, derived from the base64 length without decoding.
  /// base64 is 4 chars per 3 bytes; trailing '=' padding trims the count.
  int get byteLength {
    final pad = data.endsWith('==') ? 2 : (data.endsWith('=') ? 1 : 0);
    return (data.length ~/ 4) * 3 - pad;
  }

  /// A `data:` URI for playback/display without a temp file.
  String get dataUri => 'data:$mime;base64,$data';

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'mime': mime,
        'data': data,
        if (durationMs != null) 'durationMs': durationMs,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        id: j['id'] as String,
        kind: attachmentKindFrom(j['kind'] as String?),
        mime: j['mime'] as String? ?? 'application/octet-stream',
        data: j['data'] as String? ?? '',
        durationMs: (j['durationMs'] as num?)?.toInt(),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
      );
}

/// Soft ceiling on the keepsakes for one letter, ~1.5 MB decoded. Inline
/// base64 rides in the letter's synced row and the web build's single
/// localStorage doc; this cap keeps any one letter from crowding the archive.
/// The write screen enforces it before sealing.
const int kAttachmentBudgetBytes = 1500 * 1024;

/// Per-letter count caps — keepsake, not gallery.
const int kMaxPhotos = 6;
const int kMaxVoiceNotes = 3;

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
    List<Attachment>? attachments,
    DateTime? updatedAt,
  })  : attachments = attachments ?? const [],
        updatedAt = updatedAt ?? writtenAt.toUtc();

  final String id;
  final SealKind kind;
  final String body;
  final String? envelopeNote;

  /// Sealed keepsakes — photos and voice notes. Surfaced only on the opened
  /// letter page (never on a sealed shelf), so the seal covers them too.
  final List<Attachment> attachments;

  /// What the outside of a sealed envelope may advertise: how many photos and
  /// voice notes wait inside — a count, never the content. Like the sealed
  /// letter count itself, this is envelope metadata, not a peek.
  int get photoCount =>
      attachments.where((a) => a.kind == AttachmentKind.photo).length;
  int get voiceCount =>
      attachments.where((a) => a.kind == AttachmentKind.voice).length;
  bool get hasAttachments => attachments.isNotEmpty;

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
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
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
        attachments: (j['attachments'] as List? ?? const [])
            .map((a) => Attachment.fromJson((a as Map).cast()))
            .toList(),
        updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
      );
}

final _rand = Random();

String newId() {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = _rand.nextInt(1 << 30).toRadixString(36);
  return '$t-$r';
}
