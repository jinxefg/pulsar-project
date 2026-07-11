import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'signal_star.dart';

/// The deckled edge of a handmade sheet: a seeded, gently irregular
/// silhouette, biased inward so the clip always lands on painted paper.
/// Deterministic per (size, seed) — the same sheet always tears the same.
Path deckledPath(Size size, int seed, {double amp = 2.8, double step = 13}) {
  final rng = math.Random(seed ^ 0x5eed);

  // Smooth inward offsets for one edge of length [len].
  List<double> offsets(double len) {
    final n = math.max(3, (len / step).round());
    final raw = List.generate(n + 1, (_) => rng.nextDouble());
    return List.generate(n + 1, (i) {
      final a = raw[i];
      final b = raw[math.min(i + 1, n)];
      return amp * (0.25 + 0.75 * (a + b) / 2);
    });
  }

  Offset onEdge(Offset from, Offset to, double t) =>
      Offset.lerp(from, to, t)!;

  final corners = [
    Offset.zero,
    Offset(size.width, 0),
    Offset(size.width, size.height),
    Offset(0, size.height),
  ];
  // Inward normals per edge, walking clockwise.
  final normals = const [
    Offset(0, 1),
    Offset(-1, 0),
    Offset(0, -1),
    Offset(1, 0),
  ];

  final path = Path();
  var started = false;
  for (var e = 0; e < 4; e++) {
    final from = corners[e];
    final to = corners[(e + 1) % 4];
    final len = (to - from).distance;
    final offs = offsets(len);
    for (var i = 0; i < offs.length; i++) {
      final p = onEdge(from, to, i / (offs.length - 1)) +
          normals[e] * offs[i];
      if (!started) {
        path.moveTo(p.dx, p.dy);
        started = true;
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
  }
  return path..close();
}

/// Paints a sheet of the app's stationery: light falling from the top of
/// the page, laid-and-chain structure under a seeded fiber grain, a
/// papermaker's star watermark, and — for letters that traveled folded
/// inside an envelope — the two crease lines of a trifold. A letter being
/// written has no creases; it hasn't been folded yet.
///
/// [ornate] adds the fine-stationery dressing: a double gold rule inset
/// from the edge with a tiny star holding each corner (slim sheets get a
/// single quiet rule), and the watermark. Envelope backs pass false —
/// an envelope is working paper, not the sheet you write on.
void paintPaper(Canvas canvas, Size size, int seed,
    {bool creased = false, bool ornate = false}) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [PPalette.paperLit, PPalette.paper, PPalette.paperShade],
        [0.0, 0.45, 1.0],
      ),
  );

  // A satin sheen falling diagonally — the finish catching the light.
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        [
          Colors.white.withValues(alpha: 0.06),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.03),
        ],
        [0.0, 0.55, 1.0],
      ),
  );

  // The paper's structure: laid lines with a chain line crossing them —
  // the mark of a proper mould, kept at a whisper under the grain.
  final laid = Paint()..strokeWidth = 0.5;
  final laidRng = math.Random(seed ^ 0x1a1d);
  for (var y = 4.0; y < size.height; y += 6.5) {
    laid.color = PPalette.ink
        .withValues(alpha: 0.010 + laidRng.nextDouble() * 0.012);
    canvas.drawLine(Offset(0, y), Offset(size.width, y), laid);
  }
  final chain = Paint()
    ..strokeWidth = 0.7
    ..color = PPalette.ink.withValues(alpha: 0.016);
  for (var x = size.width * 0.5;
      x > 12;
      x -= math.max(72.0, size.width / 4)) {
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), chain);
    final mirror = size.width - x;
    if ((mirror - x).abs() > 1) {
      canvas.drawLine(Offset(mirror, 0), Offset(mirror, size.height), chain);
    }
  }

  final rng = math.Random(seed);
  final area = size.width * size.height;
  final n = (area / 900).clamp(24, 160).toInt();

  // Flecks of pulp, most too faint to name.
  final fleck = Paint();
  for (var i = 0; i < n; i++) {
    fleck.color =
        PPalette.ink.withValues(alpha: 0.015 + rng.nextDouble() * 0.03);
    canvas.drawCircle(
      Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
      0.3 + rng.nextDouble() * 0.6,
      fleck,
    );
  }
  // A few pale ones catching the light.
  for (var i = 0; i < n ~/ 6; i++) {
    fleck.color = Colors.white.withValues(alpha: 0.35 + rng.nextDouble() * 0.2);
    canvas.drawCircle(
      Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
      0.3 + rng.nextDouble() * 0.5,
      fleck,
    );
  }
  // Short fibers, lying whichever way they dried.
  final fiber = Paint()..strokeWidth = 0.5;
  for (var i = 0; i < n ~/ 5; i++) {
    final p = Offset(
        rng.nextDouble() * size.width, rng.nextDouble() * size.height);
    final a = rng.nextDouble() * math.pi;
    fiber.color =
        PPalette.ink.withValues(alpha: 0.02 + rng.nextDouble() * 0.025);
    canvas.drawLine(
      p,
      p + Offset(math.cos(a), math.sin(a)) * (2.5 + rng.nextDouble() * 5),
      fiber,
    );
  }

  if (ornate) _paintOrnament(canvas, size);

  if (creased) {
    // A trifold: shadow above each fold, a thread of light below it.
    for (final f in const [0.345, 0.66]) {
      final y = size.height * f;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = PPalette.ink.withValues(alpha: 0.055)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        Offset(0, y + 1),
        Offset(size.width, y + 1),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
    }
  }
}

