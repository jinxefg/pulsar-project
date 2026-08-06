import 'dart:typed_data';

Future<(Uint8List, String?)> platformReadRecordingBytes(String pathOrUrl) =>
    throw UnsupportedError('voice recording is not supported on this platform');
