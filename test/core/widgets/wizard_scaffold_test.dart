import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/widgets/wizard_scaffold.dart';

Widget _app(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

void main() {
  testWidgets('body keeps working: the step indicator and the body scroll together', (tester) async {
    await tester.pumpWidget(
      _app(
        WizardScaffold(
          title: 'T',
          step: 2,
          stepLabels: const ['a', 'b', 'c'],
          body: const Text('hello'),
          bottom: const Text('foot'),
        ),
      ),
    );
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('foot'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('slivers build their rows lazily', (tester) async {
    var built = 0;
    await tester.pumpWidget(
      _app(
        WizardScaffold(
          title: 'T',
          step: 1,
          stepLabels: const ['a', 'b'],
          slivers: [
            SliverList.builder(
              itemCount: 500,
              itemBuilder: (_, i) {
                built++;
                return SizedBox(height: 56, child: Text('row $i'));
              },
            ),
          ],
          bottom: const Text('foot'),
        ),
      ),
    );
    expect(find.text('a'), findsOneWidget); // the step indicator is still there
    expect(find.text('row 0'), findsOneWidget);
    expect(find.text('row 499'), findsNothing);
    expect(built, lessThan(50));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -30000));
    await tester.pump();
    expect(find.text('row 499'), findsOneWidget);
  });

  test('exactly one of body or slivers is required', () {
    expect(
      () => WizardScaffold(title: 'T', step: 1, stepLabels: const ['a'], bottom: const SizedBox()),
      throwsAssertionError,
    );
  });
}
