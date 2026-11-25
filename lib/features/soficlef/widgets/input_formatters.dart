import 'package:flutter/services.dart';

/// Converts Arabic-Indic (U+0660..0669) and Persian (U+06F0..06F9) digits to 0-9.
/// The app rule is that digits are always 0-9, even on an Arabic keyboard.
String toLatinDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// Rewrites typed or pasted Arabic digits as 0-9 (same length, so the cursor stays).
class LatinDigitsFormatter extends TextInputFormatter {
  const LatinDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = toLatinDigits(newValue.text);
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}

/// Numeric text (document number): only converts the digits.
final List<TextInputFormatter> latinDigitsOnlyConvert = [const LatinDigitsFormatter()];

/// Quantities: digits 0-9 only.
final List<TextInputFormatter> digitsFormatters = [
  const LatinDigitsFormatter(),
  FilteringTextInputFormatter.digitsOnly,
];

/// Phone: digits 0-9 and spaces.
final List<TextInputFormatter> phoneFormatters = [
  const LatinDigitsFormatter(),
  FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
];

/// A bon number ends up in a URL and in a document id: letters, digits and dashes only.
final RegExp bonNumberPattern = RegExp(r'^[0-9A-Za-z-]+$');
final List<TextInputFormatter> bonNumberFormatters = [
  const LatinDigitsFormatter(),
  FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z-]')),
];
