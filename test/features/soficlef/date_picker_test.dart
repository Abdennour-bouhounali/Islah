import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/features/soficlef/widgets/date_picker.dart';
import 'package:islah/l10n/app_localizations.dart';

Future<void> _open(WidgetTester tester, String lang, {bool wrapped = true}) async {
  await tester.pumpWidget(MaterialApp(
    locale: Locale(lang),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => wrapped
              ? showLatinDigitsDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 11, 14),
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2026, 11, 24),
                )
              : showDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 11, 14),
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2026, 11, 24),
                ),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String _allText(WidgetTester tester) => tester
    .widgetList<Text>(find.descendant(of: find.byType(Dialog), matching: find.byType(Text)))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join('|');

final _arabicIndic = RegExp('[٠-٩۰-۹]');
final _arabicLetters = RegExp('[ء-ي]');

void main() {
  testWidgets('control: the plain Arabic picker renders Arabic-Indic digits', (tester) async {
    await _open(tester, 'ar', wrapped: false);
    expect(_allText(tester), contains(_arabicIndic));
  });

  testWidgets('control: Arabic variants (ar_DZ) still render Arabic-Indic digits', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar', 'DZ'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDatePicker(
            context: context,
            initialDate: DateTime(2026, 11, 14),
            firstDate: DateTime(2024),
            lastDate: DateTime(2026, 11, 24),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(_allText(tester), contains(_arabicIndic));
  });

  testWidgets('wrapped Arabic picker shows digits 0-9 only (French strings)', (tester) async {
    await _open(tester, 'ar');
    final text = _allText(tester);
    expect(text, isNot(contains(_arabicIndic)), reason: text);
    expect(text, isNot(contains(_arabicLetters)), reason: text);
    expect(text, contains('14'), reason: text);
    expect(text, contains('novembre'), reason: text);
  });

  testWidgets('French picker is unchanged', (tester) async {
    await _open(tester, 'fr');
    final text = _allText(tester);
    expect(text, isNot(contains(_arabicIndic)));
    expect(text, contains('14'));
  });
}
