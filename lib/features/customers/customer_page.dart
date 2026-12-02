import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/models/people.dart';
import '../../core/models/ticket.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../admin/hard_delete.dart';
import '../tickets/widgets/customer_card.dart';
import '../tickets/widgets/retry_view.dart';

/// Opens the customer page. There is no `Routes` entry yet, so this pushes the
/// page on the navigator; switch to `context.push(Routes.customer(id))` once
/// the router has one.
Future<void> openCustomer(BuildContext context, String customerId) =>
    context.push<void>(Routes.customer(customerId));

/// One customer, live. Shared with the edit page.
final customerProvider = StreamProvider.autoDispose.family<Customer?, String>((
  ref,
  id,
) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.customers)
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Customer.fromMap(d.id, d.data()!) : null);
});

/// Devices of one customer, newest first (sorted here: no composite index needed).
final _customerTicketsProvider = StreamProvider.autoDispose
    .family<List<Ticket>, String>((ref, id) {
      return ref
          .watch(firestoreProvider)
          .collection(Col.tickets)
          .where('customer.id', isEqualTo: id)
          .limit(200)
          .snapshots()
          .map(
            (s) =>
                [for (final d in s.docs) Ticket.fromMap(d.id, d.data())]
                  ..sort((a, b) {
                    final r = b.receivedAt.compareTo(a.receivedAt);
                    return r != 0 ? r : a.index.compareTo(b.index);
                  }),
          );
    });

/// One customer: identity card, then their devices grouped by reception.
class CustomerPage extends ConsumerWidget {
  const CustomerPage({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final cust = ref.watch(customerProvider(customerId));
    final tickets = ref.watch(_customerTicketsProvider(customerId));
    return Scaffold(
      appBar: AppBar(
        title: Text(t.secClient),
        actions: [
          if (cust.value != null)
            IconButton(
              key: const Key('customer-edit'),
              tooltip: t.tCedit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(Routes.customerEdit(customerId)),
            ),
          if (isAdminOf(ref) && cust.value != null)
            HardDeleteButton(
              key: const Key('customer-hard-delete'),
              onPressed: () async {
                final router = GoRouter.of(context);
                final gone = await confirmHardDelete(
                  context,
                  t.hdCustomer(cust.value!.name),
                  (service, by) => service.customer(by: by, customerId: customerId),
                );
                if (gone && router.canPop()) router.pop();
              },
            ),
        ],
      ),
      body: cust.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) {
          debugPrint('$e\n$st');
          return RetryView(onRetry: () => ref.invalidate(customerProvider(customerId)));
        },
        data: (cu) {
          if (cu == null) return Center(child: Text(t.none));
          return ListView(
            padding: const EdgeInsetsDirectional.all(16),
            children: [
              CustomerCard(
                nameKey: const Key('customer-name'),
                name: cu.name,
                phone: cu.phone,
                hasWhatsapp: cu.hasWhatsapp,
                wilaya: cu.wilaya,
                commune: cu.commune,
              ),
              const SizedBox(height: 12),
              ...tickets.when(
                loading: () => const [
                  Center(child: CircularProgressIndicator()),
                ],
                error: (_, _) => [Center(child: Text(t.errGeneric))],
                data: (list) => list.isEmpty
                    ? [Center(child: Text(t.none))]
                    : _groups(context, list),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _groups(BuildContext context, List<Ticket> list) {
    final c = context.colors;
    final byReception = <String, List<Ticket>>{};
    for (final tk in list) {
      byReception.putIfAbsent(tk.receptionNumber, () => []).add(tk);
    }
    return [
      for (final e in byReception.entries) ...[
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 8, bottom: 6),
          child: Row(
            children: [
              Text(AppLocalizations.of(context).rcpWord, style: TextStyle(color: c.muted)),
              const SizedBox(width: 4),
              RefText(e.key, style: TextStyle(color: c.muted)),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              for (final tk in e.value)
                ListTile(
                  key: Key('ticket-${tk.id}'),
                  title: Row(
                    children: [
                      RefText(tk.productRef),
                      const SizedBox(width: 8),
                      RefText('-${tk.index}', style: TextStyle(color: c.muted)),
                    ],
                  ),
                  trailing: StatusPill(tk.display),
                  onTap: () => context.push(Routes.ticket(tk.id)),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}
