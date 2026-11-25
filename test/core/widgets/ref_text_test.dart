import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/widgets/ref_text.dart';
import 'package:islah/l10n/app_localizations.dart';

Widget _arabicApp(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('RefText is left-to-right and monospace inside an Arabic app', (
    tester,
  ) async {
    await tester.pumpWidget(_arabicApp(const RefText('BON-2026-0147')));

    // Ambient direction is RTL, the reference is not.
    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    expect(
      Directionality.of(tester.element(find.text('BON-2026-0147'))),
      TextDirection.ltr,
    );

    final text = tester.widget<Text>(find.text('BON-2026-0147'));
    expect(text.style?.fontFamily, AppTheme.mono);
    expect(text.style?.fontFamilyFallback, AppTheme.monoFallback);
  });

  testWidgets('RefText keeps the given style', (tester) async {
    await tester.pumpWidget(
      _arabicApp(const RefText('0558471266', style: TextStyle(fontSize: 20))),
    );
    final text = tester.widget<Text>(find.text('0558471266'));
    expect(text.style?.fontSize, 20);
    expect(text.style?.fontFamily, AppTheme.mono);
  });

  test('formatPhone groups a 10-digit number as 4-2-2-2', () {
    expect(formatPhone('0558471266'), '0558 47 12 66');
    expect(formatPhone('0558 47 12 66'), '0558 47 12 66');
  });

  test('formatPhone leaves other inputs unchanged', () {
    expect(formatPhone('12345'), '12345');
    expect(formatPhone(''), '');
    expect(formatPhone('+213558471266'), '+213558471266');
  });
}
