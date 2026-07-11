import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';

/// Deletion, in the app's own voice. One letter at a time (hold any
/// envelope or sheet), or the whole slate at once — for clearing test
/// letters before the real thing begins. Both ask first; letting go is
/// the one thing here with no undo.

Future<void> confirmLetGo(
    BuildContext context, PulsarStore store, Letter letter) async {
  final sealed = letter.openedAt == null;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: PPalette.dusk,
      title: const Text(
        'Let this letter go?',
        style: TextStyle(
            fontFamily: 'Lora', fontSize: 22, color: PPalette.starlight),
      ),
      content: Text(
        sealed
            ? 'It\'s still sealed. Let it go and it never arrives — '
                'there\'s no undo.'
            : 'It leaves the archive for good — there\'s no undo.',
        style: const TextStyle(color: PPalette.faded, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child:
              const Text('Keep it', style: TextStyle(color: PPalette.faded)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child:
              const Text('Let it go', style: TextStyle(color: PPalette.pulse)),
        ),
      ],
    ),
  );
  if (ok == true) await store.remove(letter.id);
}

Future<void> confirmStartFresh(BuildContext context, PulsarStore store) async {
  final total = store.letters.length;
  final sealed = store.sealedCount;
  final count = total == 1 ? 'your one letter' : 'all $total letters';
  final held = sealed == 0
      ? ''
      : sealed == 1
          ? ' — one of them still sealed'
          : ' — $sealed of them still sealed';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: PPalette.dusk,
      title: const Text(
        'Start fresh?',
        style: TextStyle(
            fontFamily: 'Lora', fontSize: 22, color: PPalette.starlight),
      ),
      content: Text(
        'This lets go of $count$held. For clearing test letters before '
        'the real thing begins. There\'s no undo.',
        style: const TextStyle(color: PPalette.faded, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep them',
              style: TextStyle(color: PPalette.faded)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Start fresh',
              style: TextStyle(color: PPalette.pulse)),
        ),
      ],
    ),
  );
  if (ok == true) await store.clearAll();
}
