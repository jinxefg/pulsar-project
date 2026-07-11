import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'stationery.dart';

/// A sheet of the stationery mid-trifold. [fold] runs 0 (flat) to 1
/// (folded to a thirds packet): the bottom third folds up first, then the
/// top third folds down over it — the order hands fold a letter. Played
/// in reverse it is the unfold. Once a flap turns past vertical you see
/// the paper's plain back, not the words.
///
/// The widget always occupies [width] x [height] in layout; the folded
/// packet is the middle third of that box (from height/3 to 2·height/3),
/// which is what callers position against.
class TrifoldSheet extends StatelessWidget {
  const TrifoldSheet({
    super.key,
    required this.fold,
    required this.width,
    required this.height,
    required this.seed,
    this.child,
  });

  final double fold;
  final double width;
  final double height;
  final int seed;

  /// The face of the sheet — the letter itself, laid out at full size.
  final Widget? child;

  /// The folded packet's extent within the layout box.
  static double packetTop(double height) => height / 3;
  static double packetHeight(double height) => height / 3;

  @override
  Widget build(BuildContext context) {
    final h = height / 3;
    final a1 =
        math.pi * Curves.easeInOut.transform((fold * 2).clamp(0.0, 1.0));
    final a2 =
        math.pi * Curves.easeInOut.transform((fold * 2 - 1).clamp(0.0, 1.0));

    final sheet = SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CustomPaint(
          painter: PaperPainter(seed: seed, ornate: true),
          child: child,
        ),
      ),
    );

    // One third of the sheet, cut without rescaling it.
    Widget slice(Alignment align) => ClipRect(
          child: Align(alignment: align, heightFactor: 1 / 3, child: sheet),
        );

    // The blank back of a flap, for once it turns past vertical.
    Widget back() => SizedBox(
          width: width,
          height: h,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(painter: PaperPainter(seed: seed + 1)),
          ),
        );

    Matrix4 hinge(double angle) => Matrix4.identity()
      ..setEntry(3, 2, 0.0016)
      ..rotateX(angle);

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(top: h, left: 0, child: slice(Alignment.center)),
          // Bottom flap, pivoting on the crease it shares with the middle.
          Positioned(
            top: 2 * h,
            left: 0,
            child: Transform(
              alignment: Alignment.topCenter,
              transform: hinge(a1),
              child: a1 <= math.pi / 2 ? slice(Alignment.bottomCenter) : back(),
            ),
          ),
          // Top flap folds last, landing over everything.
          Positioned(
            top: 0,
            left: 0,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: hinge(-a2),
              child: a2 <= math.pi / 2 ? slice(Alignment.topCenter) : back(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The letter at ceremony scale: letterhead, dateline, and the words —
/// small enough to fold, honest enough to be *this* letter.
class MiniLetterFace extends StatelessWidget {
  const MiniLetterFace({super.key, required this.date, required this.body});

  final DateTime date;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Letterhead(width: 84, height: 12),
          const SizedBox(height: 5),
          Text(
            prettyDate(date),
            style: const TextStyle(
              fontFamily: 'Lora',
              fontStyle: FontStyle.italic,
              fontSize: 9.5,
              color: PPalette.inkFaded,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ClipRect(
              child: Text(
                body,
                overflow: TextOverflow.clip,
                style: letterBody.copyWith(fontSize: 10.5, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clips to everything above [y] — how a packet disappears "into" an
/// envelope: it slides down past the envelope's mouth and the clip eats it.
class AboveLineClipper extends CustomClipper<Rect> {
  const AboveLineClipper(this.y);

  final double y;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -400, size.width, y);

  @override
  bool shouldReclip(AboveLineClipper old) => old.y != y;
}
