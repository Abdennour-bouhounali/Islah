import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islah/l10n/app_localizations.dart';

import '../features/auth/session_controller.dart';
import 'router.dart';
import 'theme.dart';

class IslahApp extends ConsumerWidget {
  const IslahApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (c) => AppLocalizations.of(c).app,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: ref.watch(localeProvider),
      supportedLocales: const [Locale('ar'), Locale('fr')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
    );
  }
}
