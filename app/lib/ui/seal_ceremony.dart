import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'envelope.dart';
import 'fold.dart';
import 'night_sky.dart';
import 'pulse.dart';
import 'signal_star.dart';

/// The seal, made a moment instead of a dialog: confirm on the night,
/// watch the letter stamp gold, rise, and become a point of light — a
/// signal sent across time. Pops `true` once the letter is sealed.
Future<bool?> showSealCeremony(
  BuildContext context, {
  required PulsarStore store,
  required SealKind kind,
  required String body,
  String? envelopeNote,
  DateTime? deliverOn,
  String? condition,
  List<Attachment> attachments = const [],
}) {
  return Navigator.of(context).push<bool>(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, _) => FadeTransition(
        opacity: animation,
        child: SealCeremonyPage(
          store: store,
          kind: kind,
          body: body,
          envelopeNote: envelopeNote,
          deliverOn: deliverOn,
          condition: condition,
          attachments: attachments,
        ),
      ),
    ),
  );
}

enum _Stage { confirm, sealing, done }

class SealCeremonyPage extends StatefulWidget {
  const SealCeremonyPage({
    super.key,
    required this.store,
    required this.kind,
    required this.body,
    this.envelopeNote,
    this.deliverOn,
    this.condition,
    this.attachments = const [],
  });

  final PulsarStore store;
  final SealKind kind;
  final String body;
  final String? envelopeNote;
  final DateTime? deliverOn;
  final String? condition;
  final List<Attachment> attachments;

  @override
  State<SealCeremonyPage> createState() => _SealCeremonyPageState();
}

