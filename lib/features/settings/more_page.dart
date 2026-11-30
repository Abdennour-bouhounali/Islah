import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../auth/session_controller.dart';

class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final user = ref.watch(currentUserProvider);
    final lang = ref.watch(localeProvider).languageCode;
    if (user == null) return const SizedBox.shrink();
    final alerts = ref.watch(alertsProvider).value?.total ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(t.navMore)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(_initials(user.displayName))),
              title: Text(user.displayName),
              subtitle: Text(
                '@${user.username} · ${user.role == UserRole.admin ? t.rAdmin : t.rAgent}',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                _tile(
                  Icons.alternate_email,
                  t.accUsername,
                  () => context.push(Routes.accountUsername),
                  key: const Key('more-username'),
                ),
                _tile(
                  Icons.password,
                  t.accPassword,
                  () => context.push(Routes.accountPassword),
                  key: const Key('more-password'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                _tile(Icons.people_outline, t.mClients, () => context.push(Routes.customers)),
                _tile(Icons.description_outlined, t.mShips, () => context.push(Routes.shipments)),
                _tile(
                  Icons.warning_amber_outlined,
                  t.tAlerts,
                  () => context.push(Routes.alerts),
                  key: const Key('more-alerts'),
                  badge: alerts == 0 ? null : '$alerts',
                ),
                _tile(Icons.history, t.tJournal, () => context.push(Routes.journal), key: const Key('more-journal')),
                if (user.isAdmin) ...[
                  _tile(Icons.lock_outline, t.tUsers, () => context.push(Routes.users)),
                  _tile(Icons.badge_outlined, t.tAgents, () => context.push(Routes.agents), key: const Key('more-agents')),
                  _tile(Icons.sell_outlined, t.tRefs, () => context.push(Routes.productRefs), key: const Key('more-refs')),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('more-lang'),
                  leading: const Icon(Icons.language),
                  title: Text(t.mLang),
                  trailing: Text(lang.toUpperCase(), textDirection: TextDirection.ltr),
                  onTap: () => ref.read(localeProvider.notifier).setLang(lang == 'ar' ? 'fr' : 'ar'),
                ),
                ListTile(
                  key: const Key('more-logout'),
                  leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                  title: Text(t.mLogout, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  onTap: () => _confirmLogout(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _tile(IconData icon, String label, VoidCallback onTap, {Key? key, String? badge}) => ListTile(
        key: key,
        leading: Icon(icon),
        title: Text(label),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) ...[Badge(label: Text(badge)), const SizedBox(width: 8)],
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      );

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first)).join();
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.mLogout, style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(t.logoutAsk),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('logout-confirm'),
                  style: FilledButton.styleFrom(backgroundColor: Theme.of(sheet).colorScheme.error),
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    ref.read(sessionControllerProvider).signOut();
                  },
                  child: Text(t.mLogout),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(onPressed: () => Navigator.of(sheet).pop(), child: Text(t.cancel)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
