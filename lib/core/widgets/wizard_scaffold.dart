import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A multi-step screen: app bar, the numbered step indicator (`steps()` in the
/// prototype), a scrollable body, and [bottom] pinned at the foot of the screen.
class WizardScaffold extends StatelessWidget {
  const WizardScaffold({
    super.key,
    required this.title,
    required this.step,
    required this.stepLabels,
    this.body,
    this.slivers,
    required this.bottom,
  }) : assert(
         step >= 1 && step <= stepLabels.length,
         'step must be 1-based and within stepLabels',
       ),
       assert(
         (body == null) != (slivers == null),
         'give exactly one of body or slivers',
       );

  final String title;

  /// 1-based index of the current step.
  final int step;
  final List<String> stepLabels;
  /// The step content, laid out eagerly in a [SingleChildScrollView].
  final Widget? body;

  /// Alternative to [body] for long lists: the step content as slivers (for
  /// example a `SliverList.builder`), so rows are built only when scrolled to.
  /// The scaffold adds the step indicator above them and the same padding as
  /// for [body]; the slivers need no padding of their own.
  final List<Widget>? slivers;
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: slivers == null
                ? SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Steps(current: step, labels: stepLabels, colors: c),
                        body!,
                      ],
                    ),
                  )
                : CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 20),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            SliverToBoxAdapter(
                              child: _Steps(current: step, labels: stepLabels, colors: c),
                            ),
                            ...slivers!,
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 12),
                child: bottom,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({
    required this.current,
    required this.labels,
    required this.colors,
  });

  final int current;
  final List<String> labels;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final children = <Widget>[];
    for (var i = 0; i < labels.length; i++) {
      final n = i + 1;
      final done = n < current;
      final on = n == current;
      // The connector before step n is filled once step n-1 is done.
      final leftColor = i == 0
          ? Colors.transparent
          : (n - 1 < current ? colors.primary : colors.line);
      final rightColor = i == labels.length - 1
          ? Colors.transparent
          : (n < current ? colors.primary : colors.line);
      children.add(
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Container(height: 2, color: leftColor)),
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? colors.primary
                          : (on ? colors.action : colors.line),
                    ),
                    child: done
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : Text(
                            '$n',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  Expanded(child: Container(height: 2, color: rightColor)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: on ? colors.ink : colors.muted,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}
