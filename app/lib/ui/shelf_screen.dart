import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'letter_page.dart';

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

        return Scaffold(
          appBar: AppBar(title: const Text('Sealed')),
          body: empty
              ? const _EmptyShelf()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (arrived.isNotEmpty) ...[
                      const _ShelfHeading('Arrived'),
                      for (final l in arrived) _ArrivedCard(store: store, letter: l),
                    ],
                    if (inTransit.isNotEmpty) ...[
                      const _ShelfHeading('In transit'),
                      for (final l in inTransit)
                        _TransitCard(letter: l, now: store.now()),
                    ],
                    if (waiting.isNotEmpty) ...[
                      const _ShelfHeading('Open when…'),
                      for (final l in waiting) _WarmCard(store: store, letter: l),
                    ],
                  ],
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
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
            color: PPalette.pulse, fontSize: 12, letterSpacing: 1.4),
      ),
    );
  }
}

String envelopeLine(Letter l) =>
    l.envelopeNote ?? 'A letter from ${prettyDate(l.writtenAt)}';

/// A date letter whose day has come. The one glowing thing on the shelf.
class _ArrivedCard extends StatelessWidget {
  const _ArrivedCard({required this.store, required this.letter});

  final PulsarStore store;
  final Letter letter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: PPalette.pulse, width: 1.4),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const Icon(Icons.mark_email_unread_outlined,
              color: PPalette.pulse, size: 30),
          title: Text(envelopeLine(letter),
              style: const TextStyle(
                  fontFamily: 'Lora', color: PPalette.starlight, fontSize: 17)),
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
    );
  }
}

/// A date letter still on its way. Nothing to tap into — that's the seal.
class _TransitCard extends StatelessWidget {
  const _TransitCard({required this.letter, required this.now});

  final Letter letter;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = daysBetween(now, letter.deliverOn!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading:
              const Icon(Icons.mail_lock_outlined, color: PPalette.faded),
          title: Text(envelopeLine(letter),
              style: const TextStyle(
                  fontFamily: 'Lora', color: PPalette.starlight, fontSize: 16)),
          subtitle: Text(
            'Arrives ${prettyDate(letter.deliverOn!)} · '
            '${days == 1 ? "tomorrow" : "$days days away"}',
            style: const TextStyle(color: PPalette.faded),
          ),
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Sealed until ${prettyDate(letter.deliverOn!)} — no peeking.'),
            ),
          ),
        ),
      ),
    );
  }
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
          leading: const Icon(Icons.favorite_outline, color: PPalette.faded),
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
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: Text(
          'Nothing sealed yet.\nWrite the first letter — future you is waiting.',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: 'Lora', color: PPalette.faded, fontSize: 16, height: 1.6),
        ),
      ),
    );
  }
}
