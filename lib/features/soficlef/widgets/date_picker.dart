import 'package:flutter/material.dart';

/// `showDatePicker` that always shows digits 0-9.
///
/// Under the Arabic locale Flutter renders Arabic-Indic digits, and no Arabic
/// variant (`ar_DZ`, `ar_MA`, ...) gives Latin digits with the bundled
/// localizations: they all resolve to the plain `ar` strings. So under Arabic the
/// picker alone is shown in French (month names, buttons); the rest of the screen
/// stays Arabic.
Future<DateTime?> showLatinDigitsDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    builder: (ctx, child) =>
        arabic ? Localizations.override(context: ctx, locale: const Locale('fr'), child: child) : child!,
  );
}
