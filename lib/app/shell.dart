import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../core/data/providers.dart';
import 'router.dart';

/// Scaffold with the four-tab bottom navigation and the "new reception" button.
///
/// It also says so when a change made offline was refused by the server once
/// the connection came back (the offline strip itself is in `app.dart`).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StreamSubscription<Object>? _refused;

  @override
  void initState() {
    super.initState();
    _refused = ref.read(syncMonitorProvider).refused.listen((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).offRefused),
          duration: const Duration(seconds: 8),
        ),
      );
    });
  }

  @override
  void dispose() {
    _refused?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final navigationShell = widget.navigationShell;
    return Scaffold(
      body: navigationShell,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: t.tNew,
        onPressed: () => context.push(Routes.receptionNew),
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t.navHome),
          NavigationDestination(icon: const Icon(Icons.list_alt_outlined), selectedIcon: const Icon(Icons.list_alt), label: t.navTickets),
          NavigationDestination(icon: const Icon(Icons.back_hand_outlined), selectedIcon: const Icon(Icons.back_hand), label: t.navReady),
          NavigationDestination(icon: const Icon(Icons.more_horiz), selectedIcon: const Icon(Icons.more_horiz), label: t.navMore),
        ],
      ),
    );
  }
}
