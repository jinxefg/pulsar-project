import 'package:flutter/material.dart';

import 'store/storage.dart';
import 'store/store.dart';
import 'theme.dart';
import 'ui/archive_screen.dart';
import 'ui/shelf_screen.dart';
import 'ui/write_screen.dart';

void main() {
  runApp(PulsarApp(store: PulsarStore(defaultStorage())..load()));
}

class PulsarApp extends StatelessWidget {
  const PulsarApp({super.key, required this.store});

  final PulsarStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pulsar',
      theme: pulsarTheme(),
      home: Home(store: store),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store});

  final PulsarStore store;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // `?tab=sealed|archive` deep-links a tab on web (and lets deploy checks
  // screenshot each screen); everywhere else Uri.base has no query.
  int _tab = switch (Uri.base.queryParameters['tab']) {
    'sealed' => 1,
    'archive' => 2,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final arrivals = widget.store.arrived.length;
        return Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              WriteScreen(store: widget.store),
              ShelfScreen(store: widget.store),
              ArchiveScreen(store: widget.store),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.edit_outlined),
                selectedIcon: Icon(Icons.edit),
                label: 'Write',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: arrivals > 0,
                  label: Text('$arrivals'),
                  child: const Icon(Icons.mail_outline),
                ),
                selectedIcon: Badge(
                  isLabelVisible: arrivals > 0,
                  label: Text('$arrivals'),
                  child: const Icon(Icons.mail),
                ),
                label: 'Sealed',
              ),
              const NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'Archive',
              ),
            ],
          ),
        );
      },
    );
  }
}
