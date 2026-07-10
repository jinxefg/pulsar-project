import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'letter_page.dart';
import 'night_sky.dart';
import 'pulse.dart';

/// Everything still sealed: arrivals first, then letters in transit,
/// then the Warm Letters "open when..." shelf.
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
            appBar: AppBar(title: const Text('Sealed')),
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
                          _TransitCard(letter: l, now: store.now()),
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

/// A date letter whose day has come. The one glowing thing on the shelf —
/// the signal, arrived.
class _ArrivedCard extends StatelessWidget {
  const _ArrivedCard({required this.store, required this.letter});

  final PulsarStore store;
  final Letter letter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: PPalette.pulse.withValues(alpha: 0.14),
              blurRadius: 26,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: PPalette.pulse, width: 1.4),
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: const PulseRings(
              size: 44,
              child: Icon(Icons.mark_email_unread_outlined,
                  color: PPalette.pulse, size: 26),
            ),
            title: Text(envelopeLine(letter),
                style: const TextStyle(
                    fontFamily: 'Lora',
                    color: PPalette.starlight,
                    fontSize: 17)),
            subtitle: Text(
              'Sealed ${prettyDate(letter.writtenAt)} — it\'s here.',
              style: const TextStyle(color: PPalette.faded),
            ),
            trailing: FilledButton(
              onPressed: () => openLetterCeremony(context, store, letter),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
  }
}

/// A date letter still on its way. Nothing to tap into — that's the seal —
/// but you can watch the signal cross the dark.
class _TransitCard extends StatelessWidget {
  const _TransitCard({required this.letter, required this.now});

  final Letter letter;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = daysBetween(now, letter.deliverOn!);
    final progress = transitProgress(letter.writtenAt, letter.deliverOn!, now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Sealed until ${prettyDate(letter.deliverOn!)} — no peeking.'),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.mail_lock_outlined,
                        color: PPalette.faded, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(envelopeLine(letter),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontFamily: 'Lora',
                              color: PPalette.starlight,
                              fontSize: 16)),
                    ),
                    Text(
                      days == 1 ? 'tomorrow' : '$days days',
                      style:
                          const TextStyle(color: PPalette.pulse, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _JourneyPath(
                  progress: progress,
                  from: prettyDate(letter.writtenAt),
                  to: prettyDate(letter.deliverOn!),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The signal's path: sealed date to arrival date, with the letter — a
/// point of gold light — however far along tonight finds it.
class _JourneyPath extends StatelessWidget {
  const _JourneyPath(
      {required this.progress, required this.from, required this.to});

  final double progress;
  final String from, to;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: PPalette.faded, fontSize: 11);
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
      ..color = PPalette.seam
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
          ..color = PPalette.pulse.withValues(alpha: 0.55)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // The letter itself, mid-flight.
    canvas.drawCircle(
      Offset(dotX, y),
      5,
      Paint()
        ..color = PPalette.pulse.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(Offset(dotX, y), 2.6, Paint()..color = PPalette.pulse);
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Icon(Icons.favorite,
              color: PPalette.pulse.withValues(alpha: 0.5)),
          title: Text('Open when ${letter.condition}',
              style: const TextStyle(
                  fontFamily: 'Lora', color: PPalette.starlight, fontSize: 16)),
          subtitle: Text('Sealed ${prettyDate(letter.writtenAt)}',
              style: const TextStyle(color: PPalette.faded)),
          onTap: () async {
            final today = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                backgroundColor: PPalette.dusk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: PPalette.seam),
                ),
                title: const Text('Is today one of those days?',
                    style: TextStyle(
                        fontFamily: 'Lora', color: PPalette.starlight)),
                content: Text(
                  'You sealed this for when ${letter.condition}. '
                  'Once opened, it stays opened.',
                  style: const TextStyle(color: PPalette.faded, height: 1.5),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Not today',
                        style: TextStyle(color: PPalette.faded)),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Open it'),
                  ),
                ],
              ),
            );
            if (today == true && context.mounted) {
              await openLetterCeremony(context, store, letter);
            }
          },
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
