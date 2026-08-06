import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';
import 'attachments.dart';
import 'night_sky.dart';
import 'stationery.dart';

/// An opened letter, read on its own paper — unfolding as it arrives.
/// Breaking the seal lives in open_ceremony.dart; this page only reads.
class LetterPage extends StatelessWidget {
  const LetterPage({super.key, required this.letter});

  final Letter letter;

  @override
  Widget build(BuildContext context) {
    final opened = letter.openedAt;
    final transit =
        opened == null ? null : daysBetween(letter.writtenAt, opened);
    final note = letter.envelopeNote?.trim() ?? '';
    return NightSky(
      seed: 29,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('')),
        body: SafeArea(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, reveal, child) => Opacity(
              opacity: reveal,
              child: Transform.scale(
                scale: 0.95 + 0.05 * reveal,
                child: child,
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                if (note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '“$note”',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Lora',
                        fontStyle: FontStyle.italic,
                        color: PPalette.faded,
                      ),
                    ),
                  ),
                // The sheet itself — creased where it lay folded in its
                // envelope all the way here.
                Stationery(
                  seed: letter.id.hashCode,
                  creased: true,
                  glowAlpha: 0.06,
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Letterhead(),
                      const SizedBox(height: 12),
                      Text(
                        prettyDate(letter.writtenAt),
                        style: const TextStyle(
                          fontFamily: 'Lora',
                          fontStyle: FontStyle.italic,
                          color: PPalette.inkFaded,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (letter.body.trim().isNotEmpty)
                        Text(letter.body, style: letterBody),
                      // The keepsakes, unsealed with the words: photos, then
                      // any voice notes to play.
                      OpenedKeepsakes(attachments: letter.attachments),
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
