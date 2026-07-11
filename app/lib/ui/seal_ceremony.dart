import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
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
  });

  final PulsarStore store;
  final SealKind kind;
  final String body;
  final String? envelopeNote;
  final DateTime? deliverOn;
  final String? condition;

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
      duration: const Duration(milliseconds: 3000),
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
          return AnimatedBuilder(
            animation: _ctl,
            builder: (context, _) {
              final t = _ctl.value;
              final stampT =
                  Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0));
              final riseT = Curves.easeInCubic
                  .transform(((t - 0.24) / 0.38).clamp(0.0, 1.0));
              final textT = Curves.easeOut
                  .transform(((t - 0.66) / 0.28).clamp(0.0, 1.0));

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
                  // The letter: stamped, then rising into the night.
                  if (riseT < 1)
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, -rise * riseT),
                        child: Transform.scale(
                          scale: 1 - 0.96 * riseT,
                          child: Opacity(
                            opacity: (1 - riseT * 0.85).clamp(0.0, 1.0),
                            child: _Envelope(
                              line: _envelopeLine,
                              stamp: stampT,
                            ),
                          ),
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

/// The sealed letter as it looks from the outside: cream, one line, and —
/// once stamped — a gold seal.
class _Envelope extends StatelessWidget {
  const _Envelope({required this.line, this.stamp = 0});

  final String line;

  /// 0 → no seal yet; 1 → the gold seal fully stamped.
  final double stamp;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: PPalette.paper,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            line,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Lora',
              fontStyle: FontStyle.italic,
              fontSize: 15,
              color: PPalette.ink,
            ),
          ),
          const SizedBox(height: 14),
          // The wax: a gold disc that stamps in.
          SizedBox(
            height: 26,
            child: stamp <= 0
                ? const SizedBox.shrink()
                : Transform.scale(
                    scale: 0.6 + 0.4 * stamp,
                    child: Opacity(
                      opacity: stamp.clamp(0.0, 1.0),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: PPalette.pulse,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  PPalette.pulse.withValues(alpha: 0.5),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: const Center(
                          child:
                              SignalStar(size: 15, color: PPalette.night),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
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
        Curves.easeInCubic.transform(((t - 0.24) / 0.38).clamp(0.0, 1.0));
    final ringsT = ((t - 0.58) / 0.42).clamp(0.0, 1.0);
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
