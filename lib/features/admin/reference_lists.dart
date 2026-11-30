import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/queries.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/search_field.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/retry_view.dart';
import 'hard_delete.dart';

/// Admin: the SOFICLEF agents offered by the bon and return wizards; each can be deleted.
class AgentsPage extends ConsumerStatefulWidget {
  const AgentsPage({super.key});

  @override
  ConsumerState<AgentsPage> createState() => _AgentsPageState();
}

class _AgentsPageState extends ConsumerState<AgentsPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(allAgentsProvider);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.tAgents)),
      body: Column(
        children: [
          SearchField(key: const Key('agents-search'), hint: l.searchAgent, onChanged: (v) => setState(() => _q = v)),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => RetryView(onRetry: () => ref.invalidate(allAgentsProvider)),
              data: (all) {
                final list = [
                  for (final a in all)
                    if (matchesQuery(_q, [a.fullName, a.phone])) a,
                ];
                if (list.isEmpty) return Center(child: Text(l.none, style: TextStyle(color: c.muted)));
                return ListView.builder(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final a = list[i];
                    return _Row(
                      key: Key('agent-${a.id}'),
                      icon: Icons.person_outline,
                      title: Text(a.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: a.phone.isEmpty ? null : RefText(formatPhone(a.phone), style: TextStyle(fontSize: 12.5, color: c.muted)),
                      onDelete: () => confirmHardDelete(
                        context,
                        l.hdAgent(a.fullName),
                        (service, by) => service.agent(by: by, agentId: a.id),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin: the saved product references (suggestions of the reception form); each can be deleted.
class ProductRefsPage extends ConsumerStatefulWidget {
  const ProductRefsPage({super.key});

  @override
  ConsumerState<ProductRefsPage> createState() => _ProductRefsPageState();
}

class _ProductRefsPageState extends ConsumerState<ProductRefsPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(productRefListProvider);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.tRefs)),
      body: Column(
        children: [
          SearchField(key: const Key('refs-search'), hint: l.searchRef, onChanged: (v) => setState(() => _q = v)),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => RetryView(onRetry: () => ref.invalidate(productRefListProvider)),
              data: (all) {
                final list = [
                  for (final r in all)
                    if (matchesQuery(_q, [r.ref])) r,
                ];
                if (list.isEmpty) return Center(child: Text(l.none, style: TextStyle(color: c.muted)));
                return ListView.builder(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    return _Row(
                      key: Key('ref-${r.docId}'),
                      icon: Icons.sell_outlined,
                      title: RefText(r.ref),
                      subtitle: Text(l.refUses(r.count), style: TextStyle(fontSize: 12.5, color: c.muted)),
                      onDelete: () => confirmHardDelete(
                        context,
                        l.hdRef(r.ref),
                        (service, by) => service.productRef(by: by, docId: r.docId),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, this.subtitle, required this.onDelete});
  final IconData icon;
  final Widget title;
  final Widget? subtitle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 7),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(13)),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [title, ?subtitle],
            ),
          ),
          HardDeleteButton(onPressed: onDelete),
        ],
      ),
    );
  }
}
