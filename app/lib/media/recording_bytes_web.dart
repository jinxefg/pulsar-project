import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web: `record`'s stop() gives a `blob:` object URL. Fetch it back to bytes,
/// read the blob's real content-type off the response, then revoke the URL so
/// the browser can free the blob.
Future<(Uint8List, String?)> platformReadRecordingBytes(String url) async {
  final resp = await web.window.fetch(url.toJS).toDart;
  final mime = resp.headers.get('content-type');
  final buffer = await resp.arrayBuffer().toDart;
  final bytes = buffer.toDart.asUint8List();
  web.URL.revokeObjectURL(url);
  return (bytes, (mime != null && mime.isNotEmpty) ? mime : null);
}
