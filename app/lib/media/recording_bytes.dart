import 'dart:typed_data';

import 'recording_bytes_stub.dart'
    if (dart.library.io) 'recording_bytes_io.dart'
    if (dart.library.js_interop) 'recording_bytes_web.dart';

/// Read a just-finished recording back from whatever the `record` plugin's
/// `stop()` handed us, along with the real MIME type it was captured as. On
/// native that's a file path; on the web it's a `blob:` object URL whose blob
/// carries the browser's chosen container (webm/opus on Chrome, etc.). This
/// seam hides the difference (same trick as the storage seam) so the capture
/// code stays one path — and returns the true MIME so playback matches what
/// was recorded instead of a guess.
Future<(Uint8List bytes, String? mime)> readRecordingBytes(String pathOrUrl) =>
    platformReadRecordingBytes(pathOrUrl);
