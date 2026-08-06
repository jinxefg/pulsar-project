import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../models/models.dart';
import 'compress.dart';
import 'recording_bytes.dart';

/// Pick a photo — from the camera or the library — compress it hard, and wrap
/// it as a sealed [Attachment]. Returns null if the picker was dismissed.
Future<Attachment?> capturePhoto({required bool fromCamera}) async {
  final picker = ImagePicker();
  final shot = await picker.pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    // A first clamp at the source; compressPhoto does the real squeeze so the
    // result is deterministic across platforms.
    maxWidth: 2400,
    imageQuality: 90,
  );
  if (shot == null) return null;
  final raw = await shot.readAsBytes();
  final jpeg = compressPhoto(raw);
  return Attachment.fromBytes(
    kind: AttachmentKind.photo,
    mime: 'image/jpeg',
    bytes: jpeg,
  );
}

/// A live voice recording. [start] to begin, [stop] to seal it into an
/// [Attachment], or [cancel] to throw it away. Wraps `record` and the
/// platform bytes-read behind one object so the UI never touches the plugin.
class VoiceRecording {
  VoiceRecording._(this._rec, this._startedAt);

  final AudioRecorder _rec;
  final DateTime _startedAt;

  // Opus: small, and every modern browser both records and plays it. Mono at
  // a low bitrate — a voice note, not a studio take.
  static const _config = RecordConfig(
    encoder: AudioEncoder.opus,
    numChannels: 1,
    bitRate: 24000,
    sampleRate: 24000,
  );

  /// Keepsakes, not podcasts — a length cap keeps one note from eating the
  /// whole letter's inline budget. The UI stops at this.
  static const maxDuration = Duration(minutes: 2);

  /// Ask for (or check) mic permission without starting.
  static Future<bool> hasPermission() async {
    final rec = AudioRecorder();
    try {
      return await rec.hasPermission();
    } finally {
      await rec.dispose();
    }
  }

  /// Begin recording. Returns null if permission was denied.
  static Future<VoiceRecording?> start() async {
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      await rec.dispose();
      return null;
    }
    await rec.start(_config, path: await _outPath());
    return VoiceRecording._(rec, DateTime.now());
  }

  Duration get elapsed => DateTime.now().difference(_startedAt);

  /// Stop and package the note. Returns null if nothing was captured.
  Future<Attachment?> stop() async {
    final took = elapsed;
    final out = await _rec.stop();
    await _rec.dispose();
    if (out == null) return null;
    final (bytes, mime) = await readRecordingBytes(out);
    if (bytes.isEmpty) return null;
    return Attachment.fromBytes(
      kind: AttachmentKind.voice,
      mime: mime ?? 'audio/webm;codecs=opus',
      bytes: bytes,
      durationMs: took.inMilliseconds,
    );
  }

  /// Abandon a recording without keeping it.
  Future<void> cancel() async {
    try {
      await _rec.cancel();
    } catch (_) {
      // Nothing to salvage; fall through to dispose.
    } finally {
      await _rec.dispose();
    }
  }

  static Future<String> _outPath() async {
    // The web recorder ignores the path (it hands back a blob URL); native
    // needs a real file to write.
    if (kIsWeb) return 'pulsar-voice.webm';
    final dir = await getTemporaryDirectory();
    return '${dir.path}/pulsar-${DateTime.now().microsecondsSinceEpoch}.webm';
  }
}
