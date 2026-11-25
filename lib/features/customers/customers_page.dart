import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/communes.dart';
import '../../core/data/queries.dart';
import '../../core/models/people.dart';
import '../../core/widgets/phone_actions.dart' show LatinDigitsFormatter;
import '../../core/widgets/ref_text.dart';
import '../../l10n/app_localizations.dart';
import 'customer_page.dart';

/// Customers list (`V.clients`): search, wilaya chips, rows.
class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _search = '';
  int? _wilaya;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _search = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final lang = Localizations.localeOf(context).languageCode;
    final list = ref.watch(
      customerListProvider((wilaya: _wilaya, search: _search)),
    );
    final chips = <(int?, String)>[
      (null, t.fAll),
      (16, '16 · ${t.wilaya16}'),
      (35, '35 · ${t.wilaya35}'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t.mClients)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
            child: TextField(
              key: const Key('cl-search'),
              controller: _ctrl,
              onChanged: _onChanged,
              inputFormatters: const [LatinDigitsFormatter()],
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: t.cSearch2,
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              children: [
                for (final (w, label) in chips)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      key: Key('cl-chip-${w ?? 'all'}'),
                      label: Text(label),
                      selected: _wilaya == w,
                      onSelected: (_) => setState(() => _wilaya = w),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: list.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(child: Text(t.errGeneric)),
              data: (items) {
                if (items.isEmpty) {
                  return Center(child: Text(t.none, style: TextStyle(color: c.muted)));
                }
                return ListView.builder(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
                  itemCount: items.length,
                  itemBuilder: (_, i) =>
                      _CustomerTile(customer: items[i], lang: lang),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.customer, required this.lang});
  final Customer customer;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cu = customer;
    final initial = cu.name.trim().isEmpty
        ? '?'
        : String.fromCharCode(cu.name.trim().runes.first);
    return Card(
      child: ListTile(
        key: Key('customer-${cu.id}'),
        leading: CircleAvatar(child: Text(initial)),
        title: Text(
          cu.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RefText(
              formatPhone(cu.phone),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            Text(
              ' · ${communeName(cu.wilaya, cu.commune, lang)} (${cu.wilaya})',
              style: TextStyle(color: c.muted),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context).custReceptions(cu.receptionCount),
              key: Key('customer-count-${cu.id}'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => openCustomer(context, cu.id),
      ),
    );
  }
}
