import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'attachments.dart';
import 'envelope.dart';
import 'let_go.dart';
import 'night_sky.dart';
import 'open_ceremony.dart';
import 'pulse.dart';
import 'signal_star.dart';

/// Everything still sealed: arrivals first, then letters in transit,
/// then the Warm Letters "open when..." shelf. Each one an envelope —
/// cream paper, folded, waiting against the night.
class ShelfScreen extends StatelessWidget {
  const ShelfScreen({super.key, required this.store});

  final PulsarStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final arrived = store.arrived;
        final inTransit = store.inTransit;
        final waiting = store.waiting;
        final empty = arrived.isEmpty && inTransit.isEmpty && waiting.isEmpty;

        return NightSky(
          seed: 11,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('Sealed'),
              actions: [
                if (store.letters.isNotEmpty)
                  IconButton(
                    tooltip: 'Start fresh',
                    icon: const Icon(Icons.delete_sweep_outlined, size: 22),
                    color: PPalette.faded,
                    onPressed: () => confirmStartFresh(context, store),
                  ),
              ],
            ),
            body: empty
                ? const _EmptyShelf()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      if (arrived.isNotEmpty) ...[
                        const _ShelfHeading('Arrived'),
                        for (final l in arrived)
                          _ArrivedCard(store: store, letter: l),
                      ],
                      if (inTransit.isNotEmpty) ...[
                        const _ShelfHeading('In transit'),
                        for (final l in inTransit)
                          _TransitCard(
                              store: store, letter: l, now: store.now()),
                      ],
                      if (waiting.isNotEmpty) ...[
                        const _ShelfHeading('Open when…'),
                        for (final l in waiting)
                          _WarmCard(store: store, letter: l),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _ShelfHeading extends StatelessWidget {
  const _ShelfHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Row(
        children: [
          Text(
            text.toUpperCase(),
            style: const TextStyle(
                color: PPalette.pulse, fontSize: 12, letterSpacing: 1.4),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 1,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [PPalette.seam, Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String envelopeLine(Letter l) =>
    l.envelopeNote ?? 'A letter from ${prettyDate(l.writtenAt)}';

/// One envelope on the shelf: the folded paper back, content inked onto
/// it, tap and hold both meaning something. Holding any envelope offers
/// to let that letter go.
class _EnvelopeCard extends StatelessWidget {
  const _EnvelopeCard({
    required this.seed,
    required this.child,
    this.glow = false,
    this.onTap,
    this.onLongPress,
  });

  final int seed;
  final Widget child;
  final bool glow;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
            if (glow)
              BoxShadow(
                color: PPalette.pulse.withValues(alpha: 0.16),
                blurRadius: 26,
                spreadRadius: 2,
              ),
          ],
        ),
        foregroundDecoration: glow
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PPalette.pulse, width: 1.4),
              )
            : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CustomPaint(
            painter: EnvelopeBackPainter(seed: seed, meetY: 0.5),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                onLongPress: onLongPress,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A date letter whose day has come. The one glowing thing on the shelf —
/// the signal, arrived.
class _ArrivedCard extends StatelessWidget {
  const _ArrivedCard({required this.store, required this.letter});

  final PulsarStore store;
  final Letter letter;

  @override
  Widget build(BuildContext context) {
    return _EnvelopeCard(
      seed: letter.id.hashCode,
      glow: true,
      onTap: () => openLetterCeremony(context, store, letter),
      onLongPress: () => confirmLetGo(context, store, letter),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            const PulseRings(
              size: 44,
              child: Icon(Icons.mark_email_unread_outlined,
                  color: PPalette.pulseInk, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(envelopeLine(letter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Lora',
                          color: PPalette.ink,
                          fontSize: 17)),
                  const SizedBox(height: 3),
                  Text(
                    'Sealed ${prettyDate(letter.writtenAt)} — it\'s here.',
                    style: const TextStyle(
                        color: PPalette.inkFaded, fontSize: 13),
                  ),
                  SealedKeepsakeLine(letter: letter),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () => openLetterCeremony(context, store, letter),
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A date letter still on its way. Nothing to tap into — that's the seal —
/// but you can watch the signal cross the dark.
class _TransitCard extends StatelessWidget {
  const _TransitCard(
      {required this.store, required this.letter, required this.now});

  final PulsarStore store;
  final Letter letter;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = daysBetween(now, letter.deliverOn!);
    final progress = transitProgress(letter.writtenAt, letter.deliverOn!, now);
    return _EnvelopeCard(
      seed: letter.id.hashCode,
      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Sealed until ${prettyDate(letter.deliverOn!)} — no peeking. '
              '(Hold it to let it go.)'),
        ),
      ),
      onLongPress: () => confirmLetGo(context, store, letter),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.mail_lock_outlined,
                    color: PPalette.inkFaded, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(envelopeLine(letter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Lora',
                          color: PPalette.ink,
                          fontSize: 16)),
                ),
                Text(
                  days == 1 ? 'tomorrow' : '$days days',
                  style: const TextStyle(
                      color: PPalette.pulseInk, fontSize: 13),
                ),
              ],
            ),
            SealedKeepsakeLine(letter: letter),
            const SizedBox(height: 12),
            _JourneyPath(
              progress: progress,
              from: prettyDate(letter.writtenAt),
              to: prettyDate(letter.deliverOn!),
            ),
          ],
        ),
      ),
    );
  }
}