/// The fine-stationery dressing: watermark + gold rules. Sheets too small
/// for ceremony (archive cards) get the slim version — one quiet rule,
/// no corner stars, no watermark under two lines of text.
void _paintOrnament(Canvas canvas, Size size) {
  final slim = size.height < 200 || size.width < 240;
  final gold = PPalette.pulseInk;

  if (slim) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(7), const Radius.circular(9)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = gold.withValues(alpha: 0.20),
    );
    return;
  }

  // The watermark: a papermaker's star low in the sheet, lighter than the
  // paper around it — the mark you'd catch holding it to the light.
  final wmCenter = Offset(size.width / 2, size.height * 0.62);
  final wmR = math.min(size.shortestSide * 0.22, 70.0);
  canvas.drawPath(
    signalStarPath(wmCenter, wmR),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  );
  canvas.drawPath(
    signalStarPath(wmCenter, wmR * 0.94),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: 0.09),
  );

  // Double gold rule, the outer one broken at the corners where a tiny
  // star holds each station — a frame, not a cage, so it stays quiet.
  const o = 11.0; // outer rule inset
  const gap = 9.0; // breathing room around each corner star
  final outer = (Offset.zero & size).deflate(o);
  final rule = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..color = gold.withValues(alpha: 0.30);
  // Top / bottom / left / right, each stopping short of the corners.
  canvas.drawLine(Offset(outer.left + gap, outer.top),
      Offset(outer.right - gap, outer.top), rule);
  canvas.drawLine(Offset(outer.left + gap, outer.bottom),
      Offset(outer.right - gap, outer.bottom), rule);
  canvas.drawLine(Offset(outer.left, outer.top + gap),
      Offset(outer.left, outer.bottom - gap), rule);
  canvas.drawLine(Offset(outer.right, outer.top + gap),
      Offset(outer.right, outer.bottom - gap), rule);

  canvas.drawRRect(
    RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(o + 3.5), const Radius.circular(7)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = gold.withValues(alpha: 0.16),
  );

  for (final c in [
    outer.topLeft,
    outer.topRight,
    outer.bottomRight,
    outer.bottomLeft,
  ]) {
    drawSignalStar(canvas, c, 3.4, gold.withValues(alpha: 0.55), glow: 0.14);
  }
}

/// Gilds the sheet's deckled edge: a thread of gold right on the tear,
/// with a thread of light inside it — gilt-edged paper. Stroked along the
/// clip path so half the stroke falls outside and is clipped away.
void _paintGiltEdge(Canvas canvas, Path deckle) {
  canvas.drawPath(
    deckle,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = PPalette.pulseInk.withValues(alpha: 0.26),
  );
  canvas.drawPath(
    deckle,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.35),
  );
}

class PaperPainter extends CustomPainter {
  const PaperPainter({
    required this.seed,
    this.creased = false,
    this.ornate = false,
    this.deckled = false,
  });

  final int seed;
  final bool creased;
  final bool ornate;
  final bool deckled;

  @override
  void paint(Canvas canvas, Size size) {
    paintPaper(canvas, size, seed, creased: creased, ornate: ornate);
    if (deckled) _paintGiltEdge(canvas, deckledPath(size, seed));
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.seed != seed ||
      old.creased != creased ||
      old.ornate != ornate ||
      old.deckled != deckled;
}

class _DeckleClipper extends CustomClipper<Path> {
  const _DeckleClipper(this.seed);

  final int seed;

  @override
  Path getClip(Size size) => deckledPath(size, seed);

  @override
  bool shouldReclip(_DeckleClipper old) => old.seed != seed;
}

/// A sheet of stationery floating above the night: handmade paper with a
/// gilt deckled edge, gold-ruled and watermarked, under a soft drop shadow
/// and a breath of the signal's gold.
class Stationery extends StatelessWidget {
  const Stationery({
    super.key,
    required this.child,
    this.seed = 1,
    this.creased = false,
    this.padding = EdgeInsets.zero,
    this.radius = 18,
    this.glowAlpha = 0.07,
  });

  final Widget child;
  final int seed;
  final bool creased;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double glowAlpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        // The shadow is a plain rounded rect; the deckle's 3px of wander
        // disappears inside 26px of blur.
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
          if (glowAlpha > 0)
            BoxShadow(
              color: PPalette.pulse.withValues(alpha: glowAlpha),
              blurRadius: 48,
              spreadRadius: 6,
            ),
        ],
      ),
      child: ClipPath(
        clipper: _DeckleClipper(seed),
        child: CustomPaint(
          painter: PaperPainter(
              seed: seed, creased: creased, ornate: true, deckled: true),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// The letterhead: the signal's star flanked by hairline gold rules that
/// taper away to nothing — a masthead, where build 6 had a lone star.
class Letterhead extends StatelessWidget {
  const Letterhead({super.key, this.width = 168, this.height = 18});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CustomPaint(
        size: Size(width, height),
        painter: const _LetterheadPainter(),
      ),
    );
  }
}

class _LetterheadPainter extends CustomPainter {
  const _LetterheadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final gold = PPalette.pulseInk;
    const starR = 5.2;
    const ruleGap = 12.0;

    for (final dir in const [-1.0, 1.0]) {
      final from = c + Offset(dir * ruleGap, 0);
      final to = Offset(c.dx + dir * (size.width / 2), c.dy);
      canvas.drawLine(
        from,
        to,
        Paint()
          ..strokeWidth = 0.9
          ..shader = ui.Gradient.linear(from, to, [
            gold.withValues(alpha: 0.50),
            gold.withValues(alpha: 0.0),
          ]),
      );
      // A pinpoint where each rule meets the star's air.
      canvas.drawCircle(
          from, 1.0, Paint()..color = gold.withValues(alpha: 0.55));
    }

    drawSignalStar(canvas, c, starR, gold.withValues(alpha: 0.85),
        glow: 0.16);
  }

  @override
  bool shouldRepaint(_LetterheadPainter old) => false;
}