class _SealCeremonyPageState extends State<SealCeremonyPage>
    with SingleTickerProviderStateMixin {
  _Stage _stage = _Stage.confirm;
  // Created eagerly in initState: a lazy `late final` would first come to
  // life inside dispose() when the user backs out before sealing.
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4400),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _stage != _Stage.done) {
          setState(() => _stage = _Stage.done);
        }
      });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  String get _envelopeLine {
    final note = widget.envelopeNote?.trim() ?? '';
    return note.isNotEmpty
        ? note
        : 'A letter from ${prettyDate(widget.store.now())}';
  }

  String get _confirmCopy => widget.kind == SealKind.date
      ? 'Once sealed, there\'s no peeking — not even once. '
          'It arrives ${prettyDate(widget.deliverOn!)}.'
      : 'It goes on your "open when…" shelf: ${widget.condition}. '
          'Sealed until one of those days.';

  String get _sealedCopy {
    if (widget.kind == SealKind.warm) {
      return 'It\'ll wait for when ${widget.condition} —\nno clock on it.';
    }
    final days = daysBetween(widget.store.now(), widget.deliverOn!);
    final away = days == 1 ? 'tomorrow' : '$days days from now';
    return 'It arrives ${prettyDate(widget.deliverOn!)} — $away.';
  }

  Future<void> _seal() async {
    setState(() => _stage = _Stage.sealing);
    await widget.store.seal(
      kind: widget.kind,
      body: widget.body,
      envelopeNote: widget.envelopeNote,
      deliverOn: widget.deliverOn,
      condition: widget.condition,
      attachments: widget.attachments,
    );
    if (!mounted) return;
    _ctl.forward();
  }

  void _leave() => Navigator.of(context).pop(true);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Backing out mid-ceremony still means the letter IS sealed.
        Navigator.of(context).pop(_stage != _Stage.confirm);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: NightSky(
          seed: 21,
          child: SafeArea(
            child: _stage == _Stage.confirm ? _confirmView() : _sealingView(),
          ),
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
            _Envelope(line: _envelopeLine),
            const SizedBox(height: 36),
            const Text(
              'Seal it?',
              style: TextStyle(
                fontFamily: 'Lora',
                fontSize: 26,
                color: PPalette.starlight,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _confirmCopy,
              textAlign: TextAlign.center,
              style: const TextStyle(color: PPalette.faded, height: 1.6),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Keep writing',
                      style: TextStyle(color: PPalette.faded)),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _seal,
                  child: const Text('Seal it'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sealingView() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Mid-animation tap skips to the end; once done, tap leaves.
      onTap: () {
        if (_stage == _Stage.done) {
          _leave();
        } else {
          _ctl.value = 1.0;
        }
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final rise = box.maxHeight * 0.26;
          final cy = box.maxHeight / 2;
          // The folding letter: sheet 232x312, so a 104-high packet. It
          // folds above the envelope, then slides in past its mouth.
          const sheetW = 232.0, sheetH = 312.0;
          final packetH = TrifoldSheet.packetHeight(sheetH);
          final sheetTop = cy - 300; // packet lands at [cy-196, cy-92]
          final mouthY = cy - 74; // just inside the envelope's top edge
          final slideDist = mouthY - (sheetTop + packetH) + 8;
          return AnimatedBuilder(
            animation: _ctl,
            builder: (context, _) {
              final t = _ctl.value;
              // Prologue: the letter folds itself (to .34) and slips into
              // the envelope (.38-.52); then the send: stamp, rise, rings.
              final foldT = ((t - 0.04) / 0.30).clamp(0.0, 1.0);
              final envInT =
                  Curves.easeOut.transform(((t - 0.26) / 0.10).clamp(0.0, 1.0));
              final slideT = Curves.easeInCubic
                  .transform(((t - 0.38) / 0.14).clamp(0.0, 1.0));
              final stampT = Curves.easeOutBack
                  .transform(((t - 0.54) / 0.10).clamp(0.0, 1.0));
              final riseT = Curves.easeInCubic
                  .transform(((t - 0.66) / 0.22).clamp(0.0, 1.0));
              final textT = Curves.easeOut
                  .transform(((t - 0.84) / 0.16).clamp(0.0, 1.0));

              return Stack(
                children: [
                  // Signal rings once the letter has become a point.
                  if (_stage == _Stage.done)
                    Align(
                      // Where the rising letter ended: 0.26 of the height
                      // above center, i.e. -0.52 in alignment coordinates.
                      alignment: const Alignment(0, -0.52),
                      child: PulseRings(
                          size: 180, child: _signalDot(alpha: 1)),
                    )
                  else
                    CustomPaint(
                      size: Size(box.maxWidth, box.maxHeight),
                      painter: _CeremonyPainter(t: t, rise: rise),
                    ),
                  // The envelope: waiting open-mouthed, stamped, then
                  // rising into the night.
                  if (envInT > 0 && riseT < 1)
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, -rise * riseT),
                        child: Transform.scale(
                          scale: 1 - 0.96 * riseT,
                          child: Opacity(
                            opacity:
                                (envInT * (1 - riseT * 0.85)).clamp(0.0, 1.0),
                            child: _Envelope(
                              line: _envelopeLine,
                              stamp: stampT,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // The sheet, folding and slipping in. Clipped at the
                  // envelope's mouth so it truly goes inside.
                  if (slideT < 1)
                    Positioned.fill(
                      child: ClipRect(
                        clipper: slideT > 0
                            ? AboveLineClipper(mouthY)
                            : const AboveLineClipper(100000),
                        child: Stack(
                          children: [
                            Positioned(
                              top: sheetTop + slideDist * slideT,
                              left: (box.maxWidth - sheetW) / 2,
                              child: Opacity(
                                opacity: (t / 0.04).clamp(0.0, 1.0),
                                child: TrifoldSheet(
                                  fold: foldT,
                                  width: sheetW,
                                  height: sheetH,
                                  seed: _envelopeLine.hashCode,
                                  child: MiniLetterFace(
                                    date: widget.store.now(),
                                    body: widget.body,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // The words, once the signal is on its way.
                  Align(
                    alignment: const Alignment(0, 0.28),
                    child: Opacity(
                      opacity: textT,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Sealed.',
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
                              _sealedCopy,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: PPalette.faded, height: 1.6),
                            ),
                          ),
                          const SizedBox(height: 30),
                          if (_stage == _Stage.done)
                            TextButton(
                              onPressed: _leave,
                              child: const Text(
                                'Until then ✳',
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

  Widget _signalDot({required double alpha}) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PPalette.pulse.withValues(alpha: alpha),
        boxShadow: [
          BoxShadow(
            color: PPalette.pulse.withValues(alpha: 0.6 * alpha),
            blurRadius: 14,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

/// The sealed letter as it looks from the outside: the folded envelope,
/// its note along the bottom, and — once stamped — the gold wax pressed
/// exactly where the flaps meet.
class _Envelope extends StatelessWidget {
  const _Envelope({required this.line, this.stamp = 0});

  final String line;

  /// 0 → no seal yet; 1 → the gold seal fully stamped.
  final double stamp;

  @override
  Widget build(BuildContext context) {
    return CeremonyEnvelope(
      line: line,
      seed: line.hashCode,
      seal: stamp <= 0
          ? null
          : Transform.scale(
              scale: 0.6 + 0.4 * stamp,
              child: Opacity(
                opacity: stamp.clamp(0.0, 1.0),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PPalette.pulse,
                    boxShadow: [
                      BoxShadow(
                        color: PPalette.pulse.withValues(alpha: 0.5),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: SignalStar(size: 16, color: PPalette.night),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Paints what the widgets can't cheaply: the rising letter's point of
/// light and the first signal rings, all derived from the same clock t.
class _CeremonyPainter extends CustomPainter {
  const _CeremonyPainter({required this.t, required this.rise});

  final double t;
  final double rise;

  @override
  void paint(Canvas canvas, Size size) {
    final riseT =
        Curves.easeInCubic.transform(((t - 0.66) / 0.22).clamp(0.0, 1.0));
    final ringsT = ((t - 0.84) / 0.16).clamp(0.0, 1.0);
    final point = size.center(Offset.zero).translate(0, -rise * riseT);

    // The star the letter becomes.
    if (riseT > 0.7) {
      final alpha = ((riseT - 0.7) / 0.3).clamp(0.0, 1.0);
      canvas.drawCircle(
        point,
        8,
        Paint()
          ..color = PPalette.pulse.withValues(alpha: 0.35 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      drawSignalStar(
        canvas,
        point,
        5.5,
        PPalette.pulse.withValues(alpha: alpha),
        glow: 0,
      );
    }

    // First rings ripple out as the signal departs.
    if (ringsT > 0) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (var i = 0; i < 2; i++) {
        final q = (ringsT * 1.25 - i * 0.35).clamp(0.0, 1.0);
        if (q <= 0) continue;
        ring.color = PPalette.pulse.withValues(alpha: (1 - q) * 0.5);
        canvas.drawCircle(point, 6 + q * 110, ring);
      }
    }
  }

  @override
  bool shouldRepaint(_CeremonyPainter old) =>
      old.t != t || old.rise != rise;
}
