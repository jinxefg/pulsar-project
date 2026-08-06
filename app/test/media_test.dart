import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pulsar/media/compress.dart';
import 'package:pulsar/models/models.dart';

Uint8List _jpeg(int w, int h) {
  final image = img.Image(width: w, height: h);
  // A cheap gradient so the encoder has real content to chew on.
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      image.setPixelRgb(x, y, x % 256, y % 256, (x + y) % 256);
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 100));
}

void main() {
  group('compressPhoto', () {
    test('downscales the long edge to the cap and shrinks bytes', () {
      final big = _jpeg(2400, 1200);
      final small = compressPhoto(big, maxEdge: 1280, quality: 78);

      final decoded = img.decodeImage(small)!;
      expect(decoded.width, 1280, reason: 'long edge clamped to maxEdge');
      expect(decoded.height, 640, reason: 'aspect ratio preserved');
      expect(small.length, lessThan(big.length));
    });

    test('portrait clamps on height, not width', () {
      final tall = _jpeg(1000, 3000);
      final decoded = img.decodeImage(compressPhoto(tall, maxEdge: 1280))!;
      expect(decoded.height, 1280);
      expect(decoded.width, lessThan(500));
    });

    test('an already-small photo is not upscaled', () {
      final small = _jpeg(400, 300);
      final decoded = img.decodeImage(compressPhoto(small, maxEdge: 1280))!;
      expect(decoded.width, 400);
      expect(decoded.height, 300);
    });

    test('non-image bytes pass through untouched', () {
      final junk = Uint8List.fromList([1, 2, 3, 4, 5]);
      expect(compressPhoto(junk), junk);
    });
  });

  group('Attachment', () {
    test('fromBytes roundtrips through json with bytes intact', () {
      final bytes = Uint8List.fromList(List.generate(300, (i) => i % 256));
      final a = Attachment.fromBytes(
        kind: AttachmentKind.voice,
        mime: 'audio/webm;codecs=opus',
        bytes: bytes,
        durationMs: 4200,
      );
      final back = Attachment.fromJson(a.toJson());

      expect(back.id, a.id);
      expect(back.kind, AttachmentKind.voice);
      expect(back.mime, 'audio/webm;codecs=opus');
      expect(back.durationMs, 4200);
      expect(back.bytes, bytes);
    });

    test('byteLength matches the real decoded size across paddings', () {
      for (final n in [1, 2, 3, 60, 299, 300, 301]) {
        final bytes = Uint8List.fromList(List.filled(n, 7));
        final a = Attachment.fromBytes(
          kind: AttachmentKind.photo,
          mime: 'image/jpeg',
          bytes: bytes,
        );
        expect(a.byteLength, n, reason: 'byteLength wrong for $n bytes');
        expect(base64Decode(a.data).length, n);
      }
    });

    test('dataUri carries the mime and payload', () {
      final a = Attachment.fromBytes(
        kind: AttachmentKind.photo,
        mime: 'image/jpeg',
        bytes: Uint8List.fromList([9, 9, 9]),
      );
      expect(a.dataUri, startsWith('data:image/jpeg;base64,'));
    });

    test('unknown kind falls back to photo', () {
      expect(attachmentKindFrom('hologram'), AttachmentKind.photo);
      expect(attachmentKindFrom(null), AttachmentKind.photo);
    });
  });
}
