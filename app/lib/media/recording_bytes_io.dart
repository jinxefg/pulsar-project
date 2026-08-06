import 'dart:io';
import 'dart:typed_data';

/// Native: `record`'s stop() gives a file path. Read it, then delete the
/// temp file — the bytes now live inside the letter. MIME is left null; the
/// player falls back to the encoder's known container.
Future<(Uint8List, String?)> platformReadRecordingBytes(String path) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  try {
    await file.delete();
  } catch (_) {
    // A leftover temp file is harmless; the recording is already in hand.
  }
  return (bytes, null);
}
