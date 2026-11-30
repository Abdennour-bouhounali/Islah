import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/data/communes.dart';
import 'package:islah/core/widgets/search_field.dart';
import 'package:islah/core/widgets/search_picker.dart';
import 'package:islah/l10n/app_localizations.dart';

void main() {
  group('matchesQuery', () {
    test('empty query matches everything', () {
      expect(matchesQuery('  ', ['x']), isTrue);
    });
    test('case, accents and Arabic letter forms are ignored', () {
      expect(matchesQuery('bab ezzouar', ['Bab Ezzouar']), isTrue);
      expect(matchesQuery('benaknoun', ['Ben Aknoun']), isTrue);
      expect(matchesQuery('eleve', ['Élève']), isTrue);
      expect(matchesQuery('الاربعاء', ['الأربعاء']), isTrue);
    });
    test('numbers match without their spaces and dashes, in any digit system', () {
      expect(matchesQuery('dcd771', ['DCD-771']), isTrue);
      expect(matchesQuery('0558 47', ['0558471266']), isTrue);
      expect(matchesQuery('٠٥٥٨', ['0558471266']), isTrue);
    });
    test('every word must match one of the fields', () {
      expect(matchesQuery('kamel 0558', ['Kamel Touati', '0558471266']), isTrue);
      expect(matchesQuery('kamel 0661', ['Kamel Touati', '0558471266']), isFalse);
    });
  });

  testWidgets('the picker sheet filters as you type and returns the choice', (tester) async {
    String? picked;
    final list = communes[16]!;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.light(),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SearchPickerField<String>(
            key: const Key('commune'),
            value: picked,
            label: 'البلدية',
            searchHint: 'ابحث',
            subtitleLtr: false,
            items: [for (final c in list) PickerItem(value: c.fr, title: c.ar, subtitle: c.fr)],
            onSelected: (v) => setState(() => picked = v),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('commune')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-Alger-Centre')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('picker-search')).first, 'harrach');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-El Harrach')), findsOneWidget);
    expect(find.byKey(const Key('pick-Alger-Centre')), findsNothing);

    // In Arabic too.
    await tester.enterText(find.byKey(const Key('picker-search')).first, 'الحراش');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-El Harrach')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pick-El Harrach')));
    await tester.pumpAndSettle();
    expect(picked, 'El Harrach');
    expect(find.text('الحراش'), findsOneWidget); // shown in the closed field
  });
}
