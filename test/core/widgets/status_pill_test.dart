import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/theme.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/core/widgets/status_pill.dart';
import 'package:islah/l10n/app_localizations.dart';

Widget _app(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('StatusPill shows the Arabic label in Arabic', (tester) async {
    await tester.pumpWidget(
      _app(
        const Locale('ar'),
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusPill(DisplayStatus.received),
            StatusPill(DisplayStatus.missing),
          ],
        ),
      ),
    );
    expect(find.text('مستلم'), findsOneWidget);
    expect(find.text('لم يصل'), findsOneWidget);
  });

  testWidgets('StatusPill shows the French label in French', (tester) async {
    await tester.pumpWidget(
      _app(
        const Locale('fr'),
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusPill(DisplayStatus.received),
            StatusPill(DisplayStatus.missing),
          ],
        ),
      ),
    );
    expect(find.text('Reçu'), findsOneWidget);
    expect(find.text('Non livré'), findsOneWidget);
  });

  testWidgets('VerdictPill shows the printed code unchanged', (tester) async {
    await tester.pumpWidget(
      _app(const Locale('fr'), const VerdictPill(Verdict.noLivre)),
    );
    expect(find.text('NO LIVRE'), findsOneWidget);
  });
}
