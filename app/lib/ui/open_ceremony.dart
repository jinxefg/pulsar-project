import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'envelope.dart';
import 'fold.dart';
import 'letter_page.dart';
import 'night_sky.dart';
import 'signal_star.dart';

/// The opening, made the seal ceremony's mirror: the letter left your hands
/// as a point of light, so it returns as one — the star descends out of the
/// night, becomes the envelope again, the gold seal breaks, and only then
/// does the paper unfold. Warm letters confirm first ("Is today one of those
/// days?") on the same night; the store commit happens at the moment the
/// arrival begins, nowhere else.
Future<void> openLetterCeremony(
    BuildContext context, PulsarStore store, Letter letter) {
  return Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, _) => FadeTransition(
        opacity: animation,
        child: OpenCeremonyPage(store: store, letter: letter),
      ),
    ),
  );
}

enum _Stage { confirm, arriving, done }

class OpenCeremonyPage extends StatefulWidget {
  const OpenCeremonyPage(
      {super.key, required this.store, required this.letter});

  final PulsarStore store;
  final Letter letter;

  @override
  State<OpenCeremonyPage> createState() => _OpenCeremonyPageState();
}

class _OpenCeremonyPageState extends State<OpenCeremonyPage>
    with SingleTickerProviderStateMixin {
  late _Stage _stage;
  // Created eagerly in initState: a lazy `late final` would first come to
  // life inside dispose() when the user backs out at the confirm step.
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _stage != _Stage.done) {
          setState(() => _stage = _Stage.done);
        }
      });
    // A date letter earned its opening by arriving — no second gate. Warm
    // letters keep their one guard, moved onto the night.
    if (widget.letter.kind == SealKind.warm) {
      _stage = _Stage.confirm;
    } else {
      _stage = _Stage.arriving;
      _begin();
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  String get _envelopeLine {
    final note = widget.letter.envelopeNote?.trim() ?? '';
    if (note.isNotEmpty) return note;
    return widget.letter.kind == SealKind.warm
        ? 'Open when ${widget.letter.condition}'
        : 'A letter from ${prettyDate(widget.letter.writtenAt)}';
  }

  String get _arrivedCopy {
    final l = widget.letter;
    final days = daysBetween(l.writtenAt, widget.store.now());
    if (l.kind == SealKind.warm) {
      final wait = days <= 0
          ? 'It didn\'t have to wait long'
          : days == 1
              ? 'It waited a day for this'
              : 'It waited $days days for this';
      return 'Sealed for when ${l.condition}.\n$wait.';
    }
    if (days <= 0) {
      return 'Sealed ${prettyDate(l.writtenAt)} — it found you the same day.';
    }
    if (days == 1) return 'Sealed yesterday — one night crossing the dark.';
    return 'Sealed ${prettyDate(l.writtenAt)} — '
        '$days days crossing the dark.';
  }

  Future<void> _begin() async {
    // The commit. Backing out mid-ceremony still means the seal IS broken.
    await widget.store.open(widget.letter.id);
    if (!mounted) return;
    _ctl.forward();
  }

  void _read() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, _) => FadeTransition(
          opacity: animation,
          child: LetterPage(letter: widget.letter),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NightSky(
        seed: 33,
        child: SafeArea(
          child: _stage == _Stage.confirm ? _confirmView() : _arrivingView(),
        ),
      ),
    );
  }

  Widget _confirmView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ArrivedEnvelope(line: _envelopeLine, breakT: 0),
            const SizedBox(height: 36),
            const Text(
              'Is today one of those days?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lora',
                fontSize: 26,
                color: PPalette.starlight,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'You sealed this for when ${widget.letter.condition}. '
              'Once opened, it stays opened.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: PPalette.faded, height: 1.6),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Not today',
                      style: TextStyle(color: PPalette.faded)),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: () {
                    setState(() => _stage = _Stage.arriving);
                    _begin();
                  },
                  child: const Text('Open it'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _arrivingView() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Mid-animation tap skips to the end; once done, tap reads.
      onTap: () {
        if (_stage == _Stage.done) {
          _read();
        } else {
          _ctl.value = 1.0;
        }
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final cy = box.maxHeight / 2;
          // The unfolding letter: the seal ceremony's sheet, coming back
          // out. Same geometry — 232x312 sheet, 104-high packet, the
          // envelope's mouth just inside its top edge.
          const sheetW = 232.0, sheetH = 312.0;
          final packetH = TrifoldSheet.packetHeight(sheetH);
          final mouthY = cy - 74;
          final outStartTop = mouthY + 6 - packetH; // packet hidden inside
          const outDist = 128.0; // rises clear of the envelope
          return AnimatedBuilder(
            animation: _ctl,
            builder: (context, _) {
              final t = _ctl.value;
              final envT = Curves.easeOutBack
                  .transform(((t - 0.22) / 0.14).clamp(0.0, 1.0));
              final breakT = Curves.easeOutCubic
                  .transform(((t - 0.40) / 0.14).clamp(0.0, 1.0));
              // The letter leaves its envelope (.56-.68) and unfolds
              // (.70-.92), settling where your eyes already are.
              final outT = Curves.easeOutCubic
                  .transform(((t - 0.56) / 0.12).clamp(0.0, 1.0));
              final unfoldT = ((t - 0.70) / 0.22).clamp(0.0, 1.0);
              final settleT = Curves.easeInOut.transform(unfoldT);
              final textT = Curves.easeOut
                  .transform(((t - 0.80) / 0.20).clamp(0.0, 1.0));

              final sheetTop = outStartTop -
                  outDist * outT +
                  116 * settleT; // drifts down as it opens
              return Stack(
                children: [
                  // The star coming down out of the night, and its landing.
                  if (t < 0.45)
                    CustomPaint(
                      size: Size(box.maxWidth, box.maxHeight),
                      painter: _ArrivalPainter(t: t),
                    ),
                  // The light becomes the envelope again — and once the
                  // letter has left it, it bows out of the moment.
                  if (envT > 0 && settleT < 1)
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, 14 * settleT),
                        child: Transform.scale(
                          scale: 0.25 + 0.75 * envT,
                          child: Opacity(
                            opacity: (envT * (1 - settleT)).clamp(0.0, 1.0),
                            child: _ArrivedEnvelope(
                              line: _envelopeLine,
                              breakT: breakT,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // The sheet: out past the mouth, then the trifold opens.
                  if (outT > 0)
                    Positioned.fill(
                      child: ClipRect(
                        clipper: outT < 1
                            ? AboveLineClipper(mouthY)
                            : const AboveLineClipper(100000),
                        child: Stack(
                          children: [
                            Positioned(
                              top: sheetTop,
                              left: (box.maxWidth - sheetW) / 2,
                              child: TrifoldSheet(
                                fold: 1 - unfoldT,
                                width: sheetW,
                                height: sheetH,
                                seed: _envelopeLine.hashCode,
                                child: MiniLetterFace(
                                  date: widget.letter.writtenAt,
                                  body: widget.letter.body,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // The words, once the seal has given way.
                  Align(
                    alignment: const Alignment(0, 0.62),
                    child: Opacity(
                      opacity: textT,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'It found you.',
                            style: TextStyle(
                              fontFamily: 'Lora',
                              fontSize: 32,
                              color: PPalette.starlight,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 40),
                            child: Text(
                              _arrivedCopy,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: PPalette.faded, height: 1.6),
                            ),
                          ),
                          const SizedBox(height: 22),
                          if (_stage == _Stage.done)
                            TextButton(
                              onPressed: _read,
                              child: const Text(
                                'Read it ✳',
                                style: TextStyle(color: PPalette.pulse),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// The letter as it lands: the same folded envelope the seal ceremony sent
/// away, wax intact at the flaps' meeting point — until [breakT] shatters
/// it into sparks that fly right off the paper's edge.
class _ArrivedEnvelope extends StatelessWidget {
  const _ArrivedEnvelope({required this.line, required this.breakT});

  final String line;

  /// 0 → seal intact; 1 → seal fully broken, fragments flown.
  final double breakT;

  @override
  Widget build(BuildContext context) {
    return CeremonyEnvelope(
      line: line,
      seed: line.hashCode,
      glowAlpha: 0.10,
      seal: SizedBox(
        width: 30,
        height: 30,
        child: CustomPaint(painter: _SealBreakPainter(breakT)),
      ),
    );
  }
}

/// The wax seal and its breaking, in one unclipped 26px canvas: the gold
/// disc swells and fades while six tiny sparks of the signal star fly out.
class _SealBreakPainter extends CustomPainter {
  const _SealBreakPainter(this.breakT);

  final double breakT;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);

    // The disc: intact at 0, bursting outward as it goes.
    final discAlpha = (1 - breakT).clamp(0.0, 1.0);
    if (discAlpha > 0) {
      final r = (size.shortestSide / 2) * (1 + 0.35 * breakT);
      canvas.drawCircle(
        c,
        r,
        Paint()..color = PPalette.pulse.withValues(alpha: discAlpha),
      );
      canvas.drawCircle(
        c,
        r + 3,
        Paint()
          ..color = PPalette.pulse.withValues(alpha: 0.5 * discAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      drawSignalStar(canvas, c, 7.5 * discAlpha.clamp(0.4, 1.0),
          PPalette.night.withValues(alpha: discAlpha),
          glow: 0);
    }

    if (breakT <= 0) return;

    // The break: a soft ring and six sparks, out along the night.
    final sparkAlpha = (1 - breakT).clamp(0.0, 1.0);
    canvas.drawCircle(
      c,
      4 + breakT * 44,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = PPalette.pulse.withValues(alpha: 0.5 * sparkAlpha),
    );
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3 + 0.5;
      final dist = breakT * (20.0 + (i % 3) * 9.0);
      final p = Offset(
        c.dx + dist * math.cos(angle),
        c.dy + dist * math.sin(angle),
      );
      drawSignalStar(
        canvas,
        p,
        3.2 * (1 - 0.5 * breakT),
        PPalette.pulse.withValues(alpha: sparkAlpha),
        glow: 0.2 * sparkAlpha,
      );
    }
  }

  @override
  bool shouldRepaint(_SealBreakPainter old) => old.breakT != breakT;
}

/// The descent: the letter's star drops out of the high night to the
/// center of your hands, trailing light, with a soft bloom as it lands and
/// a farewell ring where the sky let it go. All derived from the one t.
class _ArrivalPainter extends CustomPainter {
  const _ArrivalPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final start = Offset(size.width / 2, size.height * 0.16);
    final end = size.center(Offset.zero);
    final descentT =
        Curves.easeInOutCubic.transform((t / 0.24).clamp(0.0, 1.0));
    final envT = ((t - 0.22) / 0.14).clamp(0.0, 1.0);
    final point = Offset.lerp(start, end, descentT)!;

    // The sky lets it go: one ring fading at the departure point.
    final ringT = (t / 0.18).clamp(0.0, 1.0);
    if (ringT < 1) {
      canvas.drawCircle(
        start,
        6 + ringT * 60,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = PPalette.pulse.withValues(alpha: (1 - ringT) * 0.5),
      );
    }

    // The star itself, handing over to the envelope as it lands.
    final starAlpha = (1 - envT * 1.6).clamp(0.0, 1.0);
    if (starAlpha > 0) {
      // A short trail of where it just was.
      for (var i = 1; i <= 3; i++) {
        final ghostT = (descentT - i * 0.06).clamp(0.0, 1.0);
        drawSignalStar(
          canvas,
          Offset.lerp(start, end, ghostT)!,
          4.0 - i * 0.9,
          PPalette.pulse.withValues(alpha: starAlpha * (0.28 - i * 0.08)),
          glow: 0,
        );
      }
      canvas.drawCircle(
        point,
        9,
        Paint()
          ..color = PPalette.pulse.withValues(alpha: 0.35 * starAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      drawSignalStar(
          canvas, point, 5.5, PPalette.pulse.withValues(alpha: starAlpha));
    }

    // Landing bloom: a breath of gold as light becomes paper.
    final bloomT = ((t - 0.20) / 0.18).clamp(0.0, 1.0);
    if (bloomT > 0 && bloomT < 1) {
      final pulse = math.sin(math.pi * bloomT);
      canvas.drawCircle(
        end,
        30 + 50 * bloomT,
        Paint()
          ..color = PPalette.pulse.withValues(alpha: 0.18 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
      );
    }
  }

  @override
  bool shouldRepaint(_ArrivalPainter old) => old.t != t;
}
