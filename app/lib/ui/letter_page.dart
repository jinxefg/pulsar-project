import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';

/// Break the seal and read: marks the letter opened, then shows it.
/// The store mutation happens here, at the ceremony, nowhere else.
Future<void> openLetterCeremony(
    BuildContext context, PulsarStore store, Letter letter) async {
  await store.open(letter.id);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => LetterPage(letter: letter)),
  );
}

/// An opened letter, read on its own paper.
class LetterPage extends StatelessWidget {
  const LetterPage({super.key, required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context) {
    final opened = letter.openedAt;
    final transit =
        opened == null ? null : daysBetween(letter.writtenAt, opened);
    return Scaffold(
      appBar: AppBar(title: const Text('')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Container(
              decoration: BoxDecoration(
                color: PPalette.paper,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prettyDate(letter.writtenAt),
                    style: const TextStyle(
                      fontFamily: 'Lora',
                      fontStyle: FontStyle.italic,
                      color: PPalette.inkFaded,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(letter.body, style: letterBody),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _journeyLine(letter, opened, transit),
              textAlign: TextAlign.center,
              style: const TextStyle(color: PPalette.faded, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  String _journeyLine(Letter letter, DateTime? opened, int? transit) {
    if (opened == null) return '';
    final openedOn = prettyDate(opened);
    if (letter.kind == SealKind.warm) {
      return 'Sealed for when ${letter.condition}.\nOpened $openedOn.';
    }
    final days = transit ?? 0;
    return 'Sealed ${prettyDate(letter.writtenAt)} · Opened $openedOn\n'
        '${days == 1 ? "1 day" : "$days days"} in transit.';
  }
}
