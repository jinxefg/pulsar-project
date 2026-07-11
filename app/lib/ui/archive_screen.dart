import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'let_go.dart';
import 'letter_page.dart';
import 'night_sky.dart';
import 'stationery.dart';

/// Opened letters, newest opening first. Readable forever — a drawer of
/// paper kept against the night, each sheet set down a little askew.
/// Hold a sheet to let that letter go; the sweep icon starts fresh.
class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({super.key, required this.store});

  final PulsarStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final opened = store.opened;
        return NightSky(
          seed: 17,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('Archive'),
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
            bottomNavigationBar: const SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  kBuildStamp,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: PPalette.seam, fontSize: 11),
                ),
              ),
            ),
            body: opened.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text(
                        'Opened letters live here.\nNone yet — they\'re still on their way.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: 'Lora',
                            color: PPalette.faded,
                            fontSize: 16,
                            height: 1.6),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: opened.length,
                    itemBuilder: (context, i) {
                      final l = opened[i];
                      final firstLine = l.body
                          .trim()
                          .split('\n')
                          .firstWhere((s) => s.trim().isNotEmpty,
                              orElse: () => '');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        // Sheets in a drawer never stack perfectly straight.
                        child: Transform.rotate(
                          angle: i.isEven ? 0.006 : -0.006,
                          child: Stationery(
                            seed: l.id.hashCode,
                            radius: 16,
                            glowAlpha: 0,
                            child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 8),
                                title: Text(
                                  firstLine,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: letterBody.copyWith(fontSize: 16),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    l.kind == SealKind.warm
                                        ? 'Opened when ${l.condition} · ${prettyDate(l.openedAt!)}'
                                        : 'Sealed ${prettyDate(l.writtenAt)} · '
                                            'Opened ${prettyDate(l.openedAt!)}',
                                    style: const TextStyle(
                                        color: PPalette.inkFaded,
                                        fontSize: 13),
                                  ),
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => LetterPage(letter: l)),
                                ),
                                onLongPress: () =>
                                    confirmLetGo(context, store, l),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
