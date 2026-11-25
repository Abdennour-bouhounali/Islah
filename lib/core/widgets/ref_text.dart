import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A reference, ticket or bon number, or a phone: always left-to-right and monospace,
/// even inside the Arabic (RTL) layout.
class RefText extends StatelessWidget {
  const RefText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final effective = const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)
        .merge(style)
        .copyWith(
          fontFamily: AppTheme.mono,
          fontFamilyFallback: AppTheme.monoFallback,
        );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(text, style: effective),
    );
  }
}

/// Formats an Algerian mobile or landline number of 10 digits as `0558 47 12 66`.
/// Any other input is returned unchanged.
String formatPhone(String p) {
  final digits = p.replaceAll(RegExp(r'\s+'), '');
  if (!RegExp(r'^\d{10}$').hasMatch(digits)) return p;
  return '${digits.substring(0, 4)} ${digits.substring(4, 6)} '
      '${digits.substring(6, 8)} ${digits.substring(8, 10)}';
}
