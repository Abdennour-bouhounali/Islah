import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/providers.dart';
import '../../core/data/queries.dart';
import '../../core/models/ticket_status.dart';
import '../journal/log_row.dart';
import '../tickets/widgets/retry_view.dart';

/// Counts the home screen shows (`counts` in the prototype).
class _HomeCounts {
  _HomeCounts(Map<DisplayStatus, int> m) : _m = m;
  final Map<DisplayStatus, int> _m;
  int n(DisplayStatus s) => _m[s] ?? 0;

  int get received => n(DisplayStatus.received);
  int get toSend => n(DisplayStatus.received) + n(DisplayStatus.toResend);
  int get atSoficlef => n(DisplayStatus.atSoficlef) + n(DisplayStatus.missing);
  int get toHand =>
      n(DisplayStatus.ready) +
      n(DisplayStatus.exchange) +
      n(DisplayStatus.notRepaired) +
      n(DisplayStatus.hg) +
      n(DisplayStatus.avoir);
  int get delivered => n(DisplayStatus.delivered);
}

/// Tab 1: greeting, four quick actions with live numbers, where the devices are, recent activity.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final user = ref.watch(currentUserProvider);
    final counts = ref.watch(statusCountsProvider);
    final logs = ref.watch(recentLogsProvider(5));
    final alerts = ref.watch(alertsProvider).value?.total ?? 0;
    final data = counts.value == null ? null : _HomeCounts(counts.value!);
    String num(int? v) => v == null ? '–' : '$v';

    final firstName = (user?.displayName ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .first;

    return Scaffold(
      backgroundColor: c.bg,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(statusCountsProvider);
          try {
            await ref.read(statusCountsProvider.future);
          } catch (e, st) {
            debugPrint('$e\n$st');
          }
        },
        child: ListView(
          key: const Key('home-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _Hero(hello: l.hello, name: firstName),
            Stack(
              children: [
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  height: 30,
                  child: ColoredBox(color: c.primary),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _QuickAction(
                                key: const Key('qa-new'),
                                primary: true,
                                icon: Icons.add,
                                title: l.qaNew,
                                sub: l.qaNewS,
                                onTap: () => context.push(Routes.receptionNew),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _QuickAction(
                                key: const Key('qa-pick'),
                                icon: Icons.north_east,
                                title: l.qaPick,
                                sub: l.qaPickS(num(data?.toSend)),
                                onTap: () => context.push(Routes.pickup),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _QuickAction(
                                key: const Key('qa-ret'),
                                icon: Icons.south_west,
                                title: l.qaRet,
                                sub: l.qaRetS(num(data?.atSoficlef)),
                                onTap: () => context.push(Routes.returnFlow()),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _QuickAction(
                                key: const Key('qa-ready'),
                                icon: Icons.back_hand_outlined,
                                title: l.qaReady,
                                sub: l.qaReadyS(num(data?.toHand)),
                                onTap: () => context.go(Routes.ready),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Section(l.where),
                  _Pipeline(
                    counts: counts,
                    data: data,
                    onRetry: () => ref.invalidate(statusCountsProvider),
                  ),
                  if (alerts > 0) _AlertBanner(count: alerts),
                  Row(
                    children: [
                      Expanded(child: _Section(l.recent)),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 12),
                        child: TextButton(
                          key: const Key('home-journal'),
                          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                          onPressed: () => context.push(Routes.journal),
                          child: Text(l.seeAll),
                        ),
                      ),
                    ],
                  ),
                  logs.when(
                    data: (list) =>
                        Column(children: [for (final e in list) LogRow(e)]),
                    loading: () => const _Skeleton(height: 56, count: 3),
                    error: (_, _) => RetryView(
                      compact: true,
                      onRetry: () => ref.invalidate(recentLogsProvider(5)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.hello, required this.name});
  final String hello;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.primary,
      padding: EdgeInsetsDirectional.fromSTEB(
        18,
        MediaQuery.paddingOf(context).top + 14,
        18,
        14,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hello,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
                Text(
                  name,
                  key: const Key('home-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            key: const Key('home-logo'),
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Image.asset(
              'assets/images/sav_logo.png',
              semanticLabel: AppLocalizations.of(context).app,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = primary ? Colors.white : c.ink;
    final subColor = primary ? Colors.white.withValues(alpha: 0.95) : c.muted;
    return Material(
      color: primary ? c.action : c.surface,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 92),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(13, 13, 13, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: primary ? Colors.white : c.primary),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(color: subColor, fontSize: 12.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(2, 20, 2, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: context.colors.muted,
      ),
    ),
  );
}

/// "Needs follow-up" (`.alert`): how many devices wait for somebody to act.
class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = context.colors.status(DisplayStatus.missing);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: Material(
        color: color.bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('home-alerts'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push(Routes.alerts),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 13, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: color.fg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.attn, style: TextStyle(fontWeight: FontWeight.w700, color: color.fg)),
                        Text(l.attnS, style: TextStyle(fontSize: 12, color: color.fg)),
                      ],
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 28),
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: color.fg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '$count',
                      key: const Key('home-alerts-count'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pipeline extends StatelessWidget {
  const _Pipeline({
    required this.counts,
    required this.data,
    required this.onRetry,
  });
  final AsyncValue<Map<DisplayStatus, int>> counts;
  final _HomeCounts? data;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (data == null) {
      if (counts.hasError) {
        return RetryView(compact: true, message: l.errNetwork, onRetry: onRetry);
      }
      return const _Skeleton(height: 64, count: 1, columns: 4);
    }
    // group key, count, label, colour of the status group, status opened on tap.
    // "hand" has no single display status: it opens the hand-over screen instead.
    final items = [
      (
        'received',
        data!.received,
        l.ppReceived,
        DisplayStatus.received,
        DisplayStatus.received,
      ),
      (
        'at',
        data!.atSoficlef,
        l.ppAt,
        DisplayStatus.atSoficlef,
        DisplayStatus.atSoficlef,
      ),
      (
        'hand',
        data!.toHand,
        l.ppHand,
        DisplayStatus.ready,
        DisplayStatus.ready,
      ),
      (
        'deliv',
        data!.delivered,
        l.ppDeliv,
        DisplayStatus.delivered,
        DisplayStatus.delivered,
      ),
    ];
    final c = context.colors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: Material(
                key: Key('pp-${items[i].$1}'),
                color: c.status(items[i].$4).bg,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  // "To hand over" has its own screen; the others open the filtered list.
                  onTap: () => context.go(
                    items[i].$1 == 'hand'
                        ? Routes.ready
                        : Uri(
                            path: Routes.tickets,
                            queryParameters: {'status': items[i].$5.name},
                          ).toString(),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(4, 9, 4, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${items[i].$2}',
                            style: TextStyle(
                              color: c.status(items[i].$4).fg,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            items[i].$3,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.status(items[i].$4).fg,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({
    required this.height,
    required this.count,
    this.columns = 1,
  });
  final double height;
  final int count;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget box() => Expanded(
      child: Container(
        height: height,
        margin: const EdgeInsetsDirectional.only(bottom: 7, end: 3, start: 3),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
    return Column(
      key: const Key('skeleton'),
      children: [
        for (var i = 0; i < count; i++)
          Row(children: [for (var j = 0; j < columns; j++) box()]),
      ],
    );
  }
}
