import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/search_index.dart';

void main() {
  group('normalize', () {
    test('lower-cases, folds French accents', () {
      expect(normalize('  Élève Ça '), 'eleve ca');
    });
    test('strips Arabic diacritics and tatweel, unifies letter forms', () {
      expect(normalize('أَحْمَد'), 'احمد');
      expect(normalize('إسـلام'), 'اسلام');
      expect(normalize('مصطفى'), 'مصطفي');
      expect(normalize('فاطمة'), 'فاطمه');
    });
  });

  test('normalizePhone keeps digits only', () {
    expect(normalizePhone('0558 47 12 66'), '0558471266');
    expect(normalizePhone('+213-558.47'), '21355847');
  });

  group('customerTokens', () {
    final tokens = customerTokens(name: 'Kamel Touati', phone: '0558 47 12 66', commune: 'El Harrach').toSet();

    test('name word prefixes from 2 chars', () {
      expect(tokens, containsAll(['ka', 'kam', 'kamel', 'to', 'touati', 'el', 'ha', 'harrach']));
      expect(tokens, isNot(contains('k')));
    });
    test('phone prefixes (3+) and suffixes (4+)', () {
      expect(tokens, containsAll(['055', '0558', '0558471266', '1266', '71266']));
      expect(tokens, isNot(contains('05')));
      expect(tokens, isNot(contains('266')));
    });
    test('no duplicates', () {
      final list = customerTokens(name: 'Ali Ali', phone: '0558471266');
      expect(list.length, list.toSet().length);
    });
    test('prefixes are capped at 12 characters', () {
      final t = customerTokens(name: 'Abcdefghijklmnopq', phone: '');
      expect(t, contains('abcdefghijkl'));
      expect(t, isNot(contains('abcdefghijklm')));
    });
  });

  group('ticketTokens', () {
    final tokens = ticketTokens(
      number: 'R26-0052-3',
      receptionNumber: 'R26-0052',
      customerName: 'Kamel Touati',
      customerPhone: '0558471266',
      productRef: 'DCD-771',
    ).toSet();

    test('ticket and reception numbers, and the padded sequence', () {
      expect(tokens, containsAll(['r26-0052-3', 'r26-0052', '0052']));
    });
    test('prefixes of the numbers from 3 characters, with and without the dash', () {
      expect(tokens, containsAll(['r26', 'r26-', 'r26-0', 'r26-005', 'r26-0052-', 'r260', 'r26005', 'r260052', 'r2600523']));
      expect(tokens, isNot(contains('r2')));
    });
    test('a 1-2 digit sequence is not indexed as typed (it is searched padded), 3+ digits is', () {
      expect(tokens, isNot(contains('52')));
      final t = ticketTokens(
        number: 'R26-0152-1',
        receptionNumber: 'R26-0152',
        customerName: 'A',
        customerPhone: '',
        productRef: 'X',
      );
      expect(t, containsAll(['0152', '152']));
    });
    test('numbers of two-digit tickets', () {
      final t = ticketTokens(
        number: 'R26-0052-10',
        receptionNumber: 'R26-0052',
        customerName: 'A',
        customerPhone: '',
        productRef: 'X',
      );
      expect(t, containsAll(['r26-0052-1', 'r26-0052-10', 'r26005210']));
    });
    test('reference with and without separators', () {
      expect(tokens, containsAll(['dc', 'dcd', 'dcd-', 'dcd-7', 'dcd-771', 'dcd7', 'dcd771']));
    });
    test('customer name and phone', () {
      expect(tokens, containsAll(['kamel', 'touati', '0558', '1266']));
    });
  });

  group('queryToken', () {
    test('null for empty or too short input', () {
      expect(queryToken(''), isNull);
      expect(queryToken('   '), isNull);
      expect(queryToken('k'), isNull);
      expect(queryToken('5'), isNull);
    });
    test('numeric input of 3+ digits is compacted, as the phone prefixes', () {
      expect(queryToken('0558 47'), '055847');
      expect(queryToken('055'), '055');
      expect(queryToken('152'), '152');
    });
    test('two digits are a reception sequence, padded to 4', () {
      expect(queryToken('52'), '0052');
      expect(queryToken('05'), '0005');
    });
    test('text input uses the first normalised word, capped', () {
      expect(queryToken('Kamél Touati'), 'kamel');
      expect(queryToken('abcdefghijklmnop'), 'abcdefghijkl');
    });
    test('query tokens hit write tokens', () {
      final t = ticketTokens(
        number: 'R26-0052-3',
        receptionNumber: 'R26-0052',
        customerName: 'Kamel Touati',
        customerPhone: '0558471266',
        productRef: 'DCD-771',
      );
      for (final q in [
        'kam', 'Touati', '1266', '0558', '055', '52', '0052', 'R26-0052-3', 'r26-0052', 'R26-005', 'R26', 'R260052',
        'r2600523', 'dcd-7',
      ]) {
        expect(t, contains(queryToken(q)), reason: q);
      }
    });
    test('every numeric query token of 3+ digits is a phone prefix of the customer', () {
      final c = customerTokens(name: 'Kamel', phone: '0558471266');
      for (final q in ['055', '0558', '05584712', '0558471266', '1266']) {
        expect(c, contains(queryToken(q)), reason: q);
      }
    });
  });
}
