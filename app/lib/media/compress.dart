import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Squeeze a captured photo down to something worth sealing inline: decode it,
/// bake in its orientation (so a portrait phone shot doesn't seal sideways),
/// downscale the long edge to at most [maxEdge], and re-encode as JPEG at
/// [quality]. Pure Dart via the `image` package, so it runs identically on
/// web, mobile, and in tests — no browser, no platform channel.
///
/// A letter's keepsakes ride base64 inside the letter's synced row; a raw
/// phone photo is multiple megabytes, so compressing first is what makes
/// inline media affordable at all. Returns the input untouched if it isn't a
/// picture we can decode (better a slightly-large seal than a lost one).
Uint8List compressPhoto(
  Uint8List input, {
  int maxEdge = 1280,
  int quality = 78,
}) {
  // decodeImage can throw (not just return null) on malformed bytes — some
  // format probes read past a too-short buffer. Either way, pass the original
  // through rather than lose the keepsake.
  img.Image? decoded;
  try {
    decoded = img.decodeImage(input);
  } catch (_) {
    return input;
  }
  if (decoded == null) return input;

  final oriented = img.bakeOrientation(decoded);
  final landscape = oriented.width >= oriented.height;
  final longest = landscape ? oriented.width : oriented.height;

  final sized = longest > maxEdge
      ? img.copyResize(
          oriented,
          width: landscape ? maxEdge : null,
          height: landscape ? null : maxEdge,
          interpolation: img.Interpolation.average,
        )
      : oriented;

  return img.encodeJpg(sized, quality: quality);
}