/// The signal's path: sealed date to arrival date, with the letter — a
/// tiny gold star — however far along tonight finds it. Inked onto the
/// envelope itself, like tracking written by hand.
class _JourneyPath extends StatelessWidget {
  const _JourneyPath(
      {required this.progress, required this.from, required this.to});

  final double progress;
  final String from, to;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: PPalette.inkFaded, fontSize: 11);
    return Row(
      children: [
        Text(from, style: small),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 14,
            child: CustomPaint(
              painter: _PathPainter(progress),
              size: const Size(double.infinity, 14),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(to, style: small),
      ],
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final dotX = size.width * progress;

    // The road: faint dashes the whole way.
    final dash = Paint()
      ..color = PPalette.ink.withValues(alpha: 0.18)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const dashW = 4.0, gapW = 5.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
          Offset(x, y), Offset((x + dashW).clamp(0, size.width), y), dash);
      x += dashW + gapW;
    }

    // The distance already crossed, in gold.
    if (dotX > 0) {
      canvas.drawLine(
        Offset(0, y),
        Offset(dotX, y),
        Paint()
          ..color = PPalette.pulseInk.withValues(alpha: 0.7)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // The letter itself, mid-flight: a tiny sparkle of gold.
    drawSignalStar(canvas, Offset(dotX, y), 4.6, PPalette.pulseInk);
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.progress != progress;
}

/// A warm letter. Openable any day — guarded by ceremony, not a lock.
class _WarmCard extends StatelessWidget {
  const _WarmCard({required this.store, required this.letter});

  final PulsarStore store;
  final Letter letter;

  @override
  Widget build(BuildContext context) {
    return _EnvelopeCard(
      seed: letter.id.hashCode,
      // The "is today one of those days?" guard lives inside the
      // ceremony, asked on the open night instead of a dialog.
      onTap: () => openLetterCeremony(context, store, letter),
      onLongPress: () => confirmLetGo(context, store, letter),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Icon(Icons.favorite,
                color: PPalette.pulseInk.withValues(alpha: 0.55)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Open when ${letter.condition}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Lora',
                          color: PPalette.ink,
                          fontSize: 16)),
                  const SizedBox(height: 3),
                  Text('Sealed ${prettyDate(letter.writtenAt)}',
                      style: const TextStyle(
                          color: PPalette.inkFaded, fontSize: 13)),
                  SealedKeepsakeLine(letter: letter),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulseRings(
              size: 96,
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: PPalette.pulse,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Nothing sealed yet.\nWrite the first letter — future you is waiting.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: 'Lora',
                  color: PPalette.faded,
                  fontSize: 16,
                  height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
