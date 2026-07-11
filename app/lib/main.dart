import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'store/storage.dart';
import 'store/store.dart';
import 'sync/sync_service.dart';
import 'theme.dart';
import 'ui/account_screen.dart';
import 'ui/archive_screen.dart';
import 'ui/shelf_screen.dart';
import 'ui/write_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = PulsarStore(defaultStorage())..load();

  SyncService? sync;
  if (SyncConfig.enabled) {
    // publishableKey takes either the legacy anon JWT or a new sb_publishable_ key.
    // Implicit flow, deliberately: PKCE binds an emailed sign-in link to the
    // browser that requested it (the code verifier lives in its storage), but
    // on a phone the mail app opens links wherever it pleases. Implicit puts
    // the session in the link itself, so it signs in whichever browser lands.
    await Supabase.initialize(
      url: SyncConfig.url,
      publishableKey: SyncConfig.anonKey,
      authOptions:
          const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    sync = SyncService(store)..init();
  }

  runApp(PulsarApp(store: store, sync: sync));
}

class PulsarApp extends StatelessWidget {
  const PulsarApp({super.key, required this.store, this.sync});

  final PulsarStore store;
  final SyncService? sync;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pulsar',
      theme: pulsarTheme(),
      home: Home(store: store, sync: sync),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store, this.sync});

  final PulsarStore store;
  final SyncService? sync;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // `?tab=sealed|archive|account` deep-links a tab on web (and lets deploy
  // checks screenshot each screen); everywhere else Uri.base has no query.
  int _tab = switch (Uri.base.queryParameters['tab']) {
    'sealed' => 1,
    'archive' => 2,
    'account' => 3,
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
              AccountScreen(sync: widget.sync),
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
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Account',
              ),
            ],
          ),
        );
      },
    );
  }
}
