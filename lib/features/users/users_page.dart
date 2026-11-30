import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket_status.dart';
import '../../core/widgets/ref_text.dart';
import '../../l10n/app_localizations.dart';
import '../../core/widgets/search_field.dart';

/// Admin: list of accounts (`V.users`).
class UsersPage extends ConsumerWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final me = ref.watch(currentUserProvider);
    if (me == null || !me.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: Text(t.tUsers)),
        body: Center(
          key: const Key('users-not-allowed'),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 40, color: context.colors.muted),
                const SizedBox(height: 8),
                Text(t.adminOnly, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );
    }
    final users = ref.watch(userListProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.tUsers),
        actions: [
          IconButton(
            key: const Key('user-add'),
            tooltip: t.tUnew,
            icon: const Icon(Icons.add),
            onPressed: () => context.push(Routes.userNew),
          ),
        ],
      ),
      body: SearchableBody(
        fieldKey: const Key('users-search'),
        hint: t.searchUser,
        builder: (context, q) => users.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(child: Text(t.errGeneric)),
          data: (all) {
            final list = [
              for (final u in all)
                if (matchesQuery(q, [u.displayName, u.username, u.phone])) u,
            ];
            return ListView(
              padding: const EdgeInsetsDirectional.all(16),
              children: [
                if (list.isEmpty) Center(child: Text(t.none)),
                if (list.isNotEmpty)
                  Card(
                    child: Column(
                      children: [
                        for (final u in list)
                          _UserTile(user: u, isSelf: u.uid == me.uid),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.isSelf});
  final AppUser user;
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final initial = user.displayName.trim().isEmpty
        ? '?'
        : String.fromCharCode(user.displayName.trim().runes.first);
    return ListTile(
      key: Key('user-${user.uid}'),
      leading: Opacity(
        opacity: user.active ? 1 : .45,
        child: CircleAvatar(child: Text(initial)),
      ),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: user.displayName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (isSelf)
              TextSpan(
                text: '  ${t.you}',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
          ],
        ),
      ),
      subtitle: Row(
        children: [
          RefText(
            '@${user.username}',
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          Text(
            ' · ${user.role == UserRole.admin ? t.rAdmin : t.rAgent}',
            style: TextStyle(color: c.muted),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            user.active ? t.active : t.disabled,
            style: TextStyle(
              color: user.active ? c.status(DisplayStatus.ready).fg : c.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => context.push(Routes.user(user.uid)),
    );
  }
}
