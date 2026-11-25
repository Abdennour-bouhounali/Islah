import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/widgets/phone_actions.dart';

void main() {
  test('whatsappUri drops the leading 0 and prefixes 213', () {
    expect(whatsappUri('0558471266'), Uri.parse('https://wa.me/213558471266'));
  });

  test('whatsappUri encodes an optional message', () {
    expect(
      whatsappUri('0558471266', text: 'a b\nc'),
      Uri.parse('https://wa.me/213558471266?text=a%20b%0Ac'),
    );
  });

  test('latinDigits turns Arabic-Indic and Persian digits into 0-9', () {
    expect(latinDigits('٠٥٥٨ ٤٧۱۲۶۶ abc'), '0558 471266 abc');
    expect(whatsappUri('٠٥٥٨٤٧١٢٦٦'), Uri.parse('https://wa.me/21355847126' '6'));
  });

  test('LatinDigitsFormatter converts what is typed', () {
    const f = LatinDigitsFormatter();
    final out = f.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '٠٧٧'));
    expect(out.text, '077');
  });
}
