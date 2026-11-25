import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import 'router.dart';

/// Scaffold with the four-tab bottom navigation and the "new reception" button.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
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
